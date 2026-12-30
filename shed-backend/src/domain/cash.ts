import type { Prisma, PrismaClient } from "../generated/prisma/client.js";

type Db = PrismaClient | Prisma.TransactionClient;

/** COD money each rider has collected and handed in, keyed by rider ID. */
export async function cashByRider(db: Db, riderId?: string) {
  const where = riderId ? { riderId } : {};
  // One after the other: inside a transaction both use the same connection.
  const collected = await db.order.groupBy({
    by: ["riderId"],
    where: { ...where, status: "DELIVERED", paymentMethod: "COD" },
    _sum: { totalPaise: true },
  });
  const deposited = await db.riderCashDeposit.groupBy({ by: ["riderId"], where, _sum: { amountPaise: true } });
  const col = new Map(collected.map((c) => [c.riderId, c._sum.totalPaise ?? 0]));
  const dep = new Map(deposited.map((d) => [d.riderId, d._sum.amountPaise ?? 0]));
  return (id: string) => ({ collectedCodPaise: col.get(id) ?? 0, depositedPaise: dep.get(id) ?? 0 });
}

/** All-time earnings minus payouts for each vendor, keyed by vendor ID. */
export async function dueByVendor(db: Db, vendorId?: string) {
  const where = vendorId ? { vendorId } : {};
  const earned = await db.order.groupBy({
    by: ["vendorId"],
    where: { ...where, status: "DELIVERED" },
    _sum: { netPayableVendorPaise: true },
  });
  const paid = await db.vendorPayout.groupBy({ by: ["vendorId"], where, _sum: { amountPaise: true } });
  const out = new Map(paid.map((p) => [p.vendorId, p._sum.amountPaise ?? 0]));
  const due = new Map(earned.map((e) => [e.vendorId, (e._sum.netPayableVendorPaise ?? 0) - (out.get(e.vendorId) ?? 0)]));
  return (id: string) => Math.max(0, due.get(id) ?? 0);
}
