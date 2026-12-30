import { createHash } from "node:crypto";
import cors from "@fastify/cors";
import helmet from "@fastify/helmet";
import rateLimit from "@fastify/rate-limit";
import Fastify, { type FastifyError } from "fastify";
import type { Redis } from "ioredis";
import type { VerifyToken } from "../auth/firebase.js";
import { publicUser, resolveUser } from "../auth/session.js";
import type { SendSms } from "../auth/sms.js";
import { env } from "../config/env.js";
import type { PrismaClient } from "../generated/prisma/client.js";
import { ApiError } from "./errors.js";
import { bearerToken, makeGuard } from "./guard.js";
import type { Notifier } from "../push/notifier.js";
import { accountRoutes } from "../routes/account.js";
import { adminRoutes } from "../routes/admin.js";
import { customerRoutes } from "../routes/customer.js";
import { riderRoutes } from "../routes/rider.js";
import { vendorRoutes } from "../routes/vendor.js";

type Deps = {
  prisma: PrismaClient;
  redis: Redis;
  verifyToken: VerifyToken;
  sendSms: SendSms;
  notifier: Notifier;
  logger?: boolean;
};

const LOCALHOST = /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

export async function buildApp({ prisma, redis, verifyToken, sendSms, notifier, logger = true }: Deps) {
  const app = Fastify({ logger, trustProxy: env.TRUST_PROXY });

  await app.register(helmet);
  await app.register(cors, {
    // Only browsers use CORS; the Android app is unaffected.
    origin: env.NODE_ENV === "production" ? env.CORS_ORIGINS : [LOCALHOST, ...env.CORS_ORIGINS],
    methods: ["GET", "POST", "PATCH", "DELETE"],
  });
  await app.register(rateLimit, {
    max: 300,
    timeWindow: "1 minute",
    // Many phones share one mobile-network IP, so signed-in requests are counted per token.
    keyGenerator: (req) => {
      const auth = req.headers.authorization;
      return auth ? createHash("sha256").update(auth).digest("base64") : req.ip;
    },
  });

  app.setErrorHandler((err: FastifyError | ApiError, req, reply) => {
    const status = err.statusCode ?? 500;
    if (err instanceof ApiError) {
      return reply.code(status).send({ success: false, error: { code: err.code, message: err.message } });
    }
    if (status === 429) {
      return reply.code(429).send({
        success: false,
        error: { code: "RATE_LIMITED", message: "Too many requests. Please wait a moment and try again." },
      });
    }
    if (status >= 400 && status < 500) {
      return reply.code(status).send({ success: false, error: { code: "BAD_REQUEST", message: "Invalid request." } });
    }
    req.log.error(err);
    return reply.code(500).send({
      success: false,
      error: { code: "INTERNAL", message: "Something went wrong. Please try again." },
    });
  });

  app.setNotFoundHandler((_req, reply) =>
    reply.code(404).send({ success: false, error: { code: "NOT_FOUND", message: "Not found." } }),
  );

  app.get("/health", async (req, reply) => {
    const check = (name: string, work: Promise<unknown>) =>
      work.then(
        () => "ok",
        (err) => {
          req.log.error({ err }, `${name} is not reachable`);
          return "down";
        },
      );
    const [db, cache] = await Promise.all([
      // Reads a real table, so missing migrations show up too.
      check("db", prisma.platformSetting.count()),
      check("redis", redis.ping()),
    ]);
    const success = db === "ok" && cache === "ok";
    return reply.code(success ? 200 : 503).send({ success, data: { db, redis: cache } });
  });

  // Called after Google sign-in and on app start. The role always comes from our database.
  app.post(
    "/v1/auth/session",
    { config: { rateLimit: { max: 30, timeWindow: "1 minute", keyGenerator: (req) => req.ip } } },
    async (req) => {
      const identity = await verifyToken(bearerToken(req));
      return { success: true, data: publicUser(await resolveUser(prisma, identity)) };
    },
  );

  const deps = { app, prisma, redis, sendSms, notifier, guard: makeGuard(prisma, verifyToken) };
  accountRoutes(deps);
  customerRoutes(deps);
  vendorRoutes(deps);
  riderRoutes(deps);
  adminRoutes(deps);

  return app;
}
