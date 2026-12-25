# Fixilex Launch Status - 25 Dec 2026

Fix runs completed 25 Dec 2026 (second run after laptop reconnected). No builds/tests were run: the Muse laptop connection has no shell/program runner, so flutter analyze/test/build and npm test still need running on this laptop. Backup: C:\Users\admin\OneDrive\Documents\repireshop-backup-2026-12-25

## Verified done
- Android labels: Fixilex / Fixilex Technician / Fixilex Admin (re-read, confirmed)
- Flutter titles in all 3 main.dart: Fixilex / Fixilex Technician / Fixilex Admin (re-read, confirmed)
- Application IDs: in.fixilex.app / in.fixilex.technician / in.fixilex.admin (re-read, confirmed; namespace/Kotlin package intentionally internal)
- Release signing config in all 3 android/app/build.gradle.kts loads android/key.properties, debug only as commented local fallback (re-read, confirmed)
- key.properties.example created in android/, technician_app/android/, admin_app/android/ (placeholders only; was missing in all three)
- Customer JWT in flutter_secure_storage ^9.2.2 with legacy migration + delete on sign-out (pubspec + auth_repository.dart + api_client.dart re-read, confirmed)
- Technician + Admin JWT migrated to flutter_secure_storage ^9.2.2 same pattern: pubspec, api_client (secure read, legacy fallback, 401 delete), auth controller (restore migration, direct-login + OTP write, logout delete). Fallback names KaptonLab Technician/Admin -> Fixilex.
- Old-brand sweep, fully read to EOF: home_screen.dart (1747 lines, no customer-facing hits; avatar fallback 'K' -> 'F'), repair_tracking_screen.dart (1207 lines, 4 fixed: KaptonLab guarantee, KaptonLab Express Unit, QuickFix Diamond Warranty x2), profile_screen.dart (926 lines, 4 fixed), support_screen.dart (370 lines, 6 fixed incl. WhatsApp greeting), warranty_certificate_screen.dart (477 lines, 6 fixed incl. KL-WAR- -> FX-WAR- serial prefix, KAPTONLAB SEAL -> FIXILEX SEAL)
- GITIGNORE_ADDITIONS.txt merged into root .gitignore on 25 Dec 2026 (secrets/keystores/.env/build/node_modules/stale trees); additions file kept only as a record and can be deleted once git status is verified clean of secrets
- backend/TEST_PLAN.md created - concrete auth/catalog/booking/admin/technician/upload test cases; no test framework added (none existed)
- Junk trashed to Recycle Bin (recoverable, verified gone): repireshop/build, backend/dist, backend/node_modules. Regenerate with flutter pub get / npm install / npm run build.
- Branding in README/DESIGN/plan/DEPLOYMENT/pubspec descriptions/backend package.json -> Fixilex (previous run). Live API domain intentionally unchanged until fixilex domains are bought.
- Versions left at 1.0.0+1 in all three apps.

## Still remaining / needs Akash
1. Run on laptop: flutter pub get, flutter analyze, flutter test in customer, technician_app, admin_app. Fix any compile errors first - secure-storage changes are untested by build.
2. Backend: npm install, npm run build; choose test runner (see backend/TEST_PLAN.md), implement tests, confirm CI actually runs.
3. Buy fixilex.com + fixilex.in; only then move API base URL/DNS and support email. Confirm support toll-free/WhatsApp numbers in support_screen.dart are real Fixilex lines.
4. Create upload keystore + android/key.properties yourself from key.properties.example; back up offline + password manager. Passwords never in chat/Git. Merge GITIGNORE_ADDITIONS.txt into .gitignore and verify git status shows no key.properties/.env/keystore.
5. Payment decision: zero-advance cash/UPI pilot vs Razorpay. No gateway in code yet.
6. Internal package rename quickfix -> fixilex (imports in ~55 files) via IDE refactor + flutter analyze. Logo artwork still old K mark - new Fixilex icon/logo needed. Class names KaptonLogoMark/KaptonWordmark and qf* identifiers remain internal only.
7. Archive decision: scratch/, webapp/, webapp_react_archive/ left untouched.
8. Backend-supplied strings (timeline descriptions, technician vehicle, member names) could still carry old brand at runtime - check seed/backend data. Warranty serials now FX-WAR- in app; align backend/support records if they reference KL-WAR-.
9. Play Store: privacy policy, terms/refund/warranty pages, listing, data safety form, closed testing.

