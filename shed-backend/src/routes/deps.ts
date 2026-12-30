import type { FastifyInstance } from "fastify";
import type { Redis } from "ioredis";
import type { SendSms } from "../auth/sms.js";
import type { PrismaClient } from "../generated/prisma/client.js";
import type { makeGuard } from "../http/guard.js";

export type RouteDeps = {
  app: FastifyInstance;
  prisma: PrismaClient;
  redis: Redis;
  sendSms: SendSms;
  guard: ReturnType<typeof makeGuard>;
};

export const ok = <T>(data: T) => ({ success: true as const, data });

export type IdParams = { Params: { id: string } };
