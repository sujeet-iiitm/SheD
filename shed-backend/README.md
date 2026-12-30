# SheD backend

## First time (Ubuntu on WSL)
    bash setup.sh you@gmail.com

## Every day
    bash start.sh
Check: http://localhost:4000/health

## Build and run production
    npm run build
    npm start

## Vercel (https://shed-backend.vercel.app)
Set these in Project > Settings > Environment Variables, then redeploy:

| Name | Value |
|---|---|
| `DATABASE_URL` | hosted Postgres, the *pooled* URL. `localhost` cannot work there |
| `REDIS_URL` | hosted Redis, `rediss://...` |
| `OTP_SECRET` | a new one: `openssl rand -hex 32` |
| `FIREBASE_PROJECT_ID` | same as `.env` |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | whole content of `serviceAccount.json`. Do not set `..._PATH` |
| `CORS_ORIGINS` | web app origins, e.g. `http://localhost:5000` while testing. Android does not need it |
| `TRUST_PROXY` | `true` |
| `SMS_PROVIDER` | `gateway` with `SMS_GATEWAY_...`; or `console` plus `ALLOW_CONSOLE_OTP=true` while testing |

Create the tables and admin once, and run `db:deploy` again after each new migration.
Use the *direct* URL here, not the pooled one, because migrations need a real session:

    read -rsp "Database URL: " DATABASE_URL && export DATABASE_URL
    npm run db:deploy && npm run db:seed
    unset DATABASE_URL

If a setting is wrong, `/health` names it. `"db":"down"` with correct settings usually means the tables are missing.

Vercel pauses the process between requests, so `src/background.ts` does the 30 s sweep during requests there.

## Database
    npm run db:migrate   # after editing schema.prisma
    npm run db:studio    # browse data

## Tests
    npm test
Uses its own database (`shed_test`, created automatically) and Redis DB 1, never your development data.

## How it works
- `src/routes/`: one file per role. Every route checks the Google token and reads the role from the database.
- `src/auth/otp.ts`: phone OTP. 6 digits, valid 5 minutes, 5 tries, 60 s between sends, 5 per hour per number.
  Only a keyed hash is stored, in Redis. In development the code is printed in this terminal.
- `src/domain/dispatch.ts`: picks the rider when a shop accepts an order.
  Only verified riders who are online are considered.
  1. Riders with no order in the last 10 minutes are equally free: one is picked at random.
  2. If everyone had one in the last 10 minutes: the least recently assigned rider gets it.
  3. If nobody is online, the order waits and is retried every 30 s and whenever a rider comes online.
- `src/domain/orders.ts`: order status changes and safety rules.
  - An order the shop does not accept within 10 minutes is cancelled (checked every 30 s).
  - A customer can have 3 orders in progress, and can send 10 checkouts a minute.
  - A shop can cancel with a reason until pickup. A rider can report a failed delivery after pickup.
- `src/domain/pricing.ts`: fees, distance and ETA. The app's own numbers are never trusted.

## OTP by SMS
Codes are sent by your own Android phone and SIM, using the free app "SMS Gateway for Android" (https://sms-gate.app).
1. Install the app, allow SMS, switch battery optimisation off for it, then start it in one of two modes:
   - **Local Server**: phone and computer on the same Wi-Fi. Nothing passes through a third party.
     URL: `http://<phone-ip>:8080/message`
   - **Cloud Server**: works from any network, needed once this backend is hosted.
     Numbers and codes pass through api.sms-gate.app. URL: `https://api.sms-gate.app/3rdparty/v1/messages`
2. Put the URL, username and password shown in the app into `.env` (`SMS_GATEWAY_...`).
3. `npm run sms:test 98XXXXXXXX` sends one SMS and reports whether the phone sent it.
4. Set `SMS_PROVIDER=gateway` and restart. `console` goes back to printing codes here.

This suits testing and a small launch: operators cap daily SMS per SIM, and OTPs stop if the phone is off.
For more volume, use a DLT-registered SMS provider; only `src/auth/sms.ts` has to change.

## Push notifications
Set `FIREBASE_SERVICE_ACCOUNT_PATH` in `.env` (see `shed_app/INTEGRATION_KEYS.md`). When empty, they are printed here.
`src/push/notifier.ts` decides who hears about each order event. It never includes OTPs, phones or addresses.

## Not built yet
UPI payments (PhonePe) and image uploads. Until UPI exists, the app offers only Cash on Delivery.
