// End-to-end over HTTP routes, with a real Postgres and Redis. Only Google and the SMS are faked.
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { after, before, beforeEach, test } from "node:test";
import { Redis } from "ioredis";
import { buildApp } from "../src/http/app.js";
import { env } from "../src/config/env.js";
import { prisma } from "../src/db/prisma.js";
import { assignWaitingOrders } from "../src/domain/dispatch.js";
import { expirePendingOrders } from "../src/domain/orders.js";
import type { PushMessage } from "../src/push/fcm.js";
import { makeNotifier } from "../src/push/notifier.js";

assert.match(env.DATABASE_URL, /_test(\?|$)/, "refusing to wipe a database that is not a test database");

const redis = new Redis(env.REDIS_URL);
const sms: string[] = [];
let smsWorks = true;
const pushes: (PushMessage & { tokens: string[] })[] = [];
let deadTokens: string[] = [];
const notifier = makeNotifier(prisma, async (tokens, message) => {
  pushes.push({ ...message, tokens });
  return tokens.filter((t) => deadTokens.includes(t));
});
let app: Awaited<ReturnType<typeof buildApp>>;

const CENTER = { lat: 24.56167, lng: 84.79528 };
const NEAR = { dropLat: 24.5642, dropLng: 84.7985 };
let nextPhone = 9_800_000_000;
const newPhone = () => String(nextPhone++);

type Method = "GET" | "POST" | "PATCH" | "DELETE";
/** The bearer token is simply the email address of the signed-in user. */
async function call(who: string, method: Method, url: string, body?: object, headers: Record<string, string> = {}) {
  const res = await app.inject({
    method,
    url,
    headers: { authorization: `Bearer ${who}`, ...headers },
    ...(body && { payload: body }),
  });
  const json = res.json();
  return { status: res.statusCode, data: json.data, code: json.error?.code, message: json.error?.message };
}
async function good(...args: Parameters<typeof call>) {
  const res = await call(...args);
  assert.equal(res.status, 200, `${args[1]} ${args[2]}: ${res.code} ${res.message}`);
  return res.data;
}
const lastCode = () => /\d{6}/.exec(sms.at(-1)!)![0];

async function customer() {
  const mail = `c-${randomUUID()}@test.invalid`;
  const phone = newPhone();
  await good(mail, "POST", "/v1/auth/otp/send", { phone });
  await good(mail, "POST", "/v1/auth/otp/verify", { phone, code: lastCode() });
  return mail;
}
async function shop(over: object = {}) {
  const owner = `v-${randomUUID()}@test.invalid`;
  const v = await good("admin@test.invalid", "POST", "/v1/admin/vendors", {
    type: "FOOD", name: "Dhaba", ownerEmail: owner, contactPhone: newPhone(), address: "GT Road",
    ...CENTER, prepTimeMins: 20, commissionBps: 1250, tagline: "Thalis", ...over,
  });
  const cat = await good(owner, "POST", "/v1/vendor/categories", { name: "Mains" });
  const item = await good(owner, "POST", "/v1/vendor/items", { categoryId: cat.id, name: "Paneer", isVeg: true });
  const full = await good(owner, "POST", `/v1/vendor/items/${item.id}/variants`, { label: "Full", pricePaise: 16000 });
  await good(owner, "PATCH", "/v1/vendor/me/status", { isOpen: true });
  return { id: v.id as string, owner, itemId: item.id as string, variantId: full.variants[0].id as string };
}
async function rider(online = true) {
  const mail = `r-${randomUUID()}@test.invalid`;
  const r = await good("admin@test.invalid", "POST", "/v1/admin/riders", {
    name: "Ravi", email: mail, contactPhone: newPhone(), vehicleNumber: "br02ab1", dlNumber: "dl1", aadhaarLast4: "4321",
  });
  if (online) {
    await good("admin@test.invalid", "POST", `/v1/admin/riders/${r.id}/verify`);
    await good(mail, "PATCH", "/v1/rider/me/availability", { isAvailable: true });
  }
  return { id: r.id as string, mail };
}
type Shop = Awaited<ReturnType<typeof shop>>;
const cartOf = (s: Shop, over: object = {}) => ({
  vendorId: s.id, items: [{ variantId: s.variantId, quantity: 2 }], paymentMethod: "COD", ...NEAR,
  landmark: "Near Hospital", ...over,
});
const place = (who: string, s: Shop, over: object = {}, key: string = randomUUID()) =>
  call(who, "POST", "/v1/orders", cartOf(s, over), { "idempotency-key": key });
