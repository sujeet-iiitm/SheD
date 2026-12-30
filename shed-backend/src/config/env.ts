import "dotenv/config";
import { z } from "zod";

const base = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().positive().default(4000),
  DATABASE_URL: z.string().min(1),
  REDIS_URL: z.string().min(1),
  SMS_PROVIDER: z.enum(["console", "gateway"]).default("console"),
  SMS_GATEWAY_URL: z.string().trim().default(""),
  SMS_GATEWAY_TOKEN: z.string().trim().default(""),
  OTP_SECRET: z.string().min(32),
  FIREBASE_PROJECT_ID: z.string().trim().default(""), // empty = Google sign-in off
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
  .refine((e) => e.SMS_PROVIDER !== "gateway" || /^https?:\/\//.test(e.SMS_GATEWAY_URL), {
    message: "SMS_PROVIDER=gateway needs SMS_GATEWAY_URL",
  })
  .refine((e) => e.NODE_ENV !== "production" || e.SMS_PROVIDER !== "console", {
    message: "SMS_PROVIDER=console prints OTPs in the log, so it is not allowed in production",
  });

export const env = schema.parse(process.env);
