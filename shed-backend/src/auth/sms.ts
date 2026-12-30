import { env } from "../config/env.js";

export type SendSms = (phone10: string, message: string) => Promise<void>;

const viaConsole: SendSms = async (phone10, message) => {
  console.log(`\n[SMS to +91${phone10}] ${message}\n`);
};

/** Posts to an SMS gateway you run yourself, for example a phone with a SIM card. */
const viaGateway: SendSms = async (phone10, message) => {
  const res = await fetch(env.SMS_GATEWAY_URL, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: `Bearer ${env.SMS_GATEWAY_TOKEN}` },
    body: JSON.stringify({ to: `+91${phone10}`, message }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok) throw new Error(`SMS gateway answered ${res.status}`);
};

export const sendSms: SendSms = env.SMS_PROVIDER === "gateway" ? viaGateway : viaConsole;
