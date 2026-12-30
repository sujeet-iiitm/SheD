import { Redis } from "ioredis";
import { buildApp } from "./app.js";
import { verifyFirebaseToken } from "./auth/firebase.js";
import { sendSms } from "./auth/sms.js";
import { env } from "./config/env.js";
import { prisma } from "./db/prisma.js";
import { assignWaitingOrders } from "./domain/dispatch.js";

const SWEEP_MS = 30_000;

const redis = new Redis(env.REDIS_URL);
const app = await buildApp({ prisma, redis, verifyToken: verifyFirebaseToken, sendSms });

// Orders accepted while every rider was offline get one as soon as possible.
const sweep = setInterval(() => {
  assignWaitingOrders(prisma).catch((err: unknown) => app.log.error(err));
}, SWEEP_MS);

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.once(signal, async () => {
    clearInterval(sweep);
    await app.close();
    await prisma.$disconnect();
    redis.disconnect();
    process.exit(0);
  });
}

await app.listen({ port: env.PORT, host: "0.0.0.0" });
