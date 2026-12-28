# Fixilex — Commercial Production Deployment Manual

This guide outlines end-to-end production deployment steps for the **Fixilex** ecosystem. NOTE: examples below still show old quickfix domains/names — do not use them until Fixilex domains are bought and DNS/API are moved; the live API base URL in the apps was intentionally left unchanged across the Cloud Backend, Database, Android Play Store, and Apple App Store.

> Security rule (25 Dec 2026 audit): **never seed users in production.**
> `backend/prisma/seed.ts` is catalog-only (brands/models/repairs) and
> creates no customer, technician, or admin accounts. Staff accounts are
> created through the admin API, or once via the bootstrap variables below.

---

## 1. Backend & Database Deployment

### A. Production environment checklist (names/flags only — set real values in the host's secret store, never in this repo)

Required:
- `NODE_ENV=production`
- `DATABASE_URL`, `DIRECT_URL` (Prisma)
- `JWT_SECRET` (long random value, at least 32 characters; rotating it logs everyone out)
- OTP provider variables for Twilio (`TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, and `TWILIO_FROM_NUMBER` / `TWILIO_MESSAGING_SERVICE_SID` / `TWILIO_VERIFY_SERVICE_SID`), WhatsApp (`WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`), **or** MSG91 (`MSG91_AUTH_KEY`, `MSG91_TEMPLATE_ID`); set `OTP_PROVIDER=twilio` to force Twilio when WhatsApp secrets are also present
- Storage: `CLOUDINARY_CLOUD_NAME` + `CLOUDINARY_API_KEY` + `CLOUDINARY_API_SECRET` (or `CLOUDINARY_URL`), and/or `SUPABASE_URL` + `SUPABASE_SERVICE_ROLE_KEY`
- `CORS_ORIGINS` (exact production web origins, comma-separated)

Security flags — verify each one in the deployed environment:
- `ALLOW_DEV_OTP` unset or `false` in production (dev OTP is triple-gated in code and never honoured in production; optional `DISABLE_DEV_OTP=true` as belt-and-braces)
- Dead flags from before the 25 Dec 2026 hardening — remove if present: `ALLOW_DEV_OTP_FALLBACK`, `DISABLE_DIRECT_STAFF_LOGIN` (endpoint deleted, no flag revives it), `ALLOW_LOCALHOST_CORS`
- `TRUST_PROXY_HEADERS=true` only on the Worker / behind Cloudflare; unset or `false` on any directly reachable origin
- `CLOUDINARY_PUBLIC_UPLOADS` unset or `false` (uploads are private/signed by default; only set `true` for a deliberate public-delivery decision)
- `SUPABASE_PUBLIC_BUCKET` unset or `false`, and the `device-photos` bucket itself set to private in Supabase
- `SERVICE_AREA_CITIES` (comma-separated service cities; defaults to Bengaluru,Bangalore)
- `STORAGE_ALLOWED_HOSTS` (optional extra image hosts allowed in booking deviceImages; normally unset)
- `SEED_DEACTIVATE_MISSING` unset or `false` (only `true` for a deliberate catalog cleanup run)

One-time bootstrap only (remove immediately after first admin exists):
- `BOOTSTRAP_ADMIN_PHONE`, `BOOTSTRAP_ADMIN_NAME`
- `ALLOW_PRODUCTION_BOOTSTRAP_ADMIN=true` (required for that single production run; the seed refuses to bootstrap an admin in production without it, and never re-promotes an existing account)

### B. Database migrations (run before deploying backend code that needs them)

The 25 Dec 2026 security hardening adds additive schema only:
`Booking.clientRequestId` (+ unique with `userId`), `Booking.paymentAmount`,
`Booking.paymentConfirmedAt`, `Booking.completedAt`, `Booking.lastActorId`,
`Booking.lastActorRole`, `OrderTimelineEvent.actorId/actorRole/metadata`,
and new `Upload` and `AuditLog` tables.

```bash
cd backend
# 1. Back up the production database first (host snapshot / pg_dump).
# 2. Create the migration once, locally against a dev database:
npx prisma migrate dev --name security_hardening_2026_12_25
# 3. Commit the generated prisma/migrations folder.
# 4. In production, apply committed migrations only:
npx prisma migrate deploy
npx prisma generate
# 5. Then deploy the backend build.
npm run build
```

Deploy order matters: migration first, backend second. Uploads, booking
idempotency, claim/advance evidence, warranty, and audit logging all read
or write the new columns/tables.

### C. Catalog seed (production-safe, catalog only)

```bash
cd backend
npm run prisma:seed
```

This upserts brands, models, and repair services only. It does not create
or promote any user. Do not run any older seed copy (including a stale
compiled `prisma/seed.js` if present — delete it) against production.

Before first launch, audit the production `User` table: remove or demote
any seeded/demo staff accounts, confirm the ADMIN count is intentional,
and confirm every TECHNICIAN user has a matching active `Technician` row
(technicians without one now fail closed with 403).

### D. Session rotation after auth hardening

If staff direct-login or the dev OTP was ever reachable in production,
revoke existing staff sessions by incrementing `tokenVersion` for staff
users (or use `PATCH /api/admin/users/:id/revoke` per user, which also
demotes). Everyone affected must log in again with OTP. Rotating
`JWT_SECRET` revokes all sessions at once.

### E. Docker Containerization (`./backend/Dockerfile`)
```dockerfile
FROM node:20-alpine AS builder
WORKDIR /app
COPY package*.json ./
COPY prisma ./prisma/
RUN npm ci
COPY . .
RUN npx prisma generate && npm run build

FROM node:20-alpine AS runner
WORKDIR /app
COPY --from=builder /app/package*.json ./
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/public ./public
RUN npm ci --only=production && npx prisma generate
EXPOSE 8080
CMD ["node", "dist/server.js"]
```

### F. Deploy to Google Cloud Run / AWS ECS
```bash
# 1. Build & Push Image (replace <your-registry> with your real registry path)
docker build -t <your-registry>/fixilex-api:latest ./backend
docker push <your-registry>/fixilex-api:latest

# 2. Run Database Migrations (see section B for the full sequence)
cd backend
npx prisma migrate deploy

# 3. Seed Production Catalog ONLY (no users are created)
npm run prisma:seed
```

---

## 2. Android Google Play Store Release

Keep the upload keystore and `key.properties` **outside** the OneDrive-synced
project folder and outside git; back them up in a password manager / secure
vault. Losing them can block future Play Store updates.

### A. Generate Upload Keystore (in a private folder outside the repo)
```bash
keytool -genkey -v -keystore <private-folder>/upload-keystore.jks \
  -alias fixilex-key -keyalg RSA -keysize 2048 -validity 10000
```

### B. Configure `android/key.properties` (points at the private keystore path; never commit real passwords)
```properties
storePassword=<from your password manager>
keyPassword=<from your password manager>
keyAlias=fixilex-key
storeFile=<absolute path outside the repo>
```

### C. Build Signed Android App Bundle
```bash
flutter build appbundle --release --obfuscate --split-debug-info=./build/app/outputs/symbols
```
The resulting `.aab` file at `build/app/outputs/bundle/release/app-release.aab` is ready for upload to Google Play Console (Internal Testing Track).

---

## 3. Operations & Field Dispatch Portals

- **Admin app**: `admin_app/` (Flutter, OTP login, ADMIN role) for dispatch and operations. No public admin web dashboard URL is documented here — do not expose one without auth in front of it.
- **Technician app**: `technician_app/` (Flutter, OTP login, TECHNICIAN role with matching Technician row).
- **Automated CI**: pushes/PRs run `.github/workflows/flutter_ci.yml` (analyze/test for all three apps, backend build + `npm audit`, secret scan). Confirm it actually runs after first push and enable branch protection on `main`.
