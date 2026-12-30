import { getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { env } from "../config/env.js";
import { ApiError } from "../http/errors.js";

/** The parts of a verified Google identity that SheD uses. */
export type Identity = {
  uid: string;
  email: string | undefined;
  emailVerified: boolean;
  name: string | undefined;
};

export type VerifyToken = (idToken: string) => Promise<Identity>;

const BAD_TOKEN_CODES = new Set([
  "auth/argument-error",
  "auth/id-token-expired",
  "auth/invalid-id-token",
]);

/**
 * Checks the signature, expiry, issuer and audience of a Firebase ID token.
 * This needs only the project ID, not a service account key.
 */
export const verifyFirebaseToken: VerifyToken = async (idToken) => {
  if (!env.FIREBASE_PROJECT_ID) {
    throw new ApiError(503, "AUTH_NOT_CONFIGURED", "Google sign-in is not set up on the server yet.");
  }
  const app = getApps().find((a) => a.name === "[DEFAULT]") ?? initializeApp({ projectId: env.FIREBASE_PROJECT_ID });
  try {
    const token = await getAuth(app).verifyIdToken(idToken);
    return {
      uid: token.uid,
      email: token.email?.trim().toLowerCase(),
      emailVerified: token.email_verified === true,
      name: typeof token.name === "string" ? token.name : undefined,
    };
  } catch (err) {
    if (BAD_TOKEN_CODES.has((err as { code?: string }).code ?? "")) {
      throw new ApiError(401, "UNAUTHENTICATED", "Please sign in again.");
    }
    throw err; // e.g. Google's public keys could not be fetched
  }
};
