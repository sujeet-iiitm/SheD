// Runs against the separate test database (see test/env.ts).
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { after, before, test } from "node:test";
import { Redis } from "ioredis";
import { buildApp } from "../src/http/app.js";
import { type Identity, verifyFirebaseToken } from "../src/auth/firebase.js";
import { env } from "../src/config/env.js";
import { prisma } from "../src/db/prisma.js";
import { makeNotifier } from "../src/push/notifier.js";

const run = randomUUID();
const mail = (name: string) => `${name}-${run}@auth-test.invalid`;
const redis = new Redis(env.REDIS_URL);

const identities: Record<string, Identity> = {};
const as = (name: string, over: Partial<Identity> = {}) => {
  const token = randomUUID();
  identities[token] = { uid: `${name}-${run}`, email: mail(name), emailVerified: true, name, ...over };
  return token;
};

let app: Awaited<ReturnType<typeof buildApp>>;
const session = (token?: string) =>
  app.inject({
    method: "POST",
    url: "/v1/auth/session",
    headers: token ? { authorization: `Bearer ${token}` } : {},
  });

before(async () => {
  app = await buildApp({
    prisma,
    redis,
    logger: false,
    sendSms: async () => {},
    notifier: makeNotifier(prisma, async () => []),
    verifyToken: async (t) => identities[t]!,
  });
});
after(async () => {
  await prisma.user.deleteMany({ where: { email: { endsWith: `-${run}@auth-test.invalid` } } });
  await app.close();
  await prisma.$disconnect();
  redis.disconnect();
});

test("rejects a request without a token", async () => {
  const res = await session();
  assert.equal(res.statusCode, 401);
  assert.equal(res.json().error.code, "UNAUTHENTICATED");
});

test("first sign-in creates one customer, even when requests race", async () => {
  const token = as("new");
  const all = await Promise.all([session(token), session(token), session(token)]);
  assert.deepEqual(all.map((r) => r.statusCode), [200, 200, 200]);
  assert.equal(new Set(all.map((r) => r.json().data.id)).size, 1);
  assert.equal(all[0]!.json().data.role, "USER");
  assert.equal(all[0]!.json().data.firebaseUid, undefined);
});

test("a pre-registered rider keeps the role on first sign-in", async () => {
  const row = await prisma.user.create({ data: { email: mail("rider"), role: "RIDER" } });
  const { data } = (await session(as("rider"))).json();
  assert.equal(data.id, row.id);
  assert.equal(data.role, "RIDER");
});

test("an unverified email cannot claim a pre-registered admin", async () => {
  const row = await prisma.user.create({ data: { email: mail("boss"), role: "ADMIN" } });
  assert.equal((await session(as("boss", { emailVerified: false }))).statusCode, 403);
  assert.equal((await prisma.user.findUniqueOrThrow({ where: { id: row.id } })).firebaseUid, null);
});

test("a linked email cannot be taken by another uid", async () => {
  assert.equal((await session(as("taken"))).statusCode, 200);
  assert.equal((await session(as("taken", { uid: `other-${run}` }))).statusCode, 409);
});

test("a disabled account is refused", async () => {
  await prisma.user.create({ data: { email: mail("off"), isActive: false } });
  const res = await session(as("off"));
  assert.equal(res.statusCode, 403);
  assert.equal(res.json().error.code, "ACCOUNT_DISABLED");
});

test("the real verifier turns away a forged token", async () => {
  env.FIREBASE_PROJECT_ID ||= "shed-test";
  await assert.rejects(verifyFirebaseToken("not.a.token"), { statusCode: 401 });
});
