import { randomInt } from "node:crypto";
import type { FastifyRequest } from "fastify";
import { z } from "zod";
import { ACTIVE, loadOrderView, MAX_ACTIVE_ORDERS, moveOrder, orderInclude, orderView } from "../domain/orders.js";
import { getSettings, priceCart, roadKm } from "../domain/pricing.js";
import type { PlatformSetting, Prisma, User, Vendor } from "../generated/prisma/client.js";
import { ApiError } from "../http/errors.js";
import { lat, lng, parse, reason, text } from "../http/validate.js";
import { type IdParams, ok, type RouteDeps } from "./deps.js";
import { productInclude, productView } from "./vendor.js";

const near = z.object({ lat: z.coerce.number().pipe(lat).optional(), lng: z.coerce.number().pipe(lng).optional() });
const vendorQuery = near.extend({
  type: z.enum(["FOOD", "GROCERY"]).default("FOOD"),
  q: z.string().trim().max(80).default(""),
});

const cart = z.object({
  vendorId: z.string().min(1),
  items: z
    .array(z.object({ variantId: z.string(), quantity: z.number().int().min(1).max(20) }))
    .min(1, "Your cart is empty.")
    .max(50, "A cart can hold up to 50 different items.")
    .refine((l) => new Set(l.map((i) => i.variantId)).size === l.length, "The same item is listed twice."),
  paymentMethod: z.enum(["UPI", "COD"]),
});
const quoteBody = cart.extend({ dropLat: lat.optional(), dropLng: lng.optional() });
const orderBody = cart.extend({
  dropLat: lat,
  dropLng: lng,
  landmark: text("Landmark", 5, 120),
  note: z.string().trim().max(160, "Note must be 160 characters or fewer").optional(),
});

/** Leaves out the owner and commission, which customers should not see. */
const shopView = (v: Vendor, s: PlatformSetting, at: z.output<typeof near>) => ({
  id: v.id,
  type: v.type,
  name: v.name,
  tagline: v.tagline,
  address: v.address,
  lat: v.lat,
  lng: v.lng,
  isOpen: v.isOpen,
  isActive: v.isActive,
  prepTimeMins: v.prepTimeMins,
  fssaiNo: v.fssaiNo,
  distanceKm: roadKm(v, { lat: at.lat ?? s.centerLat, lng: at.lng ?? s.centerLng }, s),
});