async function accepted(who: string, s: Shop) {
  const order = (await place(who, s)).data;
  return good(s.owner, "POST", `/v1/vendor/orders/${order.id}/status`, { status: "ACCEPTED" });
}
const setStatus = (s: Shop, id: string, status: string) =>
  call(s.owner, "POST", `/v1/vendor/orders/${id}/status`, { status });

before(async () => {
  app = await buildApp({
    prisma,
    redis,
    notifier,
    logger: false,
    verifyToken: async (t) => ({ uid: t, email: t, emailVerified: true, name: "Test" }),
    sendSms: async (_phone, message) => {
      if (!smsWorks) throw new Error("down");
      sms.push(message);
    },
  });
});
beforeEach(async () => {
  smsWorks = true;
  await notifier.idle();
  pushes.length = 0;
  deadTokens = [];
  await redis.flushdb();
  await prisma.$executeRaw`TRUNCATE "OrderStatusHistory","OrderItem","Order","VendorPayout","RiderCashDeposit","Rider",
    "ItemVariant","MenuItem","Category","Vendor","Address","AuditLog","PlatformSetting" CASCADE`;
  await prisma.user.deleteMany({ where: { email: { endsWith: "@test.invalid" } } });
  await prisma.user.create({ data: { email: "admin@test.invalid", role: "ADMIN" } });
  await prisma.platformSetting.create({
    data: {
      id: 1, centerLat: CENTER.lat, centerLng: CENTER.lng, radiusKm: 6, roadFactor: 1.3, codMaxPaise: 200000,
      feeTiers: [{ upToKm: 2, feePaise: 1500 }, { upToKm: 4, feePaise: 2500 }, { upToKm: 6, feePaise: 3500 }],
    },
  });
});
after(async () => {
  await app.close();
  await notifier.idle();
  await prisma.$disconnect();
  redis.disconnect();
});

// ---- Phone OTP ----

test("OTP: verifies once, is stored hashed, and saves the phone", async () => {
  const who = "otp@test.invalid";
  const phone = newPhone();
  assert.deepEqual(await good(who, "POST", "/v1/auth/otp/send", { phone: `+91 ${phone}` }), {
    resendAfterSeconds: 60, expiresInSeconds: 300, attemptsRemaining: 5,
  });
  const code = lastCode();
  const [key] = await redis.keys("otp:code:*");
  assert.ok(!JSON.stringify(await redis.hgetall(key!)).includes(code));
  assert.ok((await redis.ttl(key!)) <= 300);

  assert.equal((await call(who, "POST", "/v1/auth/otp/send", { phone })).code, "RATE_LIMIT");
  assert.equal((await call("other@test.invalid", "POST", "/v1/auth/otp/verify", { phone, code })).code, "OTP_EXPIRED");
  assert.equal((await good(who, "POST", "/v1/auth/otp/verify", { phone, code })).phone, phone);
  assert.equal((await good(who, "GET", "/v1/me")).phone, phone);
  assert.equal((await call(who, "POST", "/v1/auth/otp/verify", { phone, code })).code, "OTP_EXPIRED");
});

test("OTP: five wrong guesses lock the code, even when sent in parallel", async () => {
  const who = "guess@test.invalid";
  const phone = newPhone();
  await good(who, "POST", "/v1/auth/otp/send", { phone });
  const right = lastCode();
  const wrong = right === "111111" ? "222222" : "111111";
  const guess = (code: string) => call(who, "POST", "/v1/auth/otp/verify", { phone, code });
  const codes = (await Promise.all(Array.from({ length: 8 }, () => guess(wrong)))).map((r) => r.code);
  assert.equal(codes.filter((c) => c === "OTP_MISMATCH").length, 4);
  assert.equal(codes.filter((c) => c === "OTP_LOCKED").length, 4);
  assert.equal((await guess(right)).code, "OTP_LOCKED");
});

