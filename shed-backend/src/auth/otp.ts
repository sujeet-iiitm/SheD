import { createHmac, randomInt } from "node:crypto";
import type { Redis } from "ioredis";
import { env } from "../config/env.js";
import { ApiError } from "../http/errors.js";
import type { SendSms } from "./sms.js";

const TTL_S = 300;
const COOLDOWN_S = 60;
const MAX_ATTEMPTS = 5;
const MAX_PER_PHONE_HOUR = 5;
const MAX_PER_USER_HOUR = 10;

// Checks and counts in one step, so parallel guesses cannot exceed the limit.
// Returns 1 = correct (code consumed), -1 = no active code, -2 = locked, -10-n = wrong with n attempts left.
const VERIFY_LUA = `
local hash = redis.call('HGET', KEYS[1], 'hash')
if not hash then return -1 end
if tonumber(redis.call('HGET', KEYS[1], 'left')) <= 0 then return -2 end
if hash == ARGV[1] then redis.call('DEL', KEYS[1]) return 1 end
return -10 - redis.call('HINCRBY', KEYS[1], 'left', -1)`;

const otpKey = (userId: string, phone: string) => `otp:code:${userId}:${phone}`;

// Only this hash is stored, and it is tied to the user and phone.
const hashOf = (userId: string, phone: string, code: string) =>
  createHmac("sha256", env.OTP_SECRET).update(`${userId}:${phone}:${code}`).digest("hex");

async function hit(redis: Redis, key: string): Promise<number> {
  await redis.set(key, 0, "EX", 3600, "NX");
  return redis.incr(key);
}

export async function sendOtp(redis: Redis, sendSms: SendSms, userId: string, phone: string) {
  const cooldown = `otp:cooldown:${phone}`;
  if (!(await redis.set(cooldown, 1, "EX", COOLDOWN_S, "NX"))) {
    const wait = Math.max(1, await redis.ttl(cooldown));
    throw new ApiError(429, "RATE_LIMIT", `Please wait ${wait}s before requesting another OTP.`);
  }
  if (
    (await hit(redis, `otp:hour:user:${userId}`)) > MAX_PER_USER_HOUR ||
    (await hit(redis, `otp:hour:phone:${phone}`)) > MAX_PER_PHONE_HOUR
  ) {
    throw new ApiError(429, "RATE_LIMIT", "Too many OTP requests. Please try again after an hour.");
  }

  const code = String(randomInt(0, 1_000_000)).padStart(6, "0");
  const key = otpKey(userId, phone);
  await redis
    .multi()
    .hset(key, { hash: hashOf(userId, phone, code), left: MAX_ATTEMPTS })
    .expire(key, TTL_S)
    .exec();

  try {
    await sendSms(phone, `${code} is your SheD verification code. It expires in 5 minutes. Do not share it.`);
  } catch (err) {
    await redis.del(key, cooldown); // nothing was delivered, so allow an immediate retry
    console.error("SMS could not be sent:", (err as Error).message);
    throw new ApiError(502, "SMS_FAILED", "Could not send the OTP right now. Please try again.");
  }
  return { resendAfterSeconds: COOLDOWN_S, expiresInSeconds: TTL_S, attemptsRemaining: MAX_ATTEMPTS };
}

/** Returns normally only when the code is correct. Each code works once. */
export async function verifyOtp(redis: Redis, userId: string, phone: string, code: string): Promise<void> {
  const result = Number(await redis.eval(VERIFY_LUA, 1, otpKey(userId, phone), hashOf(userId, phone, code)));
  if (result === 1) return;
  if (result === -1) throw new ApiError(400, "OTP_EXPIRED", "This OTP has expired. Please request a new one.");
  const left = -10 - result;
  if (result === -2 || left <= 0) {
    throw new ApiError(429, "OTP_LOCKED", "Too many invalid attempts. Please request a new OTP.");
  }
  throw new ApiError(400, "OTP_MISMATCH", `Invalid OTP. ${left} attempt${left === 1 ? "" : "s"} left.`);
}
