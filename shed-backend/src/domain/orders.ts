import type { Order, OrderStatus, PrismaClient, Role } from "../generated/prisma/client.js";
import type { OrderGetPayload, OrderInclude } from "../generated/prisma/models.js";
import type { TransactionClient } from "../generated/prisma/internal/prismaNamespace.js";
import { ApiError } from "../http/errors.js";

export const ACTIVE: OrderStatus[] = ["PENDING", "ACCEPTED", "PREPARING", "READY", "OUT_FOR_DELIVERY"];

export const orderInclude = {
  items: true,
  history: { orderBy: { createdAt: "asc" } },
  vendor: { select: { name: true, contactPhone: true, address: true, lat: true, lng: true } },
  rider: { select: { user: { select: { name: true } } } },
} satisfies OrderInclude;

/** How long a shop has to accept an order before it is cancelled automatically. */
export const ACCEPT_WITHIN_MS = 10 * 60_000;
/** Limits fake Cash on Delivery orders. */
export const MAX_ACTIVE_ORDERS = 3;

export type FullOrder = OrderGetPayload<{ include: typeof orderInclude }>;

/** What each role may see. The delivery OTP goes to the customer only. */
export function orderView(o: FullOrder, role: Role) {
  const seesPhone = role !== "VENDOR" && (role !== "RIDER" || ACTIVE.includes(o.status));
  return {
    id: o.id,
    orderNo: o.orderNo,
    customerId: o.customerId,
    vendorId: o.vendorId,
    vendorName: o.vendor.name,
    riderId: o.riderId,
    riderName: o.rider?.user.name ?? null,
    status: o.status,
    paymentMethod: o.paymentMethod,
    paymentStatus: o.paymentStatus,
    dropLat: o.dropLat,
    dropLng: o.dropLng,
    landmark: o.landmark,
    note: o.note,
    distanceKm: Number(o.distanceKm),
    etaMinMins: o.etaMinMins,
    etaMaxMins: o.etaMaxMins,
    itemTotalPaise: o.itemTotalPaise,
    deliveryFeePaise: o.deliveryFeePaise,
    codFeePaise: o.codFeePaise,
    totalPaise: o.totalPaise,
    cancelReason: o.cancelReason,
    cashCollectedAt: o.cashCollectedAt,
    createdAt: o.createdAt,
    items: o.items.map((i) => ({
      variantId: i.variantId,
      nameSnapshot: i.nameSnapshot,
      variantSnapshot: i.variantSnapshot,
      priceSnapshot: i.priceSnapshot,
      quantity: i.quantity,
    })),
    history: o.history.map((h) => ({ status: h.status, note: h.note, createdAt: h.createdAt })),
    ...(seesPhone && { customerPhone: o.customerPhone }),
    ...(role === "RIDER" &&
      ACTIVE.includes(o.status) && {
        vendorPhone: o.vendor.contactPhone,
        vendorAddress: o.vendor.address,
        vendorLat: o.vendor.lat,
        vendorLng: o.vendor.lng,
      }),
    ...(role === "USER" && { deliveryOtp: o.deliveryOtp, idempotencyKey: o.idempotencyKey }),
    ...((role === "VENDOR" || role === "ADMIN") && { commissionPaise: o.commissionPaise }),
  };
}

/** Loads one order the caller is allowed to see, already shaped for their role. */
export async function loadOrderView(
  prisma: PrismaClient,
  where: { id: string; customerId?: string; vendorId?: string; riderId?: string },
  role: Role,
) {
  const order = await prisma.order.findFirst({ where, include: orderInclude });
  if (!order) throw new ApiError(404, "NOT_FOUND", "Order not found.");
  return orderView(order, role);
}

const label = (s: OrderStatus) => s.toLowerCase().replaceAll("_", " ");

type Move = {
  scope: { id: string; customerId?: string; vendorId?: string; riderId?: string };
  from: OrderStatus[];
  to: OrderStatus;
  actorId: string | null; // null = system
  note: string;
  data?: Partial<Pick<Order, "cancelReason" | "acceptedAt" | "deliveredAt" | "cashCollectedAt" | "paymentStatus">>;
  error?: string;
};

/**
 * Moves an order to a new status. The update only matches while the order is still in an
 * allowed state, so two people acting at the same moment cannot both succeed.
 */
export async function moveOrder(tx: TransactionClient, { scope, from, to, actorId, note, data, error }: Move) {
  const moved = await tx.order.updateMany({
    where: { ...scope, status: { in: from } },
    data: { status: to, ...data },
  });
  if (moved.count === 0) {
    const order = await tx.order.findFirst({ where: scope, select: { status: true } });
    if (!order) throw new ApiError(404, "NOT_FOUND", "Order not found.");
    throw new ApiError(
      409,
      "INVALID_TRANSITION",
      error ?? `Cannot move this order from ${label(order.status)} to ${label(to)}.`,
    );
  }
  if (to === "CANCELLED" || to === "REJECTED") {
    await tx.order.updateMany({
      where: { id: scope.id, paymentStatus: "PAID" },
      data: { paymentStatus: "REFUND_PENDING" },
    });
  }
  await tx.orderStatusHistory.create({ data: { orderId: scope.id, status: to, actorId, note } });
}

/** Cancels orders no shop accepted in time, so a customer is never left waiting. Returns their IDs. */
export async function expirePendingOrders(prisma: PrismaClient, now = new Date()): Promise<string[]> {
  const late = await prisma.order.findMany({
    where: { status: "PENDING", createdAt: { lt: new Date(now.getTime() - ACCEPT_WITHIN_MS) } },
    orderBy: { createdAt: "asc" },
    select: { id: true },
    take: 50,
  });
  const note = "The shop did not accept the order in time";
  const expired: string[] = [];
  for (const { id } of late) {
    try {
      await prisma.$transaction((tx) =>
        moveOrder(tx, {
          scope: { id },
          from: ["PENDING"],
          to: "CANCELLED",
          actorId: null,
          note,
          data: { cancelReason: note },
        }),
      );
      expired.push(id);
    } catch (err) {
      // The shop or customer acted at the same moment; their change stands.
      if (!(err instanceof ApiError)) throw err;
    }
  }
  return expired;
}
