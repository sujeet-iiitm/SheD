import { z } from "zod";
import { publicUser } from "../auth/session.js";
import { cashByRider, dueByVendor } from "../domain/cash.js";
import { lockDispatch } from "../domain/dispatch.js";
import { ACTIVE, loadOrderView, moveOrder, orderInclude, orderView } from "../domain/orders.js";
import { getSettings } from "../domain/pricing.js";
import type { AuditLog, OrderStatus, Prisma, Role, User, VendorPayout } from "../generated/prisma/client.js";
import { ApiError } from "../http/errors.js";
import { email, lat, lng, parse, phone, reason, text } from "../http/validate.js";
import { settingsView } from "./account.js";
import { type IdParams, ok, type RouteDeps } from "./deps.js";
import { depositView, riderInclude, riderView } from "./rider.js";
import { vendorView } from "./vendor.js";

const range = z.enum(["today", "last7Days", "last30Days", "allTime"]).default("allTime");
const commissionBps = z.number().int().min(0).max(10_000, "Commission must be between 0% and 100%");
const userPatch = z
  .object({ isActive: z.boolean().optional(), codBlocked: z.boolean().optional() })
  .refine((b) => b.isActive !== undefined || b.codBlocked !== undefined, "Nothing to change");
const amountPaise = z.number().int().min(1, "Amount must be greater than ₹0").max(2_000_000_000);

const vendorBody = z.object({
  type: z.enum(["FOOD", "GROCERY"]),
  name: text("Shop name", 1, 100),
  ownerEmail: email,
  contactPhone: phone,
  address: text("Address", 1, 200),
  lat: lat.optional(),
  lng: lng.optional(),
  prepTimeMins: z.number().int().min(1).max(180, "Prep time must be between 1 and 180 minutes"),
  commissionBps,
  fssaiNo: z.string().trim().max(20).optional(),
  tagline: z.string().trim().max(120).optional(),
});
const vendorPatch = z.object({ isActive: z.boolean().optional(), commissionBps: commissionBps.optional() });
const riderBody = z.object({
  name: text("Rider name", 1, 80),
  email,
  contactPhone: phone,
  vehicleNumber: text("Vehicle number", 1, 20).transform((s) => s.toUpperCase()),
  dlNumber: text("Driving licence number", 1, 30).transform((s) => s.toUpperCase()),
  aadhaarLast4: z.string().trim().regex(/^\d{4}$/, "Enter only the last 4 digits of Aadhaar"),
});
const payoutBody = z
  .object({
    vendorId: z.string().min(1),
    amountPaise,
    reference: text("Payment reference", 1, 100),
    periodFrom: z.iso.datetime({ offset: true }).transform((s) => new Date(s)),
    periodTo: z.iso.datetime({ offset: true }).transform((s) => new Date(s)),
  })
  .refine((p) => p.periodFrom <= p.periodTo, "The payout period must start before it ends");
const depositBody = z.object({ amountPaise, note: z.string().trim().max(200).optional() });
const settingsBody = z.object({
  centerLat: lat,
  centerLng: lng,
  radiusKm: z.number().min(0.5, "Radius must be 0.5 to 30 km").max(30, "Radius must be 0.5 to 30 km"),
  roadFactor: z.number().min(1, "Road factor must be 1.0 to 3.0").max(3, "Road factor must be 1.0 to 3.0"),
  codBasePaise: z.number().int().min(0),
  codBaseKm: z.number().min(0),
  codPerKmPaise: z.number().int().min(0),
  codMaxPaise: z.number().int().min(0),
  feeTiers: z.array(z.object({ upToKm: z.number().positive(), feePaise: z.number().int().min(0) })).min(1).max(20),
});

/** Start of the range. "Today" begins at midnight in India, wherever the server runs. */
function since(r: z.output<typeof range>): Prisma.DateTimeFilter | undefined {
  const DAY = 86_400_000;
  const IST = 5.5 * 3_600_000;
  const now = Date.now();
  if (r === "allTime") return undefined;
  if (r === "today") return { gte: new Date(Math.floor((now + IST) / DAY) * DAY - IST) };
  return { gte: new Date(now - (r === "last7Days" ? 7 : 30) * DAY) };
}

const rupees = (paise: number) => `₹${(paise / 100).toFixed(paise % 100 ? 2 : 0)}`;

