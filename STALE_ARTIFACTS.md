# Stale Artifacts - Do Not Deploy

Created 25 Dec 2026 (security audit #24/#32). These folders are stale or
ambiguous. **Do not deploy, upload, or share anything from them** until the
decision at the bottom is made. Nothing here was deleted - that decision is
Akash's.

## webapp/

A pre-built Flutter web bundle (main.dart.js / main.dart.wasm,
flutter_service_worker.js, index.html, vercel.json, _headers, dist/).
Last built around 4 Dec 2026 - before the Fixilex rebrand and before the
security fixes. Risks:

- Deploying it would publish an old-branding, pre-fix customer app.
- Its service worker can keep serving the stale bundle to returning
  visitors even after a newer deploy, unless cache/service-worker
  invalidation is handled.
- It is unclear which backend/API URL this bundle was built against.

## scratch/

Working scratch: catalog JSON dumps (gsmarena_raw_catalog.json,
india_curated_catalog.json), a catalog audit HTML file, brand logo images,
and small Python helper scripts. Risks:

- Confusion about which catalog JSON is authoritative (backend seed vs
  scratch dumps).
- Helper scripts and raw data should not ship or be committed as product
  code; check nothing in scratch/ contains credentials before any commit.

## webapp_react_archive/

An archived React/Vite web app (src/, public/, vite.config.ts,
package-lock.json). Risks:

- A second, abandoned web codebase that looks deployable; easy to deploy
  the wrong thing or patch the wrong codebase.
- Its dependency lockfile ages without updates; if it is ever revived,
  audit dependencies first.

## Related (already handled 25 Dec 2026)

- `technician_app/build/` and `admin_app/build/` contained stale
  pre-rebrand release APKs (~53-54 MB). Both regenerable build trees were
  moved to the Recycle Bin. There was no customer `build/` at the repo
  root at that time. Build output is regenerable - never treat a build/
  folder as a release artifact; signed releases come from a fresh build
  with the upload keystore (see SECURITY_RELEASE_CHECKLIST.md).

## Decision needed (Akash)

For each of webapp/, scratch/, webapp_react_archive/, pick one:

1. Delete (Recycle Bin) - if superseded and backed up in
   repireshop-backup-security-2026-12-25.
2. Move out of the repo to an archive folder outside OneDrive sync.
3. Keep, with a README in the folder stating what it is, when it was built,
   and that it must not be deployed.

Until then: do not deploy from these folders, do not commit new changes
into them, and do not point any hosting (Vercel/Cloudflare Pages) at them.
