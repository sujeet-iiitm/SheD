// Sends one test SMS through the phone in .env and waits for its result: npm run sms:test 98XXXXXXXX
import { setTimeout as sleep } from "node:timers/promises";
import { basicAuth, gatewayFromEnv as gateway, queueSms } from "../src/auth/sms.js";

const stop = (message: string): never => {
  console.error(message);
  process.exit(1);
};

const phone = process.argv[2] ?? "";
if (!/^[6-9]\d{9}$/.test(phone)) stop("Give a 10-digit mobile number: npm run sms:test 98XXXXXXXX");
if (!gateway.url || !gateway.username || !gateway.password) {
  stop("Fill SMS_GATEWAY_URL, SMS_GATEWAY_USERNAME and SMS_GATEWAY_PASSWORD in .env first.");
}

try {
  const id = await queueSms(gateway, phone, "SheD test: your SMS gateway is working.");
  console.log("The gateway accepted the message. Waiting for the phone to send it...");
  for (let i = 0; i < 20; i++) {
    await sleep(2000);
    const res = await fetch(`${gateway.url.replace(/\/+$/, "")}/${id}`, {
      headers: { authorization: basicAuth(gateway) },
      signal: AbortSignal.timeout(10_000),
    });
    if (!res.ok) continue;
    const { state } = (await res.json()) as { state: string };
    if (state === "Sent" || state === "Delivered") {
      console.log(`${state}. Now set SMS_PROVIDER=gateway in .env and restart the backend.`);
      process.exit(0);
    }
    if (state === "Failed") stop("The phone could not send it. Check its balance/SMS pack, signal and SMS permission.");
  }
  stop("No result after 40 seconds. Open the app on the phone and check that the service is running.");
} catch (err) {
  const e = err as Error;
  if (e.message.endsWith("401")) stop("Wrong username or password. Copy them again from the app.");
  stop(`Could not reach the gateway (${e.message}). Check the URL, that the service is running, and the Wi-Fi.`);
}
