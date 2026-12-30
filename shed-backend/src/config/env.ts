import "dotenv/config";
import { z } from "zod";

const isJson = (text: string) => {
  try {
    JSON.parse(text);
    return true;
  } catch {
    return false;
  }
};

const base = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().positive().default(4000),
  DATABASE_URL: z.string().trim().regex(/^postgres(ql)?:\/\//, "must start with postgresql://"),
  REDIS_URL: z.string().trim().regex(/^rediss?:\/\//, "must start with redis:// or rediss://"),
  SMS_PROVIDER: z.enum(["console", "gateway"]).default("console"),
  SMS_GATEWAY_URL: z.string().trim().default(""),
  SMS_GATEWAY_USERNAME: z.string().trim().default(""),
  SMS_GATEWAY_PASSWORD: z.string().trim().default(""),
  SMS_GATEWAY_SIM: z // SIM slot 1, 2 or 3; empty = the phone's own setting
    .enum(["", "1", "2", "3"])
    .default("")
    .transform((v) => (v ? Number(v) : undefined)),
  OTP_SECRET: z.string().min(32),
  FIREBASE_PROJECT_ID: z.string().trim().default(""), // empty = Google sign-in off
  // Push notifications: the key as a file, or its content where files cannot be uploaded (Vercel). Both empty = off.
  FIREBASE_SERVICE_ACCOUNT_PATH: z.string().trim().default(""),
  FIREBASE_SERVICE_ACCOUNT_JSON: z
    .string()
    .trim()
    .default("")
    .refine((v) => !v || isJson(v), { message: "FIREBASE_SERVICE_ACCOUNT_JSON must be the whole key file, including the outer { and }" }),
  ALLOW_CONSOLE_OTP: z // testing only: lets production print OTPs in its log
    .enum(["true", "false"])
    .default("false")
    .transform((v) => v === "true"),
  TRUST_PROXY: z // true only when a reverse proxy sits in front, so rate limits see the real client IP
    .enum(["true", "false"])
    .default("false")
    .transform((v) => v === "true"),
  CORS_ORIGINS: z // comma-separated web origins; localhost is always allowed outside production
    .string()
    .default("")
    .transform((s) => s.split(",").map((o) => o.trim()).filter(Boolean)),
});

const schema = base
  .refine(
    (e) =>
      e.SMS_PROVIDER !== "gateway" ||
      (/^https?:\/\//.test(e.SMS_GATEWAY_URL) && e.SMS_GATEWAY_USERNAME && e.SMS_GATEWAY_PASSWORD),
    { message: "SMS_PROVIDER=gateway needs SMS_GATEWAY_URL, SMS_GATEWAY_USERNAME and SMS_GATEWAY_PASSWORD" },
  )
  .refine(
    (e) => e.NODE_ENV !== "production" || e.SMS_PROVIDER !== "gateway" || e.SMS_GATEWAY_URL.startsWith("https://"),
    { message: "In production SMS_GATEWAY_URL must be https, or OTPs travel unencrypted" },
  )
  .refine((e) => e.NODE_ENV !== "production" || e.SMS_PROVIDER !== "console" || e.ALLOW_CONSOLE_OTP, {
    message: "SMS_PROVIDER=console prints OTPs in the log, so production needs SMS_PROVIDER=gateway (or ALLOW_CONSOLE_OTP=true while testing)",
  });

const onVercel = schema
  .refine((e) => !/(localhost|127\.0\.0\.1)[:/]/.test(e.DATABASE_URL), {
    message: "DATABASE_URL points to localhost, which does not exist on Vercel. Use a hosted Postgres",
  })
  .refine((e) => !/(localhost|127\.0\.0\.1)([:/]|$)/.test(e.REDIS_URL), {
    message: "REDIS_URL points to localhost, which does not exist on Vercel. Use a hosted Redis",
  })
  .refine((e) => !e.FIREBASE_SERVICE_ACCOUNT_PATH || e.FIREBASE_SERVICE_ACCOUNT_JSON, {
    message: "Delete FIREBASE_SERVICE_ACCOUNT_PATH: the file is not on Vercel. Use FIREBASE_SERVICE_ACCOUNT_JSON",
  });

export const env = (process.env.VERCEL ? onVercel : schema).parse(process.env);
