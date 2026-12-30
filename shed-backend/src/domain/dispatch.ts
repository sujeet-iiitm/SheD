import { randomInt } from "node:crypto";
import type { OrderStatus, PrismaClient } from "../generated/prisma/client.js";
import type { TransactionClient } from "../generated/prisma/internal/prismaNamespace.js";

export const RECENT_MS = 10 * 60_000;
const WAITING: OrderStatus[] = ["ACCEPTED", "PREPARING", "READY"];

type Candidate = { id: string; lastAssignedAt: Date | null };

/**
 * Chooses who gets the next order:
 *  - Riders with no order in the last 10 minutes are equally free, so one is picked at random.
 *  - If every rider got one in the last 10 minutes, the least recently assigned rider is picked.
 */
export function pickRider<T extends Candidate>(
  riders: T[],
  now = new Date(),
  random: (max: number) => number = randomInt,
): T | undefined {
  if (riders.length === 0) return undefined;
  const at = (r: T) => r.lastAssignedAt?.getTime() ?? 0;
  const free = riders.filter((r) => now.getTime() - at(r) >= RECENT_MS);
  if (free.length > 0) return free[random(free.length)];
  return riders.reduce((oldest, r) => (at(r) < at(oldest) ? r : oldest));
}

/** One assignment at a time, so two orders accepted together cannot see the same rider as free. */
export const lockDispatch = (tx: TransactionClient) => tx.$executeRaw`SELECT pg_advisory_xact_lock(7433)`;

/** Returns the chosen rider's ID, or null if nobody is online or the order no longer needs a rider. */
export function assignRider(prisma: PrismaClient, orderId: string): Promise<string | null> {
  return prisma.$transaction(async (tx) => {
    await lockDispatch(tx);
    const order = await tx.order.findFirst({
      where: { id: orderId, riderId: null, status: { in: WAITING } },
    });
    if (!order) return null;

    const riders = await tx.rider.findMany({
      where: { isAvailable: true, isVerified: true, user: { isActive: true } },
      include: { user: { select: { name: true } } },
    });
    const rider = pickRider(riders);
    if (!rider) return null;

    // The status may have changed since the read above, e.g. the customer cancelled.
    const taken = await tx.order.updateMany({
      where: { id: order.id, riderId: null, status: { in: WAITING } },
      data: { riderId: rider.id },
    });
    if (taken.count === 0) return null;
    await tx.rider.update({ where: { id: rider.id }, data: { lastAssignedAt: new Date() } });
    await tx.orderStatusHistory.create({
      data: { orderId: order.id, status: order.status, note: `Assigned to ${rider.user.name ?? "rider"}` },
    });
    return rider.id;
  });
}

/** Retries orders that found no rider earlier, oldest first. Returns the orders that got one. */
export async function assignWaitingOrders(prisma: PrismaClient): Promise<string[]> {
  const waiting = await prisma.order.findMany({
    where: { riderId: null, status: { in: WAITING } },
    orderBy: { createdAt: "asc" },
    select: { id: true },
    take: 50,
  });
  const assigned: string[] = [];
  for (const { id } of waiting) if (await assignRider(prisma, id)) assigned.push(id);
  return assigned;
}
