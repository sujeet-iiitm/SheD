import type { PrismaClient, User } from "../generated/prisma/client.js";
import { ApiError } from "../http/errors.js";
import type { Identity } from "./firebase.js";

const isUniqueViolation = (err: unknown) => (err as { code?: string }).code === "P2002";

/**
 * Finds the SheD user for a verified identity, creating a customer on first sign-in.
 * Vendors, riders and the admin are pre-registered by email, so their first
 * sign-in links the Google account to the existing row and keeps its role.
 */
export async function resolveUser(prisma: PrismaClient, identity: Identity): Promise<User> {
  const user = await findOrCreate(prisma, identity);
  if (!user.isActive) {
    throw new ApiError(403, "ACCOUNT_DISABLED", "This account is disabled. Please contact SheD support.");
  }
  return user;
}

async function findOrCreate(prisma: PrismaClient, identity: Identity): Promise<User> {
  const { uid, email, name } = identity;

  const known = await prisma.user.findUnique({ where: { firebaseUid: uid } });
  if (known) return known;

  // An unverified email must never claim a pre-registered vendor/rider/admin row.
  if (!email || !identity.emailVerified) {
    throw new ApiError(403, "EMAIL_NOT_VERIFIED", "Please use a Google account with a verified email.");
  }

  // The firebaseUid: null filter makes linking atomic: a row is only claimed once.
  const linked = await prisma.user.updateMany({
    where: { email, firebaseUid: null },
    data: { firebaseUid: uid },
  });
  if (linked.count === 0) {
    try {
      return await prisma.user.create({ data: { firebaseUid: uid, email, name: name ?? null } });
    } catch (err) {
      if (!isUniqueViolation(err)) throw err;
      // Either a parallel request just created this user, or the email has another uid.
    }
  }

  const user = await prisma.user.findUnique({ where: { firebaseUid: uid } });
  if (!user) {
    throw new ApiError(409, "ACCOUNT_CONFLICT", "This email is already linked to another sign-in.");
  }
  return user;
}

/** Fields the app may see. firebaseUid and timestamps stay on the server. */
export const publicUser = (u: User) => ({
  id: u.id,
  role: u.role,
  email: u.email,
  name: u.name,
  phone: u.phone,
  isActive: u.isActive,
  codBlocked: u.codBlocked,
});
