import { z } from "zod";
import { cashByRider } from "../domain/cash.js";
import { assignWaitingOrders } from "../domain/dispatch.js";
import { loadOrderView, moveOrder, orderInclude, orderView } from "../domain/orders.js";
import type { RiderCashDeposit, User } from "../generated/prisma/client.js";
import type { RiderGetPayload } from "../generated/prisma/models.js";
import { ApiError } from "../http/errors.js";
import { lat, lng, parse } from "../http/validate.js";
import { type IdParams, ok, type RouteDeps } from "./deps.js";

const MAX_OTP_TRIES = 5;
const OTP_LOCK_S = 15 * 60;

export const riderInclude = { user: { select: { name: true, isActive: true } } } as const;
export type RiderWithName = RiderGetPayload<{ include: typeof riderInclude }>;

export const riderView = (r: RiderWithName) => ({
  id: r.id,
  userId: r.userId,
  name: r.user.name ?? "Rider",
  contactPhone: r.contactPhone,
  vehicleNumber: r.vehicleNumber,
  dlNumber: r.dlNumber,
  aadhaarLast4: r.aadhaarLast4,
  isActive: r.user.isActive,
  isVerified: r.isVerified,
  verifiedAt: r.verifiedAt,
  isAvailable: r.isAvailable,
  lastAssignedAt: r.lastAssignedAt,
  lastLat: r.lastLat,
  lastLng: r.lastLng,
  locationAt: r.locationAt,
});

export const depositView = (d: RiderCashDeposit) => ({
  id: d.id,
  riderId: d.riderId,
  amountPaise: d.amountPaise,
  note: d.note,
  createdAt: d.createdAt,
});

const availabilityBody = z.object({ isAvailable: z.boolean() });
const locationBody = z.object({ lat, lng });
const deliverBody = z.object({ otp: z.string().trim().regex(/^\d{4}$/, "Enter the 4-digit delivery OTP") });

const FAIL_REASONS = {
  CUSTOMER_UNREACHABLE: "customer could not be reached",
  CUSTOMER_REFUSED: "customer refused the order",
  WRONG_ADDRESS: "address was wrong or not found",
} as const;
const failBody = z.object({
  reason: z.enum(Object.keys(FAIL_REASONS) as (keyof typeof FAIL_REASONS)[], "Choose why the delivery failed"),
});