const payoutView = (p: VendorPayout & { vendor: { name: string } }) => ({
  id: p.id,
  vendorId: p.vendorId,
  vendorName: p.vendor.name,
  amountPaise: p.amountPaise,
  periodFrom: p.periodFrom,
  periodTo: p.periodTo,
  reference: p.reference,
  createdAt: p.createdAt,
});

const auditView = (a: AuditLog) => ({
  id: a.id,
  actorId: a.actorId,
  action: a.action,
  entity: a.entity,
  entityId: a.entityId,
  summary: (a.meta as { summary?: string } | null)?.summary ?? a.action,
  createdAt: a.createdAt,
});

const log = (
  tx: Prisma.TransactionClient,
  actorId: string,
  action: string,
  entity: string,
  entityId: string,
  summary: string,
) => tx.auditLog.create({ data: { actorId, action, entity, entityId, meta: { summary } } });

/** Finds or pre-registers the account that will sign in with this Google email, and gives it the staff role. */
async function staffAccount(tx: Prisma.TransactionClient, address: string, role: Role, name?: string) {
  const user = await tx.user.findUnique({ where: { email: address } });
  if (user && user.role !== "USER" && user.role !== role) {
    throw new ApiError(409, "EMAIL_IN_USE", `This email already belongs to a ${user.role.toLowerCase()} account.`);
  }
  return tx.user.upsert({
    where: { email: address },
    update: { role, ...(name && { name }) },
    create: { email: address, role, name: name ?? null },
  });
}

