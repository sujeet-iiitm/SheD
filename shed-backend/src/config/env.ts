import "dotenv/config";
import { z } from "zod";

const schema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().positive().default(4000),
  DATABASE_URL: z.string().min(1),
  REDIS_URL: z.string().min(1),
  SMS_PROVIDER: z.enum(["console"]).default("console"),
  OTP_SECRET: z.string().min(32),
});

export const env = schema.parse(process.env);
