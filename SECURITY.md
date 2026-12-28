# Fixilex Security

Last reviewed: 25 Dec 2026 (full source audit + fix run; see `CHANGELOG.md`).
This file describes the intended security model. If code and this file disagree, treat it as a bug and report it.

## Reporting a vulnerability

Do not open a public issue with exploit details. Contact the repository owner privately (AAAStartups) with: affected app/endpoint, steps to reproduce with your own test account, and impact. Never test against other customers' data or production staff accounts.

## Authentication model

- **OTP-only login** for customers, technicians and admins. There is no password login and no staff direct-login (the old endpoint was deleted 25 Dec 2026; no flag revives it).
- OTPs are HMAC-hashed at rest, short-lived, single-use, attempt-limited with atomic attempt claiming, and issuance is rate-limited. Staff OTP responses are uniform whether or not the number is eligible (no enumeration oracle; response timing on real dispatch is a known residual).
- Production OTP requires a real provider (Twilio, WhatsApp, or MSG91). Issuance **fails closed** without one. A dev OTP is honoured only when `NODE_ENV` is explicitly `development`/`test` **and** `ALLOW_DEV_OTP=true`; never set that in production.
- OTP is restricted to Indian mobile numbers (product decision to confirm).
- Seed creates **no users** (catalog only). First admin is created via one-time bootstrap env vars, removed immediately after use; seed never re-promotes an existing account.

## Tokens and sessions

- JWTs are portal-scoped: the portal a token was issued for is a role ceiling (a technician-portal token cannot exercise ADMIN rights). Staff tokens expire in 7 days, customer tokens in 30 days.
- Role is re-checked from the database on every request; `tokenVersion` bump / admin revoke endpoint invalidates sessions. Rotating `JWT_SECRET` revokes all sessions.
- `JWT_SECRET` must be ≥32 random characters with no fallback — the API refuses to start otherwise. Worker runtime defaults `NODE_ENV` to production.
- Apps store JWTs in `flutter_secure_storage`; legacy plaintext tokens are migrated once then deleted. Logout/401 clears stored PII preferences; phone numbers are not persisted by the apps.

## Authorization

- Customers can only access their own bookings/orders/warranty (owner checks server-side; guest tracking is blocked).
- Technicians fail closed: no matching active `Technician` row means 403. Unassigned jobs are shown masked (no name/phone/address/coordinates/notes/images) until atomically claimed; stage advance requires assignment to that technician (or ADMIN) plus seal/checklist evidence; marking PAID requires amount, method and customer confirmation.
- Admin creation/promotion requires explicit confirmation, is audit-logged (`AuditLog`), and last-admin guards prevent lockout. Admin, claim, advance, booking and storage-delete actions are audit-logged with actor identity.
- State transitions use conditional updates, so cancel/advance/claim races return 409 instead of resurrecting cancelled orders.

## Uploads and customer photos

- Upload requires login, is rate-limited and quota-limited per user, and records ownership. Delivery is private by default (signed URLs / re-sign endpoint for owner/admin; delete endpoint for owner/admin). Public delivery requires explicit opt-in flags — leave them unset in production.
- Booking device images are validated against a storage-host/path allowlist or ownership-checked upload IDs; arbitrary image URLs are rejected.
- Known limitation: EXIF stripping is requested on the Cloudinary path but needs live-account verification; the Supabase path does not strip EXIF yet. Verify on the live storage account before launch (see checklist).

## Platform / release security

- Exact-allowlist CORS (`CORS_ORIGINS`); localhost origins only in explicit dev/test. Generic error responses with request IDs (verbose errors only in explicit dev/test).
- Global rate limiting on `/api`; auth limiters fail closed. Proxy IP headers are trusted only when `TRUST_PROXY_HEADERS=true` — set it only behind Cloudflare/a trusted proxy, otherwise IP limits are spoofable or collective.
- Android release signing fails closed without `key.properties`; keystore lives outside the repo and outside OneDrive, backed up offline, passwords in a password manager. R8 minify/shrink on for release. Cleartext traffic disabled in manifests.
- CI runs analyze/test for all apps, backend build + `npm audit --audit-level=high`, and a secret scan. Never commit `.env`, `key.properties`, keystores, service-account JSON, or build artifacts (`.gitignore` covers these; if a secret was ever committed, rotate it — gitignore alone is not enough).

## Production checklist (summary)

Full gate: `SECURITY_RELEASE_CHECKLIST.md`. In short, before public launch:

1. `NODE_ENV=production`, strong `JWT_SECRET`, real OTP provider vars, `ALLOW_DEV_OTP` unset, exact `CORS_ORIGINS`, private storage bucket/flags, `TRUST_PROXY_HEADERS` only behind Cloudflare.
2. DB migration applied before backend deploy; prod DB audited for seeded/demo staff; staff `tokenVersion` bumped; every TECHNICIAN user has an active Technician row.
3. Build checks pass (`flutter analyze/test` ×3, backend build), signed R8 release smoke-tested on a real device, CI green, branch protection on `main`.

## Known limitations / needs validation

- Builds/tests were not run during the 25 Dec 2026 fix run; compile status must be verified on a dev machine.
- EXIF stripping and private delivery need verification on the live Cloudinary/Supabase account; Cloudinary authenticated URLs are signed but non-expiring.
- Dependency upgrade + authorised CVE check not yet done; CI `npm audit` may flag existing issues on first run — triage, don't silence. GitHub Actions are pinned to major tags, not commit SHAs yet.
- Backend automated tests are specified in `backend/TEST_PLAN.md` but not yet implemented.
- OTP step-up for ADMIN creation not implemented (confirmation + audit log only). Customer 401 does not force a router redirect (auth state resets).
- Stale `webapp/`, `scratch/`, `webapp_react_archive/` trees: do not deploy from them; decision pending in `STALE_ARTIFACTS.md`.
