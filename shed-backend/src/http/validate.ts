import { z } from "zod";
import { ApiError } from "./errors.js";

/** Parses untrusted input, turning the first problem into a message the app can show. */
export function parse<T extends z.ZodType>(schema: T, data: unknown): z.output<T> {
  const result = schema.safeParse(data ?? {});
  if (result.success) return result.data;
  const issue = result.error.issues[0];
  if (!issue) throw new ApiError(400, "INVALID_INPUT", "Invalid request.");
  // Zod's own wording ("Invalid input: ...", "Too small: ...") only makes sense with the field name.
  const generic = /^(Invalid|Too|Unrecognized)\b/.test(issue.message);
  throw new ApiError(400, "INVALID_INPUT", generic ? `${issue.path.join(".")}: ${issue.message}` : issue.message);
}

export function text(label: string, min: number, max: number) {
  const message = `${label} must be ${min} to ${max} characters`;
  return z.string(`${label} is required`).trim().min(min, message).max(max, message);
}

/** Accepts "+91 98765-43210", "09876543210" or "9876543210"; returns the 10 digits. */
export const phone = z
  .string()
  .transform((raw) => raw.replace(/\D/g, "").replace(/^(91(?=\d{10}$)|0(?=\d{10}$))/, ""))
  .refine((p) => /^[6-9]\d{9}$/.test(p), "Enter a valid 10-digit Indian mobile number");

export const email = z.string().trim().toLowerCase().pipe(z.email("Enter a valid email address"));
export const lat = z.number().min(-90).max(90);
export const lng = z.number().min(-180).max(180);
export const reason = z.object({ reason: z.string().trim().max(200).default("") });
