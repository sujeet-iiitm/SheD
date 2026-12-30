# SheD Integration Keys & Configuration Guide

Keep all secrets strictly in `shed-backend/.env` (never commit `.env`, never put secrets in Flutter code).

---

## 1. Switching the App from Demo Mode to the Live API

Build/run with compile-time flags:

```bash
# Against the live backend (https://shed-backend.vercel.app)
flutter run -d web-server --web-port 5000 \
  --dart-define-from-file=firebase.json \
  --dart-define=DEMO_MODE=false

# Against the backend on this computer: also add
#   --dart-define=API_BASE_URL=http://localhost:4000
```

Android APK for a phone (made at `build/app/outputs/flutter-apk/app-release.apk`):

```bash
flutter build apk --release --target-platform android-arm64 \
  --dart-define-from-file=firebase.json --dart-define=DEMO_MODE=false
```

It is signed with this computer's debug key, which is fine for testing but not for the Play Store.

Default (`DEMO_MODE=true`) uses `DemoRepository`. Setting `DEMO_MODE=false` activates `ApiRepository` (powered by `Dio` in `lib/data/api_client.dart`).

> The backend implements every route `ApiRepository` uses. On the first run with an empty database, sign in as the admin (`ADMIN_EMAIL`), add a shop and a rider, and verify the rider. They then sign in with the Google emails you entered.

---

## 2. Google Sign-In (Firebase Auth)

How it works: Google sign-in → Firebase ID token → `POST /v1/auth/session` → the backend verifies the token and returns the user and role from Postgres. New emails become customers. Vendors, riders and the admin are matched by the email already saved for them.

### Firebase Console (once)

1. Create a project at **[console.firebase.google.com](https://console.firebase.google.com/)**.
2. **Authentication → Sign-in method** → enable **Google**. Expand it and copy the **Web client ID** (under *Web SDK configuration*).
3. **Project settings → General → Your apps**:
   - Add a **Web** app. Copy `apiKey`, `appId`, `projectId` and `messagingSenderId`.
   - Add an **Android** app with package name `com.shed.shed_app`, then **Add fingerprint** with the SHA-1 of every key that signs the app. For the debug key:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android
     ```
   - Download `google-services.json` only to read two values from it: `current_key` (Android API key) and `mobilesdk_app_id` (Android app ID). The file itself is not needed in the project.
4. **Authentication → Settings → Authorized domains** → make sure `localhost` is listed, and later your real domain.

### App

```bash
cd shed_app
cp firebase.example.json firebase.json   # then fill in the values
flutter run --dart-define-from-file=firebase.json
flutter run -d web-server --web-port 5000 --dart-define-from-file=firebase.json
```

These values are public identifiers, not secrets. Without the file, the Google button signs in the demo customer.

With a local backend on a real Android phone, `localhost` is the phone itself. With USB debugging, run `adb reverse tcp:4000 tcp:4000`.

### Backend

Set the project ID in `shed-backend/.env`, then run `npm run dev`:

```env
FIREBASE_PROJECT_ID=your-project-id
```

Sign-in needs no service account key. (Push notifications do, see below.)
In production, also set `CORS_ORIGINS=https://your-web-domain`. All Vercel settings are listed in `shed-backend/README.md`.

### While `DEMO_MODE=true`

Google sign-in and roles are real, but shops and orders are still sample data. Vendor and rider accounts signed in with Google have no matching sample shop, so use the demo buttons to view those dashboards.

---

## 2b. Push Notifications (Firebase Cloud Messaging)

1. **Server key (secret):** Firebase Console → **Project settings → Service accounts → Generate new private key**. Save the file as `shed-backend/serviceAccount.json` (ignored by git) and set in `shed-backend/.env`:
   ```env
   FIREBASE_SERVICE_ACCOUNT_PATH=./serviceAccount.json
   ```
   Restart the backend. While this is empty, notifications are only printed in the backend terminal.
2. **Browser key (public):** **Project settings → Cloud Messaging → Web Push certificates → Generate key pair**. Put the key in `firebase.json` as `FIREBASE_WEB_VAPID_KEY`, then restart `flutter run`. Android does not need it.

Vendors, riders and the admin are asked for permission after sign-in, customers after placing an order.

---

## 3. PhonePe Standard Checkout v2 (UPI Only + COD)

> Not built yet. The backend refuses UPI orders and the app shows only Cash on Delivery (`upiEnabled: false` in `/v1/settings`).

PhonePe v2 uses **OAuth 2.0 client credentials** (replacing legacy Salt Key/Index):

1. Open **PhonePe Business Dashboard → Developer Settings** and copy:
   - `PHONEPE_CLIENT_ID`
   - `PHONEPE_CLIENT_SECRET`
   - `PHONEPE_CLIENT_VERSION` (typically `1`)
2. Configure webhook listener credentials for HTTPS webhook callbacks (`checkout.order.completed`, `checkout.order.failed`):
   - `PHONEPE_WEBHOOK_USERNAME`
   - `PHONEPE_WEBHOOK_PASSWORD`
3. Put all five strictly in `shed-backend/.env`. **Never embed PhonePe keys in `shed_app/`.**
4. Endpoints (reference):
   - Sandbox OAuth: `POST https://api-preprod.phonepe.com/apis/pg-sandbox/v1/oauth/token`
   - Sandbox Pay: `POST https://api-preprod.phonepe.com/apis/pg-sandbox/checkout/v2/pay`
   - Sandbox Status: `GET https://api-preprod.phonepe.com/apis/pg-sandbox/checkout/v2/order/{merchantOrderId}/status`
   - Production OAuth: `POST https://api.phonepe.com/apis/identity-manager/v1/oauth/token`
   - Production Pay: `POST https://api.phonepe.com/apis/pg/checkout/v2/pay`
   - Production Status: `GET https://api.phonepe.com/apis/pg/checkout/v2/order/{merchantOrderId}/status`
5. Always mark orders `PAID` only after the backend confirms `state === "COMPLETED"` and the exact paise `amount` via the **Order Status API** (never trust webhook alone).

---

## 4. Cloudinary (Signed Menu & Shop Image Uploads)

> Not built yet.

1. In **[Cloudinary Console](https://console.cloudinary.com/)** → **Settings → API Keys**, copy:
   - `CLOUDINARY_CLOUD_NAME`
   - `CLOUDINARY_API_KEY`
   - `CLOUDINARY_API_SECRET` (server **only** — never in Flutter!)
2. Put all three in `shed-backend/.env`.
3. Optionally create a **signed** upload preset in Cloudinary Settings for folder/size/format rules.
4. Flow: vendor app asks backend for `{ signature, timestamp, apiKey, cloudName }` → app uploads directly via multipart POST to `https://api.cloudinary.com/v1_1/<cloud_name>/image/upload`. Signatures expire after 1 hour.

---

## 5. Map Tiles (Production Launch)

`AppConfig.mapTileUrl` currently points to OpenStreetMap public tiles (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`) for development only.
Before public launch, swap it in `lib/app/config.dart` to a commercial/self-hosted tile provider (e.g. MapTiler, Stadia Maps, or Mapbox) that complies with usage limits.

