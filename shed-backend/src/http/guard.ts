import type { FastifyRequest } from "fastify";
import type { VerifyToken } from "../auth/firebase.js";
import { resolveUser } from "../auth/session.js";
import type { PrismaClient, Role, User } from "../generated/prisma/client.js";
import { ApiError } from "./errors.js";

declare module "fastify" {
  interface FastifyRequest {
    /** Set by the guard; only read it in guarded routes. */
    user: User;
  }
}

export function bearerToken(req: FastifyRequest): string {
  const token = /^Bearer (\S+)$/i.exec(req.headers.authorization ?? "")?.[1];
  if (!token) throw new ApiError(401, "UNAUTHENTICATED", "Please sign in again.");
  return token;
}

/** guard() = any signed-in user; guard("ADMIN") = that role only. The role is read from the DB each time. */
export const makeGuard =
  (prisma: PrismaClient, verifyToken: VerifyToken) =>
  (...roles: Role[]) =>
  async (req: FastifyRequest) => {
    req.user = await resolveUser(prisma, await verifyToken(bearerToken(req)));
    if (roles.length && !roles.includes(req.user.role)) {
      throw new ApiError(403, "FORBIDDEN", "You do not have permission for this action.");
    }
  };
