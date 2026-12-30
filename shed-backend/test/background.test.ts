// Vercel mode: the sweep and pushes must happen inside requests.
import assert from "node:assert/strict";
import { after, test } from "node:test";
import Fastify from "fastify";
import { Redis } from "ioredis";
import { sweepOnRequests } from "../src/background.js";
import { env } from "../src/config/env.js";
import type { PrismaClient } from "../src/generated/prisma/client.js";

const url = new URL(env.REDIS_URL);
url.pathname = "/2"; // api.test.ts empties DB 1 while this runs
const redis = new Redis(url.toString());
after(() => redis.disconnect());

test("requests run the sweep once per 30 s, wait for pushes, and survive a failed sweep", async () => {
  await redis.del("sweep:lock");
  let sweeps = 0;
  let pushed = false;
  // Any database use counts as a sweep, and fails.
  const prisma = new Proxy({}, { get: () => { sweeps++; throw new Error("database down"); } }) as PrismaClient;
  const instance = () => {
    const app = Fastify();
    app.get("/", async () => "ok");
    const idle = async () => { await new Promise((r) => setTimeout(r, 50)); pushed = true; };
    sweepOnRequests({ app, prisma, redis, notifier: { order() {}, idle } });
    return app;
  };
  const first = instance();
  assert.equal((await first.inject("/")).statusCode, 200);
  assert.equal(pushed, true);
  assert.ok(sweeps > 0);
  const before = sweeps;
  await first.inject("/");
  await instance().inject("/"); // a second instance respects the shared lock
  assert.equal(sweeps, before);
  await redis.del("sweep:lock");
});
