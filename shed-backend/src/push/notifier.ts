import type { PrismaClient } from "../generated/prisma/client.js";
import { ACCEPT_WITHIN_MS } from "../domain/orders.js";
import type { SendPush } from "./fcm.js";

export type OrderEvent =
  | "PLACED"
  | "ACCEPTED"
  | "REJECTED"
  | "PREPARING"
  | "READY"
  | "ASSIGNED"
  | "OUT_FOR_DELIVERY"
  | "DELIVERED"
  | "CANCELLED";

type Alert = { to: string | undefined; title: string; body: string };
const HOUR_S = 3600;

export type Notifier = {
  /** Tells the people involved, except whoever caused it. Never throws and never delays the caller. */
  order(orderId: string, event: OrderEvent, actorId?: string | null): void;
  /** Resolves once everything started so far has been sent. */
  idle(): Promise<void>;
};

export function makeNotifier(
  prisma: PrismaClient,
  sendPush: SendPush,
  onError: (err: unknown) => void = console.error,
): Notifier {
  const pending = new Set<Promise<void>>();

  async function send(orderId: string, event: OrderEvent, actorId: string | null) {
    const o = await prisma.order.findUnique({
      where: { id: orderId },
      include: {
        vendor: { select: { name: true, ownerId: true } },
        rider: { select: { userId: true } },
        _count: { select: { items: true } },
      },
    });
    if (!o) return;
    const customer = o.customerId;
    const shop = o.vendor.ownerId;
    const rider = o.rider?.userId;
    const no = `#${o.orderNo}`;

    // Shown on lock screens, so never include the delivery OTP, a phone number or an address.
    const alerts: Record<OrderEvent, Alert[]> = {
      PLACED: [
        {
          to: shop,
          title: `New order ${no}`,
          body: `${o._count.items} item(s), ₹${o.itemTotalPaise / 100}. Accept within ${ACCEPT_WITHIN_MS / 60_000} minutes.`,
        },
      ],
      ACCEPTED: [{ to: customer, title: "Order accepted", body: `${o.vendor.name} accepted order ${no}.` }],
      REJECTED: [{ to: customer, title: "Order not accepted", body: `${o.vendor.name}: ${o.cancelReason ?? no}` }],
      PREPARING: [],
      READY: [{ to: rider, title: `Order ${no} is ready`, body: `Pick it up from ${o.vendor.name}.` }],
      ASSIGNED: [{ to: rider, title: `New delivery ${no}`, body: `Pickup from ${o.vendor.name}.` }],
      OUT_FOR_DELIVERY: [
        { to: customer, title: "Your order is on the way", body: `Keep your delivery code ready for order ${no}.` },
      ],
      DELIVERED: [{ to: customer, title: "Order delivered", body: `Order ${no} from ${o.vendor.name} is complete.` }],
      CANCELLED: [customer, shop, rider].map((to) => ({
        to,
        title: `Order ${no} cancelled`,
        body: o.cancelReason ?? "This order was cancelled.",
      })),
    };

    for (const { to, title, body } of alerts[event]) {
      if (!to || to === actorId) continue;
      const devices = await prisma.deviceToken.findMany({
        where: { userId: to, user: { isActive: true } },
        select: { token: true },
      });
      if (devices.length === 0) continue;
      const dead = await sendPush(
        devices.map((d) => d.token),
        {
          title,
          body,
          data: { orderId, event },
          tag: orderId,
          // A new-order alert is useless once the order has expired.
          ttlSeconds: event === "PLACED" ? ACCEPT_WITHIN_MS / 1000 : HOUR_S,
        },
      );
      if (dead.length) await prisma.deviceToken.deleteMany({ where: { token: { in: dead } } });
    }
  }

  return {
    order(orderId, event, actorId = null) {
      const job = send(orderId, event, actorId)
        .catch(onError)
        .finally(() => pending.delete(job));
      pending.add(job);
    },
    async idle() {
      while (pending.size) await Promise.all(pending);
    },
  };
}
