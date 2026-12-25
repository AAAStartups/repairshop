# Fixilex Security Release Checklist

Created 25 Dec 2026 from the security audit (findings #22-#25, #32 config
parts fixed in code/config; this file covers everything that needs a human,
a deployed-environment fact, or a real device). **Do not launch publicly
until every "launch-blocking" box is checked.** Never write secret values
in this file - names and yes/no only.

## 1. Production environment flags (verify in the deployed Worker/host)

Check presence/value-shape only; never paste values into chat or docs.

- [ ] `NODE_ENV` is effectively `production` in the deployed runtime
      (verify what the Worker actually sees, not just what wrangler.toml
      declares - audit #4).
- [ ] `JWT_SECRET` is set, at least 32 random characters, unique to
      production, and stored only in the host's secret store.
- [ ] Staff direct-login endpoint + client wiring deleted in code
      (25 Dec 2026, audit #1); remove dead `DISABLE_DIRECT_STAFF_LOGIN` /
      `ALLOW_DEV_OTP_FALLBACK` / `ALLOW_LOCALHOST_CORS` flags if present.
- [ ] `ALLOW_DEV_OTP` unset/false in production (optional
      `DISABLE_DEV_OTP=true`); dev OTP is triple-gated in code and never
      honoured in production (audit #2).
- [ ] OTP provider vars are present and working in production (WhatsApp /
      MSG91 provider variables, sender/template IDs as applicable;
      `DISABLE_WHATSAPP_OTP` unset/false unless intentionally off). Send a
      real OTP to your own number on each portal and confirm delivery.
- [ ] `TRUST_PROXY_HEADERS` (or equivalent) is only enabled if the backend
      is exclusively behind a trusted proxy/Cloudflare that sets those
      headers; otherwise off (audit #13).
- [ ] `CORS_ORIGINS` contains only the real production web origins - no
      localhost, no wildcard preview subdomains bound to the prod DB
      (audit #21).
- [ ] Storage is private by default: `CLOUDINARY_PRIVATE_UPLOADS=true`
      and/or `SUPABASE_PRIVATE_BUCKET=true` as applicable; confirm the
      live bucket/folder is not publicly listable and device photos are
      not reachable by guessing a URL (audit #16).
- [ ] Database connection strings point at the production DB only from
      production; no dev/preview deployment shares the production DB.

## 2. Database / account checks

- [ ] Audit the production `User` table: list every ADMIN and TECHNICIAN
      account; delete/demote any seeded or unrecognised staff account
      (audit #3). Confirm the seed was never run against production, or
      clean up if it was.
- [ ] Every TECHNICIAN user has a matching Technician row, and vice versa
      (audit #6 fail-open).
- [ ] Rotate staff sessions: bump `tokenVersion` for all staff accounts
      (forces re-login) if direct-login or dev OTP was ever reachable in
      production.
- [ ] Confirm the number shown anywhere as a support/login hint is a
      business number, not a personal staff login identity (audit #7).
- [ ] Support-number confirmation: the customer-facing support number in
      the apps/store listing is correct, monitored, and not a staff login
      credential.

## 3. Signing / Play Store

- [ ] Create the upload keystore yourself; store it OUTSIDE the repo and
      OUTSIDE OneDrive (see `android/key.properties.example` in each app).
- [ ] Back the keystore up offline (encrypted USB, kept separately) and
      put its passwords in a password manager.
- [ ] Enrol in Play App Signing for in.fixilex.app (and staff apps if they
      go on Play). Decide: one shared upload key vs separate keys per app;
      record the decision in the password manager.
- [ ] Create `android/key.properties` in each app from the example
      (forward slashes in `storeFile`). Release builds FAIL without it by
      design - that is audit #22 fixed, not a bug.
- [ ] `.gitignore` security additions were merged 25 Dec 2026. Still run
      `git status` before committing and confirm no
      key.properties/.env/*.jks/*.apk is staged or tracked, then delete
      GITIGNORE_ADDITIONS.txt. Decide the `google-services.json` question
      (intentionally not ignored; none present in repo at merge time).
- [ ] R8 is now on for release (minify + shrink resources, audit #32).
      Smoke-test a signed release build on a real device before upload:
      login/OTP, booking, pickup location, photo upload, tracking,
      staff queue + stage advance, admin orders. Keep each version's
      `mapping.txt` for crash de-obfuscation. Consider Dart obfuscation:
      `flutter build appbundle --obfuscate --split-debug-info=<dir outside repo>`
      and archive the debug-info dir per version.
- [ ] Play Data Safety form: declare precise + approximate location
      (customer app, pickup address), photos (device images), phone
      number, and any analytics/crash data actually collected. Declare
      whether location is shared with third parties (e.g. reverse-geocoding
      provider) - audit #28/#32.
- [ ] Confirm final merged Android manifest permissions (plugins can add
      permissions) match the Data Safety declaration.

## 4. CI / supply chain

- [ ] Confirm `.github/workflows/flutter_ci.yml` is committed and the
      workflow actually runs on push/PR; keep `ci/flutter_ci.yml` in sync
      or delete the copy.
- [ ] Branch protection on `main`: require CI checks + review before merge.
- [ ] First CI run: the `npm audit --omit=dev --audit-level=high` step is
      blocking and may fail on existing vulnerabilities. Triage/upgrade;
      do not silence it. Same for the secret-scan / direct-login
      regression guard.
- [ ] Dependency upgrade pass (authorised): `cd backend && npm audit`,
      `flutter pub outdated` in all three apps; upgrade 2024-era majors
      deliberately, re-run analyze/test after each.
- [ ] Optional: move wrangler into `backend/package.json` +
      `package-lock.json` (exact version; command is in the CI file
      header), and pin GitHub Actions to verified commit SHAs.

## 5. Tests / re-audit

- [ ] Backend tests exist and run in CI (`npm test`): auth negative cases
      (direct-login gone, dev OTP rejected in prod mode, staff enumeration
      uniform), technician scoping, upload auth, booking ownership.
- [ ] `flutter pub get && flutter analyze && flutter test` pass in all
      three apps; `cd backend && npm ci && npm run build` passes.
- [ ] Re-audit after the critical/high fixes, with production env facts
      (section 1) supplied as yes/no answers.
- [ ] Decide the stale artifacts in `STALE_ARTIFACTS.md` (webapp/, scratch/,
      webapp_react_archive/) - do not deploy from them meanwhile.

## 6. Local build sanity (Akash, on the laptop)

- [ ] Debug build still runs without key.properties:
      `flutter run` (customer) - must work.
- [ ] Release build without key.properties fails with the clear
      "release signing is not configured" message - expected.
- [ ] Release build with key.properties + keystore succeeds and the APK/
      AAB is signed with the upload key (not the debug key).
