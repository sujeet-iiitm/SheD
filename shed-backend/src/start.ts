import type { FastifyInstance } from "fastify";
import { Redis } from "ioredis";
import { verifyFirebaseToken } from "./auth/firebase.js";
import { sendSms } from "./auth/sms.js";
import { sweepOnRequests, sweepOnTimer } from "./background.js";
import { env } from "./config/env.js";
import { prisma } from "./db/prisma.js";
import { buildApp } from "./http/app.js";
import { makeSendPush } from "./push/fcm.js";
import { makeNotifier } from "./push/notifier.js";

const redis = new Redis(env.REDIS_URL);
const notifier = makeNotifier(prisma, makeSendPush());
const app: FastifyInstance = await buildApp({ prisma, redis, verifyToken: verifyFirebaseToken, sendSms, notifier });
redis.on("error", (err) => app.log.error(err));

const deps = { app, prisma, redis, notifier };
let stopSweep = () => {};
if (process.env.VERCEL) sweepOnRequests(deps);
else stopSweep = sweepOnTimer(deps);

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.once(signal, async () => {
    stopSweep();
    await app.close();
    await notifier.idle();
    await prisma.$disconnect();
    redis.disconnect();
    process.exit(0);
  });
}

await app.ready();
// Not awaited: Vercel takes over listen() and never reports it as done, so awaiting it would hang.
app.listen({ port: env.PORT, host: "0.0.0.0" }).catch((err) => {
  app.log.error(err);
  process.exit(1);
});
