# Fixilex

Doorstep mobile-repair platform for India: customers book a repair with transparent pricing, a technician picks up, repairs and returns the device, and every stage is tracked live. Zero advance — pay after repair (cash/UPI).

> **Status (25 Dec 2026):** rebranded to Fixilex and security-hardened (see `CHANGELOG.md` and `SECURITY.md`). Not yet publicly launched: build verification, production environment/DB checks, signing keystore, and domain purchase are still pending — see `FIXILEX_LAUNCH_STATUS.md` and `SECURITY_RELEASE_CHECKLIST.md`. Internal Dart package name is still `quickfix`; the live API domain may still say KaptonLab until Fixilex domains are bought and DNS/API are moved.

## Repository layout

| Path | What it is | Android ID |
|---|---|---|
| `lib/` (repo root) | Customer Flutter app | `in.fixilex.app` |
| `technician_app/` | Technician Flutter app (jobs, claim, stage updates) | `in.fixilex.technician` |
| `admin_app/` | Admin Flutter app (dispatch, users, operations) | `in.fixilex.admin` |
| `backend/` | TypeScript + Express + Prisma + PostgreSQL API (also deployable as a Cloudflare Worker) | — |
| `ci/`, `.github/workflows/` | CI: analyze/test all apps, backend build + `npm audit`, secret scan | — |

Customer app highlights: guest-first catalog browsing (brands/models/repairs with prices), GPS pickup address, slot booking, problem-photo upload, OTP login, 12-stage live repair tracking, cancel/reschedule, server-issued warranty certificate, support.

## Tech stack

- **Apps:** Flutter, Riverpod, go_router; JWT stored in `flutter_secure_storage` (all three apps)
- **Backend:** Node.js, TypeScript, Express, Prisma, PostgreSQL; OTP via WhatsApp / MSG91; photo storage via Cloudinary and/or Supabase (private by default); Sentry hooks; exact-allowlist CORS; global + auth rate limiting
- **Payments:** no online gateway yet — payment is recorded after repair (amount/method/customer confirmation required to mark PAID)

## Getting started

Prerequisites: Flutter SDK 3.24+, Node.js 20+, PostgreSQL (or a hosted Postgres URL for dev).

```bash
# Customer app (repo root); repeat in technician_app/ and admin_app/
flutter pub get
flutter analyze
flutter test
flutter run

# Backend
cd backend
npm install
npx prisma generate
npm run build
npm run prisma:seed   # catalog only — creates NO users
```

Release builds **fail closed** without signing config: copy `android/key.properties.example` to `android/key.properties` in each app and point it at an upload keystore stored **outside** this repo and outside OneDrive. Never commit `key.properties`, keystores, or `.env` files (see `.gitignore`).

## Environment variables (names only)

Set real values in the host's secret store / local `.env` — never in this repo. Full checklist: `DEPLOYMENT.md`.

- Core: `NODE_ENV`, `DATABASE_URL`, `DIRECT_URL`, `JWT_SECRET` (≥32 random chars; API refuses to start without it)
- OTP (one provider required in production): Twilio (`TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, plus `TWILIO_FROM_NUMBER` / `TWILIO_MESSAGING_SERVICE_SID` or `TWILIO_VERIFY_SERVICE_SID`), WhatsApp (`WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`, template vars), **or** MSG91 (`MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`); optional `OTP_PROVIDER=twilio|whatsapp|msg91|auto`
- Storage: `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET` and/or `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`
- Security/ops: `CORS_ORIGINS` (exact origins), `TRUST_PROXY_HEADERS` (only behind Cloudflare/trusted proxy), `SERVICE_AREA_CITIES`, `STORAGE_ALLOWED_HOSTS`
- Dev-only: `ALLOW_DEV_OTP` (honoured only when `NODE_ENV` is explicitly `development`/`test`; never set in production)
- One-time bootstrap only: `BOOTSTRAP_ADMIN_PHONE`, `BOOTSTRAP_ADMIN_NAME`, `ALLOW_PRODUCTION_BOOTSTRAP_ADMIN` — remove immediately after first admin exists

## Security

OTP-only login for customers, technicians and admins (no direct/password login); portal-scoped JWTs (7-day staff, 30-day customer) with DB role re-check and revocation; authenticated private photo uploads; technician access fails closed; admin actions audit-logged. Details, reporting, and known limitations: **`SECURITY.md`**. Pre-launch gate: **`SECURITY_RELEASE_CHECKLIST.md`**.

## Documentation

- `CHANGELOG.md` — what changed, dated
- `SECURITY.md` — auth model, token/upload handling, prod checklist, limitations
- `DEPLOYMENT.md` — production deployment, migrations, env, signing
- `FIXILEX_LAUNCH_STATUS.md` — launch status and remaining work
- `SECURITY_RELEASE_CHECKLIST.md` — launch-blocking checks
- `STALE_ARTIFACTS.md` — `webapp/`, `scratch/`, `webapp_react_archive/` decision (do not deploy from them)
- `backend/TEST_PLAN.md` — backend test cases to implement
- `DESIGN.md`, `plan.md` — design/product notes

## License

Private repository © 2026 AAAStartups. All rights reserved.
