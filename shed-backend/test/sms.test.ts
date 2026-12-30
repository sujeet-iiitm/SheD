// The SMS gateway client, against a fake phone.
import assert from "node:assert/strict";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { after, before, test } from "node:test";
import { queueSms } from "../src/auth/sms.js";

let seen: { auth: string | undefined; body: unknown };
let status = 202;
const phone = createServer(async (req, res) => {
  let raw = "";
  for await (const chunk of req) raw += chunk;
  seen = { auth: req.headers.authorization, body: JSON.parse(raw) };
  res.writeHead(status, { "content-type": "application/json" }).end(JSON.stringify({ id: "m1", state: "Pending" }));
});
const gateway = () => ({
  url: `http://127.0.0.1:${(phone.address() as AddressInfo).port}/message`,
  username: "sms",
  password: "p:ss",
});

before(() => new Promise<void>((done) => phone.listen(0, "127.0.0.1", done)));
after(() => phone.close());

test("an SMS is queued in the gateway app's format", async () => {
  assert.equal(await queueSms(gateway(), "9876543210", "Hi"), "m1");
  assert.equal(seen.auth, `Basic ${Buffer.from("sms:p:ss").toString("base64")}`);
  const body = { textMessage: { text: "Hi" }, phoneNumbers: ["+919876543210"], ttl: 300, priority: 100 };
  assert.deepEqual(seen.body, body);
  await queueSms({ ...gateway(), sim: 2 }, "9876543210", "Hi");
  assert.deepEqual(seen.body, { ...body, simNumber: 2 });
});

test("a refusal by the gateway is an error", async () => {
  status = 401;
  await assert.rejects(queueSms(gateway(), "9876543210", "Hi"), /answered 401/);
});
