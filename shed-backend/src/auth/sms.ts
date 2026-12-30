import { env } from "../config/env.js";

export type SendSms = (phone10: string, message: string) => Promise<void>;

const viaConsole: SendSms = async (phone10, message) => {
  console.log(`\n[SMS to +91${phone10}] ${message}\n`);
};

interface Gateway {
  url: string;
  username: string;
  password: string;
  /** SIM slot, from 1. Without it the app uses its own SIM setting. */
  sim?: number | undefined;
}

export const basicAuth = (g: Pick<Gateway, "username" | "password">) =>
  `Basic ${Buffer.from(`${g.username}:${g.password}`).toString("base64")}`;

/**
 * Queues an SMS on an Android phone running "SMS Gateway for Android" (sms-gate.app) and returns
 * its message ID. The phone sends it a moment later, so success here does not prove delivery.
 */
export async function queueSms(gateway: Gateway, phone10: string, message: string): Promise<string> {
  const res = await fetch(gateway.url, {
    method: "POST",
    headers: { "content-type": "application/json", authorization: basicAuth(gateway) },
    body: JSON.stringify({
      textMessage: { text: message },
      phoneNumbers: [`+91${phone10}`],
      ttl: 300, // if the phone was offline, do not send a code that has already expired
      priority: 100, // skip the app's delay between messages
      ...(gateway.sim && { simNumber: gateway.sim }),
    }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!res.ok) throw new Error(`SMS gateway answered ${res.status}`);
  return ((await res.json()) as { id: string }).id;
}

export const gatewayFromEnv: Gateway = {
  url: env.SMS_GATEWAY_URL,
  username: env.SMS_GATEWAY_USERNAME,
  password: env.SMS_GATEWAY_PASSWORD,
  sim: env.SMS_GATEWAY_SIM,
};

export const sendSms: SendSms =
  env.SMS_PROVIDER === "gateway"
    ? async (phone10, message) => void (await queueSms(gatewayFromEnv, phone10, message))
    : viaConsole;
