import { z } from "zod";
import { sendOtp, verifyOtp } from "../auth/otp.js";
import { publicUser } from "../auth/session.js";
import { getSettings, requireInTown } from "../domain/pricing.js";
import type { Address, PlatformSetting } from "../generated/prisma/client.js";
import { ApiError } from "../http/errors.js";
import { lat, lng, parse, phone, text } from "../http/validate.js";
import { type IdParams, ok, type RouteDeps } from "./deps.js";

const MAX_ADDRESSES = 20;
const MAX_DEVICES = 10;

const otpSend = z.object({ phone });
const otpVerify = z.object({ phone, code: z.string().trim().regex(/^\d{6}$/, "Enter the 6-digit OTP") });
const addressBody = z.object({
  label: text("Label", 1, 40),
  lat,
  lng,
  landmark: text("Landmark", 5, 120),
});

const deviceToken = z.string().trim().min(20).max(4096);
const deviceBody = z.object({ token: deviceToken, platform: z.enum(["ANDROID", "WEB"]) });

const addressView = (a: Address) => ({ id: a.id, label: a.label, lat: a.lat, lng: a.lng, landmark: a.landmark });

export const settingsView = ({ id, updatedAt, ...s }: PlatformSetting) => ({
  ...s,
  upiEnabled: false, // turn on once the PhonePe payment flow exists
});

export function accountRoutes({ app, prisma, redis, sendSms, guard }: RouteDeps) {
  app.get("/v1/me", { preHandler: guard() }, async (req) => ok(publicUser(req.user)));

  app.get("/v1/settings", { preHandler: guard() }, async () => ok(settingsView(await getSettings(prisma))));

  app.post("/v1/auth/otp/send", { preHandler: guard() }, async (req) => {
    const body = parse(otpSend, req.body);
    return ok(await sendOtp(redis, sendSms, req.user.id, body.phone));
  });

  app.post("/v1/auth/otp/verify", { preHandler: guard() }, async (req) => {
    const body = parse(otpVerify, req.body);
    await verifyOtp(redis, req.user.id, body.phone, body.code);
    try {
      await prisma.user.update({ where: { id: req.user.id }, data: { phone: body.phone } });
    } catch (err) {
      if ((err as { code?: string }).code !== "P2002") throw err;
      throw new ApiError(409, "PHONE_IN_USE", "This number is already linked to another SheD account.");
    }
    return ok({ phone: body.phone });
  });

  // A device belongs to whoever signed in on it last.
  app.post("/v1/devices", { preHandler: guard() }, async (req) => {
    const { token, platform } = parse(deviceBody, req.body);
    const userId = req.user.id;
    await prisma.deviceToken.upsert({
      where: { token },
      update: { userId, platform },
      create: { token, userId, platform },
    });
    const extra = await prisma.deviceToken.findMany({
      where: { userId },
      orderBy: { updatedAt: "desc" },
      skip: MAX_DEVICES,
      select: { token: true },
    });
    if (extra.length) await prisma.deviceToken.deleteMany({ where: { token: { in: extra.map((d) => d.token) } } });
    return ok(null);
  });

  app.post("/v1/devices/remove", { preHandler: guard() }, async (req) => {
    const { token } = parse(z.object({ token: deviceToken }), req.body);
    await prisma.deviceToken.deleteMany({ where: { token, userId: req.user.id } });
    return ok(null);
  });

  app.get("/v1/addresses", { preHandler: guard() }, async (req) => {
    const rows = await prisma.address.findMany({ where: { userId: req.user.id } });
    return ok(rows.map(addressView));
  });

  app.post("/v1/addresses", { preHandler: guard() }, async (req) => {
    const body = parse(addressBody, req.body);
    requireInTown(body, await getSettings(prisma));
    if ((await prisma.address.count({ where: { userId: req.user.id } })) >= MAX_ADDRESSES) {
      throw new ApiError(400, "TOO_MANY_ADDRESSES", `You can save up to ${MAX_ADDRESSES} addresses.`);
    }
    return ok(addressView(await prisma.address.create({ data: { ...body, userId: req.user.id } })));
  });

  app.delete<IdParams>("/v1/addresses/:id", { preHandler: guard() }, async (req) => {
    await prisma.address.deleteMany({ where: { id: req.params.id, userId: req.user.id } });
    return ok(null);
  });
}
