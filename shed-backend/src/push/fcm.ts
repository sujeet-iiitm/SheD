import { cert, initializeApp, type ServiceAccount } from "firebase-admin/app";
import { getMessaging } from "firebase-admin/messaging";
import { env } from "../config/env.js";

export type PushMessage = {
  title: string;
  body: string;
  /** Read by the app when the notification is tapped. */
  data: Record<string, string>;
  /** Replaces an earlier notification with the same tag. */
  tag: string;
  /** How long to keep trying if the phone is offline. */
  ttlSeconds: number;
};

/**
 * Sends to every device and returns the ones that no longer exist, so they can be deleted.
 * A device is identified by its Firebase Installation ID (FID), which replaced FCM tokens.
 */
export type SendPush = (fids: string[], message: PushMessage) => Promise<string[]>;

const MAX_DEVICES = 500; // Firebase's limit for one call
const NOT_REGISTERED = "messaging/installation-id-not-registered";

function viaFirebase(serviceAccount: string | ServiceAccount): SendPush {
  // Reads the key now, so a wrong one stops the server at startup instead of failing silently later.
  const messaging = getMessaging(initializeApp({ credential: cert(serviceAccount) }, "push"));
  return async (fids, { title, body, data, tag, ttlSeconds }) => {
    const dead: string[] = [];
    for (let i = 0; i < fids.length; i += MAX_DEVICES) {
      const batch = fids.slice(i, i + MAX_DEVICES);
      const { responses } = await messaging.sendEachForMulticast({
        fids: batch,
        notification: { title, body },
        data: { ...data, tag },
        android: {
          priority: "high",
          ttl: ttlSeconds * 1000,
          notification: { channelId: "orders", tag, defaultSound: true }, // channel: MainActivity.kt
        },
        webpush: { headers: { Urgency: "high", TTL: String(ttlSeconds) } },
      });
      responses.forEach((r, n) => {
        if (r.success) return;
        if (r.error?.code === NOT_REGISTERED) dead.push(batch[n]!);
        else console.error("Push could not be sent:", r.error?.code);
      });
    }
    return dead;
  };
}

const viaConsole: SendPush = async (fids, { title, body }) => {
  console.log(`\n[Push to ${fids.length} device(s), not sent: no service account] ${title}: ${body}\n`);
  return [];
};

export function makeSendPush(): SendPush {
  const key = env.FIREBASE_SERVICE_ACCOUNT_JSON
    ? (JSON.parse(env.FIREBASE_SERVICE_ACCOUNT_JSON) as ServiceAccount)
    : env.FIREBASE_SERVICE_ACCOUNT_PATH;
  return key ? viaFirebase(key) : viaConsole;
}
