# SheD backend

## First time (Ubuntu on WSL)
    bash setup.sh you@gmail.com

## Every day
    bash start.sh
Check: http://localhost:4000/health

## Build and run production
    npm run build
    npm start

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

## Not built yet
UPI payments (PhonePe), image uploads and push notifications. Until UPI exists, the app offers only Cash on Delivery.