## E2E tick-box script (real phones, after builds pass)
- [ ] Fresh install customer app, label/icon/title say Fixilex
- [ ] OTP login real number, kill/reopen app, session persists (secure storage)
- [ ] Brand -> model -> repair, price correct, photo, GPS address, slot, booking created
- [ ] Admin login, sees booking, assigns technician; kill/reopen admin, session persists
- [ ] Technician login, sees job, updates every stage; kill/reopen, session persists
- [ ] Customer tracking updates each stage; cancel + reschedule work
- [ ] Warranty certificate shows Fixilex + FX-WAR- serial; support contact works
- [ ] Payment marking/reconciliation in admin
- [ ] Bad cases: wrong OTP, offline mid-booking, double-tap Book, expired token, logout then reopen (all 3 apps)
- [ ] Old installed build upgraded: existing login migrates token to secure storage without forcing re-login (all 3 apps)

## Security fix run - 25 Dec 2026 (audit: 2 critical, 5 high, 16 medium, 8 low/info)
Backup before edits: C:\Users\admin\OneDrive\Documents\repireshop-backup-security-2026-12-25
No builds/tests ran (no shell on laptop connection); every edit verified by re-read. Full per-finding report is in Muse workspace: goals/mobile-repair-app-name-and-company-registration/files/fixilex-security-fixes-2026-12-25.md. In-folder: SECURITY_RELEASE_CHECKLIST.md, STALE_ARTIFACTS.md, updated DEPLOYMENT.md + GITIGNORE_ADDITIONS.txt.

### Fixed in code
- CRITICAL: staff direct-login endpoint deleted server-side; staff apps OTP-only; hint number removed; uniform staff auth responses. Dev OTP triple-gated (explicit dev/test env + ALLOW_DEV_OTP=true + not disabled); OTP issuance fails closed in prod without WhatsApp/MSG91 provider.
- HIGH: seed catalog-only (no hardcoded staff, no re-promotion, stale prisma/seed.js trashed); JWT secret no fallback, >=32 chars or API refuses; Worker passes NODE_ENV (defaults production); upload requires auth + quota + ownership + private-by-default + delete/re-sign endpoints; technician fail-closed (403 without Technician row).
- MEDIUM: masked unassigned queue + atomic claim; advance requires assignment + seal/checklist evidence + PAID payment amount/method/customer confirmation; portal role ceiling + 7-day staff tokens; AuditLog model + admin confirm/revoke/last-admin guards; global + fail-closed auth rate limiting, proxy-IP trust gated on TRUST_PROXY_HEADERS; atomic OTP attempts, serializable issuance; deviceImages allowlist; server-issued warranty endpoint + honest client UI, fake QR payment removed; booking cap/idempotency/slot/service-area/load-aware assignment; conditional state updates (no resurrecting cancelled); generic errors + requestId; exact-only CORS; fail-closed release signing x3 (release builds FAIL until keystore exists - intended); keystore guidance outside OneDrive; stale staff build trees trashed; CI installed at .github/workflows/flutter_ci.yml (no APK artifacts, audit + secret-scan + direct-login regression guard); R8/shrink on release x3.
- LOW: legacy plaintext JWT one-time migration then delete x3; retry only idempotent; logout/401 clears PII prefs; GPS rounded before third-party geocode + disclosure; debugPrint PII/query removal in swept files; catalog caps; uniform track 404; booking-number entropy 40-bit; HMAC OTP hash; Indian-mobile OTP restriction.

### Needs Akash before deploy/pilot (exact steps in SECURITY_RELEASE_CHECKLIST.md + DEPLOYMENT.md)
1. Build check: flutter pub get/analyze/test x3 apps; backend npm install, npx prisma generate, npm run build. Fix compile errors if any - changes are build-untested.
2. DB migration (additive schema: AuditLog, Upload, booking payment/idempotency/actor fields): back up prod DB, npx prisma migrate dev --name security_hardening_2026_12_25 locally, commit migrations, npx prisma migrate deploy in prod, then deploy backend.
3. Prod env (names only): NODE_ENV=production, JWT_SECRET >=32 random chars, TRUST_PROXY_HEADERS=true ONLY behind Cloudflare/Worker, real OTP provider vars (WhatsApp or MSG91), ALLOW_DEV_OTP unset/false in prod, CORS_ORIGINS exact list, storage private bucket/flags, SUPABASE_URL if using Supabase. Dead flags to remove: ALLOW_DEV_OTP_FALLBACK, DISABLE_DIRECT_STAFF_LOGIN, ALLOW_LOCALHOST_CORS.
4. Prod DB audit: remove/demote any seeded staff accounts, bump staff tokenVersion, confirm every TECHNICIAN user has an active Technician row.
5. Keystore outside OneDrive + key.properties x3 (or shared upload key decision), Play App Signing, decide google-services.json tracking. (.gitignore security additions merged 25 Dec 2026.)
6. First CI run triage (npm audit high may go red), branch protection, SHA-pin actions with verified SHAs, R8 signed-release device smoke test, dependency upgrade pass + authorised CVE check, backend tests implementation, stale webapp/scratch/archive decision, EXIF-strip verification on live Cloudinary/Supabase, re-audit after deploy.