export function adminRoutes({ app, prisma, notifier, guard }: RouteDeps) {
  const adminOnly = { preHandler: guard("ADMIN") };

  app.get("/v1/admin/overview", adminOnly, async (req) => {
    const createdAt = since(parse(z.object({ range }), req.query).range);
    const where = createdAt ? { createdAt } : {};
    const [groups, unassigned, refunds, vendors, paid, due, riders, cash] = await Promise.all([
      prisma.order.groupBy({
        by: ["vendorId", "status"],
        where,
        _count: true,
        _sum: {
          totalPaise: true,
          itemTotalPaise: true,
          commissionPaise: true,
          deliveryFeePaise: true,
          codFeePaise: true,
          netPayableVendorPaise: true,
        },
      }),
      prisma.order.count({
        where: { ...where, riderId: null, status: { in: ["ACCEPTED", "PREPARING", "READY"] } },
      }),
      prisma.order.aggregate({
        where: { ...where, paymentStatus: "REFUND_PENDING" },
        _count: true,
        _sum: { totalPaise: true },
      }),
      prisma.vendor.findMany(),
      prisma.vendorPayout.groupBy({ by: ["vendorId"], where, _sum: { amountPaise: true } }),
      dueByVendor(prisma),
      prisma.rider.findMany({ select: { id: true, isVerified: true, isAvailable: true } }),
      cashByRider(prisma),
    ]);

    type Group = (typeof groups)[number];
    const count = (gs: Group[], ...statuses: OrderStatus[]) =>
      gs.reduce((n, g) => n + (statuses.length === 0 || statuses.includes(g.status) ? g._count : 0), 0);
    // Money counts only once an order is delivered.
    const delivered = (gs: Group[], field: keyof Group["_sum"]) =>
      gs.reduce((n, g) => n + (g.status === "DELIVERED" ? (g._sum[field] ?? 0) : 0), 0);
    const paidTo = new Map(paid.map((p) => [p.vendorId, p._sum.amountPaise ?? 0]));

    const vendorBreakdown = vendors
      .map((v) => {
        const gs = groups.filter((g) => g.vendorId === v.id);
        return {
          vendor: vendorView(v),
          totalOrders: count(gs),
          deliveredOrders: count(gs, "DELIVERED"),
          cancelledOrders: count(gs, "CANCELLED"),
          rejectedOrders: count(gs, "REJECTED"),
          itemGmvPaise: delivered(gs, "itemTotalPaise"),
          commissionProfitPaise: delivered(gs, "commissionPaise"),
          deliveryFeesPaise: delivered(gs, "deliveryFeePaise"),
          codFeesPaise: delivered(gs, "codFeePaise"),
          netPayablePaise: delivered(gs, "netPayableVendorPaise"),
          paidOutPaise: paidTo.get(v.id) ?? 0,
        };
      })
      .sort((a, b) => b.commissionProfitPaise - a.commissionProfitPaise);

    return ok({
      totalOrders: count(groups),
      activeOrders: count(groups, ...ACTIVE),
      deliveredOrders: count(groups, "DELIVERED"),
      customerCancelledOrders: count(groups, "CANCELLED"),
      vendorRejectedOrders: count(groups, "REJECTED"),
      unassignedOrders: unassigned,
      pendingRefundOrders: refunds._count,
      pendingRefundPaise: refunds._sum.totalPaise ?? 0,
      gmvPaise: delivered(groups, "totalPaise"),
      itemGmvPaise: delivered(groups, "itemTotalPaise"),
      commissionProfitPaise: delivered(groups, "commissionPaise"),
      deliveryFeesPaise: delivered(groups, "deliveryFeePaise"),
      codFeesPaise: delivered(groups, "codFeePaise"),
      netPayableToVendorsPaise: delivered(groups, "netPayableVendorPaise"),
      pendingVendorPayoutsPaise: vendors.reduce((n, v) => n + due(v.id), 0),
      totalRiderCashInHandPaise: riders.reduce((n, r) => {
        const c = cash(r.id);
        return n + c.collectedCodPaise - c.depositedPaise;
      }, 0),
      openVendors: vendors.filter((v) => v.isActive && v.isOpen).length,
      totalVendors: vendors.length,
      onlineVerifiedRiders: riders.filter((r) => r.isVerified && r.isAvailable).length,
      totalVerifiedRiders: riders.filter((r) => r.isVerified).length,
      pendingVerificationRiders: riders.filter((r) => !r.isVerified).length,
      vendorBreakdown,
    });
  });

  // ---- Orders ----

  app.get("/v1/admin/orders", adminOnly, async (req) => {
    const query = parse(z.object({ range, vendorId: z.string().optional() }), req.query);
    const createdAt = since(query.range);
    const orders = await prisma.order.findMany({
      where: { ...(createdAt && { createdAt }), ...(query.vendorId && { vendorId: query.vendorId }) },
      include: orderInclude,
      orderBy: { createdAt: "desc" },
      take: 500,
    });
    return ok(orders.map((o) => orderView(o, "ADMIN")));
  });

  app.post<IdParams>("/v1/admin/orders/:id/assign", adminOnly, async (req) => {
    const { riderId } = parse(z.object({ riderId: z.string().min(1) }), req.body);
    const { id } = req.params;
    await prisma.$transaction(async (tx) => {
      await lockDispatch(tx);
      const rider = await tx.rider.findUnique({ where: { id: riderId }, include: riderInclude });
      if (!rider) throw new ApiError(404, "NOT_FOUND", "Rider not found.");
      if (!rider.user.isActive) throw new ApiError(409, "RIDER_BLOCKED", "This rider is blocked.");
      if (!rider.isVerified) throw new ApiError(409, "UNVERIFIED_RIDER", "Cannot assign an unverified rider.");
      const set = await tx.order.updateMany({ where: { id, status: { in: ACTIVE } }, data: { riderId } });
      const order = await tx.order.findUnique({ where: { id } });
      if (!order) throw new ApiError(404, "NOT_FOUND", "Order not found.");
      if (set.count === 0) {
        throw new ApiError(409, "INVALID_TRANSITION", "Cannot assign a rider to a completed or cancelled order.");
      }
      const name = rider.user.name ?? "rider";
      await tx.rider.update({ where: { id: riderId }, data: { lastAssignedAt: new Date() } });
      await tx.orderStatusHistory.create({
        data: { orderId: id, status: order.status, actorId: req.user.id, note: `Assigned to ${name} by admin` },
      });
      await log(tx, req.user.id, "ASSIGN_RIDER", "Order", id, `Assigned order #${order.orderNo} to ${name}`);
    });
    notifier.order(id, "ASSIGNED", req.user.id);
    return ok(await loadOrderView(prisma, { id }, "ADMIN"));
  });

  app.post<IdParams>("/v1/admin/orders/:id/cancel", adminOnly, async (req) => {
    const note = parse(reason, req.body).reason || "Cancelled by admin";
    const { id } = req.params;
    await prisma.$transaction(async (tx) => {
      await moveOrder(tx, {
        scope: { id },
        from: ACTIVE,
        to: "CANCELLED",
        actorId: req.user.id,
        note,
        data: { cancelReason: note },
        error: "Order is already finished.",
      });
      const { orderNo } = await tx.order.findUniqueOrThrow({ where: { id } });
      await log(tx, req.user.id, "CANCEL_ORDER", "Order", id, `Cancelled order #${orderNo}: ${note}`);
    });
    notifier.order(id, "CANCELLED", req.user.id);
    return ok(await loadOrderView(prisma, { id }, "ADMIN"));
  });

  app.post<IdParams>("/v1/admin/orders/:id/refund-processed", adminOnly, async (req) => {
    const { id } = req.params;
    await prisma.$transaction(async (tx) => {
      const done = await tx.order.updateMany({
        where: { id, paymentStatus: "REFUND_PENDING" },
        data: { paymentStatus: "REFUNDED" },
      });
      const order = await tx.order.findUnique({ where: { id } });
      if (!order) throw new ApiError(404, "NOT_FOUND", "Order not found.");
      if (done.count === 0) {
        throw new ApiError(409, "INVALID_PAYMENT_STATUS", "This order is not awaiting a refund.");
      }
      await tx.orderStatusHistory.create({
        data: { orderId: id, status: order.status, actorId: req.user.id, note: "Refund marked processed by admin" },
      });
      await log(tx, req.user.id, "MARK_REFUNDED", "Order", id, `Marked refund processed for order #${order.orderNo}`);
    });
    return ok(await loadOrderView(prisma, { id }, "ADMIN"));
  });

  // ---- Shops ----

  app.get("/v1/admin/vendors", adminOnly, async () => {
    const vendors = await prisma.vendor.findMany({ orderBy: { createdAt: "desc" } });
    return ok(vendors.map(vendorView));
  });

  app.post("/v1/admin/vendors", adminOnly, async (req) => {
    const { ownerEmail, ...body } = parse(vendorBody, req.body);
    const s = await getSettings(prisma);
    const vendor = await prisma.$transaction(async (tx) => {
      const owner = await staffAccount(tx, ownerEmail, "VENDOR");
      if (await tx.vendor.findFirst({ where: { ownerId: owner.id } })) {
        throw new ApiError(409, "OWNER_HAS_SHOP", "This email already owns a shop.");
      }
      const created = await tx.vendor.create({
        data: {
          ...body,
          ownerId: owner.id,
          lat: body.lat ?? s.centerLat,
          lng: body.lng ?? s.centerLng,
          fssaiNo: body.fssaiNo || null,
          tagline: body.tagline || null,
        },
      });
      const pct = (body.commissionBps / 100).toFixed(2);
      await log(tx, req.user.id, "CREATE_VENDOR", "Vendor", created.id, `Added shop "${created.name}" (${pct}%)`);
      return created;
    });
    return ok(vendorView(vendor));
  });

  app.patch<IdParams>("/v1/admin/vendors/:id", adminOnly, async (req) => {
    const body = parse(vendorPatch, req.body);
    const { id } = req.params;
    const vendor = await prisma.$transaction(async (tx) => {
      const changed = await tx.vendor.updateMany({
        where: { id },
        data: {
          ...(body.commissionBps !== undefined && { commissionBps: body.commissionBps }),
          ...(body.isActive !== undefined && { isActive: body.isActive }),
          ...(body.isActive === false && { isOpen: false }),
        },
      });
      if (changed.count === 0) throw new ApiError(404, "NOT_FOUND", "Shop not found.");
      const v = await tx.vendor.findUniqueOrThrow({ where: { id } });
      const pct = (v.commissionBps / 100).toFixed(2);
      await log(tx, req.user.id, "UPDATE_VENDOR", "Vendor", id, `Updated ${v.name} (active: ${v.isActive}, ${pct}%)`);
      return v;
    });
    return ok(vendorView(vendor));
  });

  // ---- Customers and blocking ----

  const customerView = async (users: User[]) => {
    const counts = await prisma.order.groupBy({
      by: ["customerId", "status"],
      where: { customerId: { in: users.map((u) => u.id) } },
      _count: true,
    });
    return users.map((u) => {
      const mine = counts.filter((c) => c.customerId === u.id);
      const sum = (...statuses: OrderStatus[]) =>
        mine.reduce((n, c) => n + (statuses.length === 0 || statuses.includes(c.status) ? c._count : 0), 0);
      return {
        ...publicUser(u),
        totalOrders: sum(),
        deliveredOrders: sum("DELIVERED"),
        cancelledOrders: sum("CANCELLED"),
      };
    });
  };

  app.get("/v1/admin/customers", adminOnly, async (req) => {
    const { q } = parse(z.object({ q: z.string().trim().max(80).default("") }), req.query);
    const has = { contains: q, mode: "insensitive" as const };
    const users = await prisma.user.findMany({
      where: { role: "USER", ...(q && { OR: [{ name: has }, { email: has }, { phone: has }] }) },
      orderBy: { createdAt: "desc" },
      take: 50,
    });
    return ok(await customerView(users));
  });

  app.patch<IdParams>("/v1/admin/users/:id", adminOnly, async (req) => {
    const body = parse(userPatch, req.body);
    const { id } = req.params;
    const user = await prisma.$transaction(async (tx) => {
      // The same lock as dispatch, so a rider cannot be given an order while being blocked.
      await lockDispatch(tx);
      const target = await tx.user.findUnique({ where: { id }, include: { rider: true } });
      if (!target) throw new ApiError(404, "NOT_FOUND", "User not found.");
      if (target.role === "ADMIN") throw new ApiError(403, "FORBIDDEN", "An admin account cannot be blocked.");
      if (target.role === "VENDOR") {
        throw new ApiError(409, "USE_SHOP_SWITCH", "To stop a vendor, switch their shop off instead.");
      }
      const saved = await tx.user.update({
        where: { id },
        data: {
          ...(body.isActive !== undefined && { isActive: body.isActive }),
          ...(body.codBlocked !== undefined && { codBlocked: body.codBlocked }),
        },
      });
      if (body.isActive === false && target.rider) {
        await tx.rider.update({ where: { id: target.rider.id }, data: { isAvailable: false } });
        // Orders not picked up yet go back to the queue; the sweep finds another rider.
        await tx.order.updateMany({
          where: { riderId: target.rider.id, status: { in: ["ACCEPTED", "PREPARING", "READY"] } },
          data: { riderId: null },
        });
      }
      const summary = `Updated ${saved.name ?? saved.email} (active: ${saved.isActive}, COD blocked: ${saved.codBlocked})`;
      await log(tx, req.user.id, "UPDATE_USER", "User", id, summary);
      return saved;
    });
    return ok((await customerView([user]))[0]);
  });

  // ---- Riders ----

  app.get("/v1/admin/riders", adminOnly, async () => {
    const [riders, counts, cash] = await Promise.all([
      prisma.rider.findMany({
        include: { ...riderInclude, deposits: { orderBy: { createdAt: "desc" }, take: 50 } },
        orderBy: { createdAt: "desc" },
      }),
      prisma.order.groupBy({ by: ["riderId", "status"], where: { riderId: { not: null } }, _count: true }),
      cashByRider(prisma),
    ]);
    return ok(
      riders.map((r) => {
        const mine = counts.filter((c) => c.riderId === r.id);
        const sum = (statuses: OrderStatus[]) =>
          mine.reduce((n, c) => n + (statuses.includes(c.status) ? c._count : 0), 0);
        return {
          rider: riderView(r),
          activeOrdersCount: sum(ACTIVE),
          deliveredOrdersCount: sum(["DELIVERED"]),
          cashSummary: { ...cash(r.id), deposits: r.deposits.map(depositView) },
        };
      }),
    );
  });

  app.post("/v1/admin/riders", adminOnly, async (req) => {
    const { name, email: address, ...body } = parse(riderBody, req.body);
    const rider = await prisma.$transaction(async (tx) => {
      const user = await staffAccount(tx, address, "RIDER", name);
      if (await tx.rider.findUnique({ where: { userId: user.id } })) {
        throw new ApiError(409, "RIDER_EXISTS", "This email already belongs to a rider.");
      }
      const created = await tx.rider.create({ data: { ...body, userId: user.id }, include: riderInclude });
      const summary = `Added rider ${name} (Aadhaar XXXX-${body.aadhaarLast4})`;
      await log(tx, req.user.id, "CREATE_RIDER", "Rider", created.id, summary);
      return created;
    });
    return ok(riderView(rider));
  });

  app.post<IdParams>("/v1/admin/riders/:id/verify", adminOnly, async (req) => {
    const { id } = req.params;
    const rider = await prisma.$transaction(async (tx) => {
      const done = await tx.rider.updateMany({
        where: { id, isVerified: false },
        data: { isVerified: true, verifiedAt: new Date() },
      });
      const r = await tx.rider.findUnique({ where: { id }, include: riderInclude });
      if (!r) throw new ApiError(404, "NOT_FOUND", "Rider not found.");
      if (done.count) await log(tx, req.user.id, "VERIFY_RIDER", "Rider", id, `Verified rider ${r.user.name}`);
      return r;
    });
    return ok(riderView(rider));
  });

  app.post<IdParams>("/v1/admin/riders/:id/deposits", adminOnly, async (req) => {
    const body = parse(depositBody, req.body);
    const { id } = req.params;
    const deposit = await prisma.$transaction(async (tx) => {
      // The row lock makes a double tap wait, so the second one sees the first deposit.
      await tx.$queryRaw`SELECT id FROM "Rider" WHERE id = ${id} FOR UPDATE`;
      const rider = await tx.rider.findUnique({ where: { id }, include: riderInclude });
      if (!rider) throw new ApiError(404, "NOT_FOUND", "Rider not found.");
      const c = (await cashByRider(tx, id))(id);
      const inHand = c.collectedCodPaise - c.depositedPaise;
      if (body.amountPaise > inHand) {
        throw new ApiError(409, "AMOUNT_TOO_HIGH", `This rider only has ${rupees(inHand)} cash in hand.`);
      }
      const created = await tx.riderCashDeposit.create({
        data: { riderId: id, amountPaise: body.amountPaise, note: body.note || "Admin-recorded deposit" },
      });
      const summary = `Recorded ${rupees(body.amountPaise)} cash deposit from ${rider.user.name}`;
      await log(tx, req.user.id, "RECORD_DEPOSIT", "RiderCashDeposit", created.id, summary);
      return created;
    });
    return ok(depositView(deposit));
  });

  // ---- Finance & settings ----

  app.get("/v1/admin/payouts", adminOnly, async () => {
    const payouts = await prisma.vendorPayout.findMany({
      include: { vendor: { select: { name: true } } },
      orderBy: { createdAt: "desc" },
      take: 200,
    });
    return ok(payouts.map(payoutView));
  });

  app.post("/v1/admin/payouts", adminOnly, async (req) => {
    const body = parse(payoutBody, req.body);
    const payout = await prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Vendor" WHERE id = ${body.vendorId} FOR UPDATE`;
      const vendor = await tx.vendor.findUnique({ where: { id: body.vendorId } });
      if (!vendor) throw new ApiError(404, "NOT_FOUND", "Shop not found.");
      const due = (await dueByVendor(tx, vendor.id))(vendor.id);
      if (body.amountPaise > due) {
        throw new ApiError(409, "AMOUNT_TOO_HIGH", `Only ${rupees(due)} is due to this shop.`);
      }
      const created = await tx.vendorPayout.create({ data: body, include: { vendor: { select: { name: true } } } });
      const summary = `Paid ${rupees(body.amountPaise)} to ${vendor.name} (${body.reference})`;
      await log(tx, req.user.id, "RECORD_PAYOUT", "VendorPayout", created.id, summary);
      return created;
    });
    return ok(payoutView(payout));
  });

  app.patch("/v1/admin/settings", adminOnly, async (req) => {
    const body = parse(settingsBody, req.body);
    const saved = await prisma.$transaction(async (tx) => {
      const summary = `Updated settings (radius ${body.radiusKm} km, road factor ${body.roadFactor})`;
      await log(tx, req.user.id, "UPDATE_SETTINGS", "PlatformSetting", "1", summary);
      return tx.platformSetting.update({ where: { id: 1 }, data: body });
    });
    return ok(settingsView(saved));
  });

  app.get("/v1/admin/audit-logs", adminOnly, async () => {
    const logs = await prisma.auditLog.findMany({ orderBy: { createdAt: "desc" }, take: 100 });
    return ok(logs.map(auditView));
  });
}
