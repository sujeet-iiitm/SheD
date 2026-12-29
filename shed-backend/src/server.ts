import Fastify from "fastify";
import { Redis } from "ioredis";
import { env } from "./config/env.js";
import { prisma } from "./db/prisma.js";

const app = Fastify({ logger: true });
const redis = new Redis(env.REDIS_URL);

app.get("/health", async () => {
  await prisma.$queryRaw`SELECT 1`;
  await redis.ping();
  return { success: true, data: { db: "ok", redis: "ok" } };
});

for (const signal of ["SIGINT", "SIGTERM"] as const) {
  process.once(signal, async () => {
    await app.close();
    await prisma.$disconnect();
    redis.disconnect();
    process.exit(0);
  });
}

await app.listen({ port: env.PORT, host: "0.0.0.0" });