test("OTP: a number has an hourly limit and cannot belong to two accounts", async () => {
  const phone = newPhone();
  for (let i = 0; i < 5; i++) {
    await good(`u${i}@test.invalid`, "POST", "/v1/auth/otp/send", { phone });
    await redis.del(`otp:cooldown:${phone}`);
  }
  await good("u4@test.invalid", "POST", "/v1/auth/otp/verify", { phone, code: lastCode() });
  assert.equal((await call("u5@test.invalid", "POST", "/v1/auth/otp/send", { phone })).code, "RATE_LIMIT");
  await redis.flushdb();
  await good("u6@test.invalid", "POST", "/v1/auth/otp/send", { phone });
  const taken = await call("u6@test.invalid", "POST", "/v1/auth/otp/verify", { phone, code: lastCode() });
  assert.equal(taken.code, "PHONE_IN_USE");
});

test("OTP: a failed SMS can be retried at once", async () => {
  smsWorks = false;
  const phone = newPhone();
  assert.equal((await call("sms@test.invalid", "POST", "/v1/auth/otp/send", { phone })).code, "SMS_FAILED");
  smsWorks = true;
  await good("sms@test.invalid", "POST", "/v1/auth/otp/send", { phone });
});

// ---- Ordering ----

test("full COD journey, with money and privacy checked at each step", async () => {
  const s = await shop();
  const r = await rider();
  const who = await customer();

  const quote = await good(who, "POST", "/v1/orders/quote", cartOf(s));
  const placed = (await place(who, s)).data;
  assert.equal(placed.itemTotalPaise, 32000);
  assert.equal(placed.totalPaise, 32000 + 1500 + 500);
  assert.equal(quote.itemTotalPaise + quote.deliveryFeePaise + quote.codFeePaise, placed.totalPaise);
  assert.match(placed.deliveryOtp, /^\d{4}$/);

  const ready = await good(s.owner, "POST", `/v1/vendor/orders/${placed.id}/status`, { status: "ACCEPTED" });
  assert.equal(ready.riderId, r.id);
  assert.equal(ready.riderName, "Ravi");
  assert.equal(ready.commissionPaise, 4000);
  assert.equal(ready.deliveryOtp, undefined);
  assert.equal(ready.customerPhone, undefined);

  assert.equal((await call(r.mail, "POST", `/v1/rider/orders/${placed.id}/pickup`)).code, "INVALID_TRANSITION");
  assert.equal((await setStatus(s, placed.id, "READY")).code, "INVALID_TRANSITION");
  assert.equal((await setStatus(s, placed.id, "PREPARING")).status, 200);
  assert.equal((await call(who, "POST", `/v1/orders/${placed.id}/cancel`, { reason: "" })).code, "INVALID_TRANSITION");
  assert.equal((await setStatus(s, placed.id, "READY")).status, 200);

  const picked = await good(r.mail, "POST", `/v1/rider/orders/${placed.id}/pickup`);
  assert.equal(picked.deliveryOtp, undefined);
  assert.ok(picked.customerPhone);
  const wrong = placed.deliveryOtp === "1111" ? "2222" : "1111";
  const deliver = (otp: string) => call(r.mail, "POST", `/v1/rider/orders/${placed.id}/deliver`, { otp });
  assert.equal((await deliver(wrong)).code, "OTP_MISMATCH");
  const done = await deliver(placed.deliveryOtp);
  assert.equal(done.data.status, "DELIVERED");
  assert.equal(done.data.paymentStatus, "PAID");

  assert.equal((await good(r.mail, "GET", "/v1/rider/cash")).collectedCodPaise, 34000);
  const admin = "admin@test.invalid";
  const o = await good(admin, "GET", "/v1/admin/overview?range=today");
  assert.equal(o.commissionProfitPaise, 4000);
  assert.equal(o.pendingVendorPayoutsPaise, 28000);
  assert.equal(o.totalRiderCashInHandPaise, 34000);
  assert.equal(o.vendorBreakdown[0].netPayablePaise, 28000);

  const deposit = (amountPaise: number) => call(admin, "POST", `/v1/admin/riders/${r.id}/deposits`, { amountPaise });
  assert.equal((await deposit(34001)).code, "AMOUNT_TOO_HIGH");
  assert.deepEqual((await Promise.all([deposit(34000), deposit(34000)])).map((x) => x.status).sort(), [200, 409]);
  const payout = (amountPaise: number) =>
    call(admin, "POST", "/v1/admin/payouts", {
      vendorId: s.id, amountPaise, reference: "UTR1",
      periodFrom: "2026-12-01T00:00:00.000Z", periodTo: "2026-12-29T00:00:00.000Z",
    });
  assert.equal((await payout(28001)).code, "AMOUNT_TOO_HIGH");
  assert.equal((await payout(28000)).data.vendorName, "Dhaba");
  const riders = await good(admin, "GET", "/v1/admin/riders");
  assert.equal(riders[0].deliveredOrdersCount, 1);
  assert.equal(riders[0].cashSummary.depositedPaise, 34000);
  assert.equal((await good(admin, "GET", "/v1/admin/audit-logs"))[0].action, "RECORD_PAYOUT");
});

