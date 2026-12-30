import type { FastifyInstance } from "fastify";
import type { Redis } from "ioredis";
import type { PrismaClient } from "./generated/prisma/client.js";
import { assignWaitingOrders } from "./domain/dispatch.js";
import { expirePendingOrders } from "./domain/orders.js";
import type { Notifier } from "./push/notifier.js";

const SWEEP_S = 30;
const MAX_PUSH_WAIT_MS = 5_000;

type Deps = { app: FastifyInstance; prisma: PrismaClient; redis: Redis; notifier: Notifier };

async function sweep({ app, prisma, notifier }: Deps): Promise<void> {
  const logError = (err: unknown) => app.log.error(err);
  await Promise.all([
    // Orders accepted while every rider was offline get one as soon as possible.
    assignWaitingOrders(prisma)
      .then((ids) => ids.forEach((id) => notifier.order(id, "ASSIGNED")))
      .catch(logError),
    expirePendingOrders(prisma)
      .then((ids) => ids.forEach((id) => notifier.order(id, "CANCELLED")))
      .catch(logError),
  ]);
}

/** For a normal server. Returns a function that stops it. */
export function sweepOnTimer(deps: Deps): () => void {
  const timer = setInterval(() => void sweep(deps), SWEEP_S * 1000);
  return () => clearInterval(timer);
}

/**
 * For Vercel, which pauses the process between requests, so timers and unfinished work cannot be relied on.
 * Incoming requests run the sweep, at most once per 30 s across all instances, and pushes finish before
 * the reply. If nobody has the app open, the sweep waits for the next request.
 */
export function sweepOnRequests(deps: Deps): void {
  const { app, redis, notifier } = deps;
  let nextCheck = 0;

  app.addHook("onRequest", async () => {
    if (Date.now() < nextCheck) return;
    nextCheck = Date.now() + SWEEP_S * 1000;
    try {
      if (await redis.set("sweep:lock", 1, "EX", SWEEP_S, "NX")) await sweep(deps);
    } catch (err) {
      app.log.error(err); // the request itself can still succeed
    }
  });

  app.addHook("onSend", async () => {
    let timer: NodeJS.Timeout | undefined;
    const limit = new Promise<void>((done) => (timer = setTimeout(done, MAX_PUSH_WAIT_MS)));
    await Promise.race([notifier.idle(), limit]);
    clearTimeout(timer);
  });
}
