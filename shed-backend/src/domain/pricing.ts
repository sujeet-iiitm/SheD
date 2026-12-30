import type { PlatformSetting, PrismaClient } from "../generated/prisma/client.js";
import { ApiError } from "../http/errors.js";

// Same maths as shed_app/lib/core/geo.dart, which only draws previews. These results are the ones charged.
export type FeeTier = { upToKm: number; feePaise: number };

const rad = (deg: number) => (deg * Math.PI) / 180;

export function haversineKm(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const a =
    Math.sin(rad(lat2 - lat1) / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lng2 - lng1) / 2) ** 2;
  return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

type Point = { lat: number; lng: number };

export const roadKm = (from: Point, to: Point, s: PlatformSetting) =>
  Math.round(haversineKm(from.lat, from.lng, to.lat, to.lng) * s.roadFactor * 100) / 100;

export function deliveryFeePaise(km: number, tiers: FeeTier[]): number {
  const sorted = [...tiers].sort((a, b) => a.upToKm - b.upToKm);
  return (sorted.find((t) => km <= t.upToKm) ?? sorted.at(-1))?.feePaise ?? 3500;
}

/** Base fee, then a per-km charge, rounded to whole rupees. */
export function codFeePaise(km: number, s: PlatformSetting): number {
  if (km <= s.codBaseKm) return s.codBasePaise;
  return Math.round((s.codBasePaise + s.codPerKmPaise * (km - s.codBaseKm)) / 100) * 100;
}

export function etaMins(prepTimeMins: number, km: number): [number, number] {
  const raw = prepTimeMins + km * 4 + 5;
  return [Math.ceil(raw / 5) * 5, Math.ceil((raw + 10) / 5) * 5];
}

export const getSettings = (prisma: PrismaClient) =>
  prisma.platformSetting.findUniqueOrThrow({ where: { id: 1 } });

export function requireInTown(p: Point, s: PlatformSetting) {
  if (haversineKm(s.centerLat, s.centerLng, p.lat, p.lng) > s.radiusKm) {
    throw new ApiError(400, "OUT_OF_ZONE", `This pin is outside our ${s.radiusKm} km Sherghati delivery zone.`);
  }
}

export type QuoteInput = {
  vendorId: string;
  items: { variantId: string; quantity: number }[];
  paymentMethod: "UPI" | "COD";
  dropLat?: number | undefined;
  dropLng?: number | undefined;
};

/** Prices a cart from the database only; nothing the app says about money is trusted. */
export async function priceCart(prisma: PrismaClient, input: QuoteInput) {
  const s = await getSettings(prisma);
  const vendor = await prisma.vendor.findFirst({ where: { id: input.vendorId, isActive: true } });
  if (!vendor) throw new ApiError(404, "NOT_FOUND", "Shop not found.");
  if (!vendor.isOpen) throw new ApiError(409, "SHOP_CLOSED", "This shop is currently closed.");

  const drop = { lat: input.dropLat ?? s.centerLat, lng: input.dropLng ?? s.centerLng };
  requireInTown(drop, s);
  const distanceKm = roadKm(vendor, drop, s);
  if (distanceKm > s.radiusKm) {
    throw new ApiError(
      400,
      "OUT_OF_DELIVERY_RANGE",
      `Delivery distance (${distanceKm.toFixed(1)} km) exceeds our ${s.radiusKm} km limit.`,
    );
  }

  const variants = await prisma.itemVariant.findMany({
    where: {
      id: { in: input.items.map((i) => i.variantId) },
      isDeleted: false,
      item: { vendorId: vendor.id, isDeleted: false },
    },
    include: { item: true },
  });
  const byId = new Map(variants.map((v) => [v.id, v]));
  const lines = input.items.map(({ variantId, quantity }) => {
    const v = byId.get(variantId);
    if (!v) throw new ApiError(409, "INVALID_ITEM", "One or more items are no longer available.");
    if (!v.inStock || !v.item.inStock) {
      throw new ApiError(409, "OUT_OF_STOCK", `${v.item.name} (${v.label}) is out of stock.`);
    }
    return {
      variantId,
      nameSnapshot: v.item.name,
      variantSnapshot: v.label,
      priceSnapshot: v.pricePaise,
      quantity,
    };
  });

  const itemTotalPaise = lines.reduce((sum, l) => sum + l.priceSnapshot * l.quantity, 0);
  const deliveryFee = deliveryFeePaise(distanceKm, s.feeTiers as FeeTier[]);
  const codFee = input.paymentMethod === "COD" ? codFeePaise(distanceKm, s) : 0;
  const totalPaise = itemTotalPaise + deliveryFee + codFee;
  if (input.paymentMethod === "COD" && totalPaise > s.codMaxPaise) {
    throw new ApiError(
      400,
      "COD_LIMIT",
      `Order total is above the Cash on Delivery limit of ₹${s.codMaxPaise / 100}.`,
    );
  }
  const [etaMinMins, etaMaxMins] = etaMins(vendor.prepTimeMins, distanceKm);
  return {
    vendor,
    lines,
    amounts: {
      distanceKm,
      etaMinMins,
      etaMaxMins,
      itemTotalPaise,
      deliveryFeePaise: deliveryFee,
      codFeePaise: codFee,
      totalPaise,
    },
  };
}