test("the same checkout sent several times makes one order", async () => {
  const s = await shop();
  const who = await customer();
  const key = randomUUID();
  const all = await Promise.all([1, 2, 3, 4].map(() => place(who, s, {}, key)));
  assert.deepEqual(all.map((r) => r.status), [200, 200, 200, 200]);
  assert.equal(new Set(all.map((r) => r.data.id)).size, 1);
  assert.equal((await good(who, "GET", "/v1/orders")).length, 1);
});

test("orders are refused when the rules say so", async () => {
  const s = await shop();
  const who = await customer();
  const code = async (over: object) => (await place(who, s, over)).code;
  assert.equal((await place("nophone@test.invalid", s)).code, "PHONE_REQUIRED");
  assert.equal(await code({ paymentMethod: "UPI" }), "UPI_UNAVAILABLE");
  assert.equal(await code({ dropLat: 24.8 }), "OUT_OF_ZONE");
  assert.equal(await code({ items: [{ variantId: s.variantId, quantity: 13 }] }), "COD_LIMIT");
  assert.equal(await code({ items: [{ variantId: "nope", quantity: 1 }] }), "INVALID_ITEM");
  assert.equal(await code({ items: [] }), "INVALID_INPUT");
  assert.equal(await code({ items: [{ variantId: s.variantId, quantity: -1 }] }), "INVALID_INPUT");
  await good(s.owner, "PATCH", `/v1/vendor/items/${s.itemId}`, { inStock: false });
  assert.equal(await code({}), "OUT_OF_STOCK");
  const item = (await good(who, "GET", `/v1/vendors/${s.id}/menu`))[0];
  assert.equal(item.name, "Paneer"); // a stock change must not touch other fields
  assert.equal(item.isVeg, true);
  await good(s.owner, "PATCH", "/v1/vendor/me/status", { isOpen: false });
  assert.equal(await code({}), "SHOP_CLOSED");
});

test("nobody can reach another person's data", async () => {
  const [s, other] = [await shop(), await shop()];
  const who = await customer();
  const id = (await place(who, s)).data.id;
  assert.equal((await call("stranger@test.invalid", "GET", `/v1/orders/${id}`)).status, 404);
  assert.equal((await setStatus(other, id, "ACCEPTED")).status, 404);
  assert.equal((await call(other.owner, "PATCH", `/v1/vendor/items/${s.itemId}`, { name: "x" })).status, 404);
  for (const path of ["overview", "orders", "vendors", "riders", "payouts", "audit-logs"]) {
    assert.equal((await call(who, "GET", `/v1/admin/${path}`)).status, 403, path);
  }
  assert.equal((await call(who, "GET", "/v1/vendor/orders")).status, 403);
  const listed = (await good(who, "GET", "/v1/vendors?type=FOOD&q=paneer"))[0];
  assert.equal(listed.commissionBps, undefined);
  assert.equal((await app.inject({ method: "GET", url: "/v1/orders" })).statusCode, 401);
});

test("addresses belong to one user and must be in the zone", async () => {
  const a = "home@test.invalid";
  const saved = await good(a, "POST", "/v1/addresses", { label: "Home", ...CENTER, landmark: "Near SBI" });
  const far = await call(a, "POST", "/v1/addresses", { label: "Far", lat: 25, lng: 85, landmark: "Far away" });
  assert.equal(far.code, "OUT_OF_ZONE");
  await good("b@test.invalid", "DELETE", `/v1/addresses/${saved.id}`);
  assert.equal((await good(a, "GET", "/v1/addresses")).length, 1);
  await good(a, "DELETE", `/v1/addresses/${saved.id}`);
  assert.equal((await good(a, "GET", "/v1/addresses")).length, 0);
});

