# SheD Integration Keys & Configuration Guide

Keep all secrets strictly in `shed-backend/.env` (never commit `.env`, never put secrets in Flutter code).

---

## 1. Switching the App from Demo Mode to the Live API

Build/run with compile-time flags:

```bash
flutter run -d web-server --web-port 5000 \
  --dart-define=DEMO_MODE=false \
  --dart-define=API_BASE_URL=https://api.your-domain.in
```

Default (`DEMO_MODE=true`) uses `DemoRepository`. Setting `DEMO_MODE=false` activates `ApiRepository` (powered by `Dio` in `lib/data/api_client.dart`).

> **Note:** `ApiRepository` currently maps to `/v1/...` paths matching `shed-backend/prisma/schema.prisma`. Once your `docs/SheD_Phase1_Spec.md` routes are implemented in `shed-backend/`, verify every path matches exactly. Also wire `apiClientProvider`'s `tokenProvider` to `FirebaseAuth.instance.currentUser?.getIdToken()`.

---

## 2. Firebase Auth (Google Sign-In)

1. In **[Firebase Console](https://console.firebase.google.com/)** → **Authentication → Sign-in method**, enable **Google**.
2. **Android (`shed_app/android/`)**:
   - Generate debug and release SHA-1 & SHA-256 fingerprints:
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey
     ```
   - Add both fingerprints under **Project Settings → General → Your Android App → Add fingerprint**.
   - Download `google-services.json` and place it at `shed_app/android/app/google-services.json`.
3. **Web**: Firebase automatically provisions a **Web application OAuth Client ID** when Google Sign-In is enabled (found in Google Cloud Console → APIs & Services → Credentials).
4. **Backend (`shed-backend/.env`)**:
   - Generate a service account JSON in **Firebase Console → Project Settings → Service Accounts**.
   - Store the file outside git and set:
     ```env
     FIREBASE_SERVICE_ACCOUNT_PATH=/path/to/firebase-service-account.json
     ```

---

## 3. PhonePe Standard Checkout v2 (UPI Only + COD)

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