export function riderRoutes({ app, prisma, redis, notifier, guard }: RouteDeps) {
  const riderOnly = { preHandler: guard("RIDER") };

  const me = async (user: User): Promise<RiderWithName> => {
    const rider = await prisma.rider.findUnique({ where: { userId: user.id }, include: riderInclude });
    if (!rider) throw new ApiError(404, "NOT_FOUND", "No rider profile is linked to this account.");
    return rider;
  };

  app.get("/v1/rider/me", riderOnly, async (req) => ok(riderView(await me(req.user))));

  app.patch("/v1/rider/me/availability", riderOnly, async (req) => {
    const { isAvailable } = parse(availabilityBody, req.body);
    const rider = await me(req.user);
    if (isAvailable && !rider.isVerified) {
      throw new ApiError(403, "UNVERIFIED_RIDER", "Admin must verify your account before you can go online.");
    }
    const updated = await prisma.rider.update({
      where: { id: rider.id },
      data: { isAvailable },
      include: riderInclude,
    });
    // Someone may have been waiting for a rider to come online.
    if (isAvailable) {
      try {
        for (const id of await assignWaitingOrders(prisma)) notifier.order(id, "ASSIGNED");
      } catch (err) {
        req.log.error(err);
      }
    }
    return ok(riderView(updated));
  });

  app.post("/v1/rider/me/location", riderOnly, async (req) => {
    const at = parse(locationBody, req.body);
    const rider = await me(req.user);
    const updated = await prisma.rider.update({
      where: { id: rider.id },
      data: { lastLat: at.lat, lastLng: at.lng, locationAt: new Date() },
      include: riderInclude,
    });
    return ok(riderView(updated));
  });

  app.get("/v1/rider/orders", riderOnly, async (req) => {
    const rider = await me(req.user);
    const orders = await prisma.order.findMany({
      where: { riderId: rider.id },
      include: orderInclude,
      orderBy: { createdAt: "desc" },
      take: 200,
    });
    return ok(orders.map((o) => orderView(o, "RIDER")));
  });

  app.post<IdParams>("/v1/rider/orders/:id/pickup", riderOnly, async (req) => {
    const scope = { id: req.params.id, riderId: (await me(req.user)).id };
    await prisma.$transaction((tx) =>
      moveOrder(tx, {
        scope,
        from: ["READY"],
        to: "OUT_FOR_DELIVERY",
        actorId: req.user.id,
        note: "Picked up by rider",
        error: "The shop must mark this order Ready before pickup.",
      }),
    );
    notifier.order(scope.id, "OUT_FOR_DELIVERY", req.user.id);
    return ok(await loadOrderView(prisma, scope, "RIDER"));
  });

  app.post<IdParams>("/v1/rider/orders/:id/deliver", riderOnly, async (req) => {
    const { otp } = parse(deliverBody, req.body);
    const scope = { id: req.params.id, riderId: (await me(req.user)).id };
    const order = await prisma.order.findFirst({ where: scope });
    if (!order) throw new ApiError(404, "NOT_FOUND", "Assigned order not found for this rider.");
    if (order.status !== "OUT_FOR_DELIVERY") {
      throw new ApiError(409, "INVALID_TRANSITION", "Pick up the order before completing the delivery.");
    }

    // Counted before comparing, so a 4-digit code cannot be guessed by trying many at once.
    const triesKey = `deliver:tries:${order.id}`;
    await redis.set(triesKey, 0, "EX", OTP_LOCK_S, "NX");
    if ((await redis.incr(triesKey)) > MAX_OTP_TRIES) {
      throw new ApiError(429, "OTP_LOCKED", "Too many wrong codes. Please wait 15 minutes or contact SheD support.");
    }
    if (otp !== order.deliveryOtp) {
      throw new ApiError(400, "OTP_MISMATCH", "Incorrect delivery OTP. Ask the customer for the 4-digit code.");
    }

    const now = new Date();
    const cod = order.paymentMethod === "COD";
    await prisma.$transaction((tx) =>
      moveOrder(tx, {
        scope,
        from: ["OUT_FOR_DELIVERY"],
        to: "DELIVERED",
        actorId: req.user.id,
        note: cod ? "Delivered and COD collected" : "Delivered (UPI)",
        data: { deliveredAt: now, ...(cod && { cashCollectedAt: now, paymentStatus: "PAID" as const }) },
      }),
    );
    await redis.del(triesKey);
    notifier.order(scope.id, "DELIVERED", req.user.id);
    return ok(await loadOrderView(prisma, scope, "RIDER"));
  });

  app.post<IdParams>("/v1/rider/orders/:id/fail", riderOnly, async (req) => {
    const note = `Delivery failed: ${FAIL_REASONS[parse(failBody, req.body).reason]}`;
    const scope = { id: req.params.id, riderId: (await me(req.user)).id };
    await prisma.$transaction((tx) =>
      moveOrder(tx, {
        scope,
        from: ["OUT_FOR_DELIVERY"],
        to: "CANCELLED",
        actorId: req.user.id,
        note,
        data: { cancelReason: note },
        error: "Only an order you have picked up can be marked as failed.",
      }),
    );
    notifier.order(scope.id, "CANCELLED", req.user.id);
    return ok(await loadOrderView(prisma, scope, "RIDER"));
  });

  app.get("/v1/rider/cash", riderOnly, async (req) => {
    const rider = await me(req.user);
    const [cash, deposits] = await Promise.all([
      cashByRider(prisma, rider.id),
      prisma.riderCashDeposit.findMany({ where: { riderId: rider.id }, orderBy: { createdAt: "desc" }, take: 50 }),
    ]);
    return ok({ ...cash(rider.id), deposits: deposits.map(depositView) });
  });
}