test("an item can be added with its price, and customers never see one without", async () => {
  const s = await shop();
  const who = await customer();
  const cat = (await good(s.owner, "GET", "/v1/vendor/categories"))[0].id;
  const add = (body: object) => call(s.owner, "POST", "/v1/vendor/items", { categoryId: cat, isVeg: true, ...body });
  const priced = (await add({ name: "Samosa", variant: { label: "Regular", pricePaise: 1000 } })).data;
  assert.equal(priced.variants[0].pricePaise, 1000);
  assert.equal((await add({ name: "Free", variant: { label: "Regular", pricePaise: 0 } })).code, "INVALID_INPUT");
  await add({ name: "No price yet" });
  const names = async (by: string) =>
    (await good(by, "GET", `/v1/vendors/${s.id}/menu`)).map((i: { name: string }) => i.name);
  assert.deepEqual(await names(who), ["Paneer", "Samosa"]);
  assert.deepEqual(await names(s.owner), ["Paneer", "Samosa", "No price yet"]);
});

// ---- Dispatch ----

test("orders accepted together are shared out, then go to the least recently assigned rider", async () => {
  const s = await shop();
  const riders = [await rider(), await rider(), await rider()];
  await rider(false); // unverified, so never chosen
  const who = await customer();
  const first = await Promise.all([accepted(who, s), accepted(who, s), accepted(who, s)]);
  assert.deepEqual(first.map((o) => o.riderId).sort(), riders.map((r) => r.id).sort());

  const oldest = await prisma.rider.findFirstOrThrow({
    where: { lastAssignedAt: { not: null } },
    orderBy: { lastAssignedAt: "asc" },
  });
  assert.equal((await accepted(await customer(), s)).riderId, oldest.id);
});

test("an order waits when nobody is online and is assigned when a rider arrives", async () => {
  const s = await shop();
  const who = await customer();
  const order = await accepted(who, s);
  assert.equal(order.riderId, null);
  assert.equal((await good("admin@test.invalid", "GET", "/v1/admin/overview")).unassignedOrders, 1);
  const r = await rider();
  assert.equal((await good(who, "GET", `/v1/orders/${order.id}`)).riderId, r.id);
});

test("the background sweep picks up orders that were missed, but not cancelled ones", async () => {
  const s = await shop();
  const who = await customer();
  const [a, b] = [await accepted(who, s), await accepted(who, s)];
  await good(who, "POST", `/v1/orders/${b.id}/cancel`, { reason: "changed my mind" });
  const r = await rider(false);
  await prisma.rider.update({ where: { id: r.id }, data: { isVerified: true, isAvailable: true } });
  await assignWaitingOrders(prisma);
  assert.equal((await prisma.order.findUniqueOrThrow({ where: { id: a.id } })).riderId, r.id);
  assert.equal((await prisma.order.findUniqueOrThrow({ where: { id: b.id } })).riderId, null);
});

test("admin can reassign, but not to an unverified rider", async () => {
  const s = await shop();
  await rider();
  const who = await customer();
  const order = await accepted(who, s);
  const second = await rider(false);
  const assign = () => call("admin@test.invalid", "POST", `/v1/admin/orders/${order.id}/assign`, { riderId: second.id });
  assert.equal((await assign()).code, "UNVERIFIED_RIDER");
  await good("admin@test.invalid", "POST", `/v1/admin/riders/${second.id}/verify`);
  assert.equal((await assign()).data.riderId, second.id);
});

test("a paid order that is cancelled goes through a refund", async () => {
  const s = await shop();
  const who = await customer();
  const { id } = (await place(who, s)).data;
  await prisma.order.update({ where: { id }, data: { paymentMethod: "UPI", paymentStatus: "PAID" } });
  assert.equal((await setStatus(s, id, "REJECTED")).data.paymentStatus, "REFUND_PENDING");
  const refund = () => call("admin@test.invalid", "POST", `/v1/admin/orders/${id}/refund-processed`);
  assert.equal((await refund()).data.paymentStatus, "REFUNDED");
  assert.equal((await refund()).code, "INVALID_PAYMENT_STATUS");
});

