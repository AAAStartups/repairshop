# Changelog

All notable changes to Fixilex. Dates are IST.

## 2026-12-25 — Fixilex rebrand + security hardening

### Rebrand / launch prep
- Customer-facing brand changed from QuickFix/KaptonLab to **Fixilex** across all three apps (labels, titles, wordmark, permission text, support/warranty copy, docs). Live API domain intentionally unchanged until `fixilex.com`/`fixilex.in` are bought.
- Android application IDs set to `in.fixilex.app`, `in.fixilex.technician`, `in.fixilex.admin`.
- JWT moved to `flutter_secure_storage` in all three apps, with one-time legacy plaintext-token migration then deletion.
- Release signing is **fail-closed** in all three apps: release builds fail until `android/key.properties` + an upload keystore (stored outside repo/OneDrive) exist. `key.properties.example` added per app. R8 minify/shrink enabled for release.
- CI installed at `.github/workflows/flutter_ci.yml` (analyze/test/web for 3 apps; backend install/audit/build; secret scan; no APK artifacts).
- `.gitignore` merged with security additions (secrets, keystores, `.env`, build output, `node_modules`, stale trees).
- Documentation: README rewritten, `SECURITY.md` and this changelog added, `DEPLOYMENT.md`/`FIXILEX_LAUNCH_STATUS.md`/`SECURITY_RELEASE_CHECKLIST.md` updated.

### Security audit fixes (2 critical, 5 high, 16 medium, 8 low/info)
Full audit + per-finding fix report kept with project records; summary:

- **Critical:** staff direct-login endpoint deleted server-side; technician/admin apps are OTP-only; login hint number removed; uniform auth responses (no staff enumeration). Dev OTP triple-gated (explicit dev/test env + opt-in flag); production OTP issuance fails closed without a real WhatsApp/MSG91 provider.
- **High:** seed is catalog-only (no hardcoded staff accounts, no re-promotion; stale compiled seed removed); `JWT_SECRET` has no fallback and must be ≥32 chars or the API refuses; Worker passes `NODE_ENV` (defaults production); photo upload requires login with quota, ownership, private-by-default delivery, delete/re-sign endpoints; technician access fails closed (403 without a Technician row).
- **Medium:** masked unassigned-job queue + atomic claim; stage advance requires assignment plus seal/checklist evidence; marking PAID requires amount/method/customer confirmation; portal role ceiling + 7-day staff tokens; `AuditLog` for admin/claim/advance/booking/storage actions with admin-creation confirmation, revoke endpoint and last-admin guards; global + fail-closed rate limiting with proxy-IP trust gated on `TRUST_PROXY_HEADERS`; atomic OTP attempt/issuance handling; booking image-URL allowlist; server-issued warranty (client-fabricated certificate and fake QR payment removed); booking active-cap, idempotency and service-area validation; race-proof conditional state updates; generic error responses; exact-allowlist CORS; stale pre-rebrand staff APK build trees removed.
- **Low:** idempotent-only request retry; logout/401 clears stored PII; GPS coordinates rounded before third-party reverse-geocoding with UI disclosure; debug-log PII removal in swept files; catalog/health/body-size caps; uniform tracking 404; higher-entropy booking numbers; HMAC-hashed OTPs; Indian-mobile OTP restriction.

### Schema (additive — migration required before backend deploy)
`Booking.clientRequestId` (unique with `userId`), `paymentAmount`, `paymentConfirmedAt`, `completedAt`, `lastActorId/Role`; `OrderTimelineEvent.actorId/actorRole/metadata`; new `Upload` and `AuditLog` tables; indexes. See `DEPLOYMENT.md` for migrate-then-deploy order.

### Known limitations / still pending
- No builds/tests were run during the fix run (no shell on the editing connection) — run `flutter pub get/analyze/test` ×3 and backend `npm install`, `npx prisma generate`, `npm run build` before deploy.
- Production env flags, prod DB staff audit/session rotation, DB migration, keystore creation, domain purchase: owner actions in `SECURITY_RELEASE_CHECKLIST.md`.
- EXIF stripping on live storage, dependency CVE/upgrade pass, backend test implementation, stale `webapp/`/`scratch/`/`webapp_react_archive/` decision: pending (see `SECURITY.md`).