export function customerRoutes({ app, prisma, notifier, guard }: RouteDeps) {
  app.get("/v1/vendors", { preHandler: guard() }, async (req) => {
    const query = parse(vendorQuery, req.query);
    const has = { contains: query.q, mode: "insensitive" as const };
    const [settings, vendors] = await Promise.all([
      getSettings(prisma),
      prisma.vendor.findMany({
        where: {
          isActive: true,
          type: query.type,
          ...(query.q && {
            OR: [{ name: has }, { tagline: has }, { items: { some: { name: has, isDeleted: false } } }],
          }),
        },
      }),
    ]);
    return ok(
      vendors
        .map((v) => shopView(v, settings, query))
        .sort((a, b) => Number(b.isOpen) - Number(a.isOpen) || a.distanceKm - b.distanceKm),
    );
  });

  // Shop owners and the admin can also open a shop that is switched off.
  const visibleTo = (id: string, user: User) =>
    user.role === "ADMIN" ? { id } : { id, OR: [{ isActive: true }, { ownerId: user.id }] };

  app.get<IdParams>("/v1/vendors/:id", { preHandler: guard() }, async (req) => {
    const at = parse(near, req.query);
    const vendor = await prisma.vendor.findFirst({ where: visibleTo(req.params.id, req.user) });
    if (!vendor) throw new ApiError(404, "NOT_FOUND", "Shop not found.");
    return ok(shopView(vendor, await getSettings(prisma), at));
  });

  app.get<IdParams>("/v1/vendors/:id/menu", { preHandler: guard() }, async (req) => {
    const items = await prisma.menuItem.findMany({
      where: {
        vendor: visibleTo(req.params.id, req.user),
        isDeleted: false,
        // Customers cannot order an item without a price; the shop still sees it, to add one.
        ...(req.user.role === "USER" && { variants: { some: { isDeleted: false } } }),
      },
      include: productInclude,
      orderBy: [{ category: { sortOrder: "asc" } }, { createdAt: "asc" }],
    });
    return ok(items.map(productView));
  });

  app.post("/v1/orders/quote", { preHandler: guard("USER") }, async (req) => {
    const { vendor, amounts } = await priceCart(prisma, parse(quoteBody, req.body));
    return ok({ vendorId: vendor.id, ...amounts });
  });

  const orderLimit = {
    max: 10,
    timeWindow: "1 minute",
    hook: "preHandler" as const, // after the guard, so it counts per user, not per shared mobile IP
    keyGenerator: (req: FastifyRequest) => `order:${req.user.id}`,
  };
  app.post("/v1/orders", { preHandler: guard("USER"), config: { rateLimit: orderLimit } }, async (req) => {
    const user = req.user;
    const key = req.headers["idempotency-key"];
    if (typeof key !== "string" || key.length < 8 || key.length > 100) {
      throw new ApiError(400, "IDEMPOTENCY_KEY_REQUIRED", "Please update the app and try again.");
    }
    // A retry of the same checkout must return the first order, never make a second one.
    const existing = (db: Prisma.TransactionClient) =>
      db.order.findUnique({
        where: { customerId_idempotencyKey: { customerId: user.id, idempotencyKey: key } },
        include: orderInclude,
      });
    const earlier = await existing(prisma);
    if (earlier) return ok(orderView(earlier, "USER"));

    const body = parse(orderBody, req.body);
    const customerPhone = user.phone;
    if (!customerPhone) {
      throw new ApiError(403, "PHONE_REQUIRED", "Please verify your mobile number before ordering.");
    }
    if (body.paymentMethod === "UPI") {
      throw new ApiError(409, "UPI_UNAVAILABLE", "UPI is not available yet. Please choose Cash on Delivery.");
    }
    if (user.codBlocked) {
      throw new ApiError(403, "COD_BLOCKED", "Cash on Delivery is not available for your account.");
    }

    const { vendor, lines, amounts } = await priceCart(prisma, body);
    const commissionPaise = Math.round((amounts.itemTotalPaise * vendor.commissionBps) / 10_000);
    const { order, isNew } = await prisma.$transaction(async (tx) => {
      // One checkout at a time per customer, so parallel requests cannot pass the limit or repeat an order.
      await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${user.id} FOR NO KEY UPDATE`;
      const raced = await existing(tx);
      if (raced) return { order: raced, isNew: false };
      const active = await tx.order.count({ where: { customerId: user.id, status: { in: ACTIVE } } });
      if (active >= MAX_ACTIVE_ORDERS) {
        throw new ApiError(
          409,
          "TOO_MANY_ACTIVE_ORDERS",
          `You already have ${active} orders in progress. Please wait for one to be delivered.`,
        );
      }
      const created = await tx.order.create({
        data: {
          ...amounts,
          customerId: user.id,
          vendorId: vendor.id,
          idempotencyKey: key,
          paymentMethod: body.paymentMethod,
          customerPhone,
          dropLat: body.dropLat,
          dropLng: body.dropLng,
          landmark: body.landmark,
          note: body.note || null,
          deliveryOtp: String(randomInt(1000, 10_000)),
          commissionBps: vendor.commissionBps,
          commissionPaise,
          netPayableVendorPaise: amounts.itemTotalPaise - commissionPaise,
          items: { create: lines },
          history: { create: { status: "PENDING", actorId: user.id, note: "Cash on delivery selected" } },
        },
        include: orderInclude,
      });
      return { order: created, isNew: true };
    });
    if (isNew) notifier.order(order.id, "PLACED", user.id);
    return ok(orderView(order, "USER"));
  });

  app.get("/v1/orders", { preHandler: guard("USER") }, async (req) => {
    const orders = await prisma.order.findMany({
      where: { customerId: req.user.id },
      include: orderInclude,
      orderBy: { createdAt: "desc" },
      take: 100,
    });
    return ok(orders.map((o) => orderView(o, "USER")));
  });

  app.get<IdParams>("/v1/orders/:id", { preHandler: guard("USER") }, async (req) =>
    ok(await loadOrderView(prisma, { id: req.params.id, customerId: req.user.id }, "USER")),
  );

  app.post<IdParams>("/v1/orders/:id/cancel", { preHandler: guard("USER") }, async (req) => {
    const note = parse(reason, req.body).reason || "Cancelled by customer";
    const scope = { id: req.params.id, customerId: req.user.id };
    await prisma.$transaction((tx) =>
      moveOrder(tx, {
        scope,
        from: ["PENDING", "ACCEPTED"],
        to: "CANCELLED",
        actorId: req.user.id,
        note,
        data: { cancelReason: note },
        error: "This order can no longer be cancelled because the shop has started preparing it.",
      }),
    );
    notifier.order(scope.id, "CANCELLED", req.user.id);
    return ok(await loadOrderView(prisma, scope, "USER"));
  });
}