test("the rider is locked out after five wrong delivery codes", async () => {
  const s = await shop();
  const r = await rider();
  const who = await customer();
  const { id } = await accepted(who, s);
  await setStatus(s, id, "PREPARING");
  await setStatus(s, id, "READY");
  await good(r.mail, "POST", `/v1/rider/orders/${id}/pickup`);
  const { deliveryOtp } = await good(who, "GET", `/v1/orders/${id}`);
  const wrong = deliveryOtp === "1111" ? "2222" : "1111";
  const deliver = (otp: string) => call(r.mail, "POST", `/v1/rider/orders/${id}/deliver`, { otp });
  for (let i = 0; i < 5; i++) assert.equal((await deliver(wrong)).code, "OTP_MISMATCH");
  assert.equal((await deliver(deliveryOtp)).code, "OTP_LOCKED");
});

// ---- Order safety ----

const ADMIN = "admin@test.invalid";
async function pickedUp(who: string, s: Shop, r: { mail: string }) {
  const { id } = await accepted(who, s);
  await setStatus(s, id, "PREPARING");
  await setStatus(s, id, "READY");
  return good(r.mail, "POST", `/v1/rider/orders/${id}/pickup`);
}

test("an order the shop ignores is cancelled after 10 minutes, but an accepted one is not", async () => {
  const s = await shop();
  const who = await customer();
  const ignored = (await place(who, s)).data.id;
  const taken = (await accepted(who, s)).id;
  const status = async (id: string) => (await good(who, "GET", `/v1/orders/${id}`)).status;

  await expirePendingOrders(prisma, new Date(Date.now() + 9 * 60_000));
  assert.equal(await status(ignored), "PENDING");
  await expirePendingOrders(prisma, new Date(Date.now() + 11 * 60_000));
  assert.equal(await status(ignored), "CANCELLED");
  assert.equal(await status(taken), "ACCEPTED");
  assert.equal((await setStatus(s, ignored, "ACCEPTED")).code, "INVALID_TRANSITION");
});

test("a customer can have three active orders, even when sent in parallel", async () => {
  const s = await shop();
  const who = await customer();
  const all = await Promise.all([1, 2, 3, 4, 5].map(() => place(who, s)));
  assert.equal(all.filter((r) => r.status === 200).length, 3);
  assert.equal(all.filter((r) => r.code === "TOO_MANY_ACTIVE_ORDERS").length, 2);
  const placed = all.find((r) => r.status === 200)!.data;
  assert.equal((await place(who, s, {}, placed.idempotencyKey)).data.id, placed.id); // a retry still works
  await good(who, "POST", `/v1/orders/${placed.id}/cancel`, { reason: "" });
  assert.equal((await place(who, s)).status, 200);
});

test("placing orders is rate limited per customer", async () => {
  const s = await shop();
  const [who, other] = [await customer(), await customer()];
  const codes = [];
  for (let i = 0; i < 11; i++) codes.push((await place(who, s, { items: [] })).code);
  assert.equal(codes[9], "INVALID_INPUT");
  assert.equal(codes[10], "RATE_LIMITED");
  assert.equal((await place(other, s)).status, 200);
});

test("a shop can cancel with a reason until the rider picks up", async () => {
  const s = await shop();
  const r = await rider();
  const who = await customer();
  const cancel = (id: string, reason: string) =>
    call(s.owner, "POST", `/v1/vendor/orders/${id}/status`, { status: "CANCELLED", reason });
  const { id } = await accepted(who, s);
  assert.equal((await cancel(id, "")).code, "INVALID_INPUT");
  assert.equal((await cancel(id, "Paneer ran out")).data.status, "CANCELLED");
  assert.equal((await good(who, "GET", `/v1/orders/${id}`)).cancelReason, "Paneer ran out");
  assert.equal((await cancel((await pickedUp(who, s, r)).id, "Too late")).code, "INVALID_TRANSITION");
  assert.equal((await cancel((await place(who, s)).data.id, "Not accepted yet")).code, "INVALID_TRANSITION");
});

test("the rider sees the shop only while delivering, and can report a failed delivery", async () => {
  const s = await shop();
  const [r, stranger] = [await rider(), await rider(false)];
  const who = await customer();
  const waiting = await accepted(who, s);
  const fail = (id: string, reason: string, by = r.mail) =>
    call(by, "POST", `/v1/rider/orders/${id}/fail`, { reason });
  assert.equal((await fail(waiting.id, "WRONG_ADDRESS")).code, "INVALID_TRANSITION");

  const order = await pickedUp(who, s, r);
  assert.equal(order.vendorAddress, "GT Road");
  assert.match(order.vendorPhone, /^\d{10}$/);
  assert.equal((await good(who, "GET", `/v1/orders/${order.id}`)).vendorPhone, undefined);
  assert.equal((await fail(order.id, "BORED")).code, "INVALID_INPUT");
  assert.equal((await fail(order.id, "CUSTOMER_REFUSED", stranger.mail)).status, 404);
  const failed = (await fail(order.id, "CUSTOMER_UNREACHABLE")).data;
  assert.equal(failed.status, "CANCELLED");
  assert.match(failed.cancelReason, /could not be reached/);
  assert.equal(failed.vendorPhone, undefined);
  assert.equal(failed.customerPhone, undefined);
  assert.equal((await good(r.mail, "GET", "/v1/rider/cash")).collectedCodPaise, 0);
});

test("admin can find customers, block COD and block accounts", async () => {
  const s = await shop();
  const who = await customer();
  await place(who, s);
  const found = await good(ADMIN, "GET", `/v1/admin/customers?q=${who}`);
  assert.equal(found.length, 1);
  assert.equal(found[0].totalOrders, 1);
  assert.equal(found[0].firebaseUid, undefined);
  const patch = (by: string, id: string, body: object) => call(by, "PATCH", `/v1/admin/users/${id}`, body);

  assert.equal((await patch(who, found[0].id, { codBlocked: false })).status, 403);
  assert.equal((await patch(ADMIN, found[0].id, {})).code, "INVALID_INPUT");
  assert.equal((await patch(ADMIN, found[0].id, { codBlocked: true })).data.codBlocked, true);
  assert.equal((await place(who, s)).code, "COD_BLOCKED");
  await patch(ADMIN, found[0].id, { isActive: false });
  assert.equal((await call(who, "GET", "/v1/orders")).code, "ACCOUNT_DISABLED");
  assert.equal((await patch(ADMIN, found[0].id, { isActive: true })).data.codBlocked, true);
  assert.equal((await call(who, "GET", "/v1/orders")).status, 200);

  const id = async (email: string) => (await prisma.user.findUniqueOrThrow({ where: { email } })).id;
  assert.equal((await patch(ADMIN, await id(ADMIN), { isActive: false })).code, "FORBIDDEN");
  assert.equal((await patch(ADMIN, await id(s.owner), { isActive: false })).code, "USE_SHOP_SWITCH");
});

test("blocking a rider returns their waiting orders to the queue", async () => {
  const s = await shop();
  const r = await rider();
  const who = await customer();
  const onTheWay = await pickedUp(who, s, r);
  const waiting = await accepted(who, s);
  assert.equal(waiting.riderId, r.id);
  const { userId } = (await good(ADMIN, "GET", "/v1/admin/riders"))[0].rider;
  await good(ADMIN, "PATCH", `/v1/admin/users/${userId}`, { isActive: false });
  assert.equal((await good(ADMIN, "GET", "/v1/admin/riders"))[0].rider.isActive, false);
  assert.equal((await good(who, "GET", `/v1/orders/${waiting.id}`)).riderId, null);
  assert.equal((await good(who, "GET", `/v1/orders/${onTheWay.id}`)).riderId, r.id);
  const assign = await call(ADMIN, "POST", `/v1/admin/orders/${waiting.id}/assign`, { riderId: r.id });
  assert.equal(assign.code, "RIDER_BLOCKED");
  const next = await rider();
  assert.equal((await good(who, "GET", `/v1/orders/${waiting.id}`)).riderId, next.id);
});

// ---- Push notifications ----

const deviceOf = (who: string) => `device-of-${who}`;
const register = (who: string, token = deviceOf(who)) =>
  good(who, "POST", "/v1/devices", { token, platform: "ANDROID" });
/** Who was notified since the last call, as "event>email". */
async function notified() {
  await notifier.idle();
  const seen = pushes.flatMap((p) => p.tokens.map((t) => `${p.data.event}>${t.replace("device-of-", "")}`));
  pushes.length = 0;
  return seen.sort();
}

test("each step notifies the right people, without private details", async () => {
  const s = await shop();
  const r = await rider();
  const who = await customer();
  for (const x of [s.owner, r.mail, who]) await register(x);

  const key = randomUUID();
  const placed = (await place(who, s, {}, key)).data;
  await place(who, s, {}, key); // a retry must not alert the shop twice
  await notifier.idle();
  const sent = JSON.stringify(pushes);
  assert.ok(!sent.includes(placed.deliveryOtp) || String(placed.orderNo).includes(placed.deliveryOtp));
  assert.ok(!sent.includes("Hospital"));
  assert.equal(pushes[0]!.ttlSeconds, 600);
  assert.deepEqual(await notified(), [`PLACED>${s.owner}`]);

  await setStatus(s, placed.id, "ACCEPTED");
  assert.deepEqual(await notified(), [`ACCEPTED>${who}`, `ASSIGNED>${r.mail}`].sort());
  await setStatus(s, placed.id, "PREPARING");
  assert.deepEqual(await notified(), []);
  await setStatus(s, placed.id, "READY");
  assert.deepEqual(await notified(), [`READY>${r.mail}`]);
  await good(r.mail, "POST", `/v1/rider/orders/${placed.id}/pickup`);
  assert.deepEqual(await notified(), [`OUT_FOR_DELIVERY>${who}`]);
  await good(r.mail, "POST", `/v1/rider/orders/${placed.id}/deliver`, { otp: placed.deliveryOtp });
  assert.deepEqual(await notified(), [`DELIVERED>${who}`]);

  const second = await accepted(who, s);
  await notified();
  await good(who, "POST", `/v1/orders/${second.id}/cancel`, { reason: "" });
  assert.deepEqual(await notified(), [`CANCELLED>${r.mail}`, `CANCELLED>${s.owner}`].sort());
});

test("a device follows the last sign-in, and dead or removed devices are forgotten", async () => {
  const s = await shop();
  const [first, who] = [await customer(), await customer()];
  const shared = deviceOf("shared-phone-in-the-family");
  await register(first, shared);
  await register(who, shared);
  await register(who);
  await good(first, "POST", "/v1/devices/remove", { token: shared }); // no longer theirs to remove
  deadTokens = [shared];
  await accepted(who, s);
  await notifier.idle();
  assert.deepEqual(pushes.find((p) => p.data.event === "ACCEPTED")!.tokens.sort(), [deviceOf(who), shared].sort());
  assert.deepEqual((await prisma.deviceToken.findMany({ where: { user: { email: who } } })).map((d) => d.token), [
    deviceOf(who),
  ]);
  await good(who, "POST", "/v1/devices/remove", { token: deviceOf(who) });
  await notified();
  await accepted(who, s);
  assert.deepEqual(await notified(), []);
  assert.equal((await call(who, "POST", "/v1/devices", { token: "x", platform: "ANDROID" })).code, "INVALID_INPUT");
});

test("a push failure never breaks an order", async () => {
  const errors: unknown[] = [];
  const broken = makeNotifier(prisma, async () => { throw new Error("FCM down"); }, (e) => errors.push(e));
  const s = await shop();
  await register(s.owner);
  const who = await customer();
  broken.order((await place(who, s)).data.id, "PLACED", null);
  await broken.idle();
  assert.equal(errors.length, 1);
});

// ---- Admin ----

test("staff emails keep one role, and settings are validated", async () => {
  const s = await shop();
  const admin = "admin@test.invalid";
  const riderWith = (email: string) =>
    call(admin, "POST", "/v1/admin/riders", {
      name: "R", email, contactPhone: newPhone(), vehicleNumber: "x", dlNumber: "y", aadhaarLast4: "1234",
    });
  assert.equal((await riderWith(s.owner)).code, "EMAIL_IN_USE");
  assert.equal((await riderWith(admin)).code, "EMAIL_IN_USE");

  const { upiEnabled, ...current } = await good(admin, "GET", "/v1/settings");
  assert.equal(upiEnabled, false);
  assert.equal((await call(admin, "PATCH", "/v1/admin/settings", { ...current, radiusKm: 99 })).code, "INVALID_INPUT");
  assert.equal((await good(admin, "PATCH", "/v1/admin/settings", { ...current, radiusKm: 7 })).radiusKm, 7);

  await good(admin, "PATCH", `/v1/admin/vendors/${s.id}`, { isActive: false });
  assert.equal((await call(s.owner, "PATCH", "/v1/vendor/me/status", { isOpen: true })).code, "SHOP_DISABLED");
});
