# Fixilex Backend Test Plan

Created 25 Dec 2026. No test runner exists in backend dependencies yet (no jest/vitest/supertest), so no framework was added blindly. Pick one runner, add it deliberately, then implement the cases below.

## Recommended setup (choose one)

Option A - Vitest + Supertest (light, TS-friendly):
```
cd backend
npm install -D vitest supertest @types/supertest
```
Add to package.json scripts: "test": "vitest run", "test:watch": "vitest"
Tests live in backend/tests/*.test.ts. Run: npm test

Option B - Jest + ts-jest + Supertest:
```
cd backend
npm install -D jest ts-jest @types/jest supertest @types/supertest
```
Add to package.json scripts: "test": "jest"
Run: npm test

Use a separate test database (DATABASE_URL pointing at a throwaway Postgres/Neon branch). Never run tests against production data. Mock OTP provider (WhatsApp/MSG91/Twilio), Cloudinary and any payment provider - tests must not send real messages or charge anyone.

## Test cases - Auth / OTP
- [ ] POST send-otp with valid 10-digit number returns success, creates hashed OTP record, does not return OTP in response
- [ ] send-otp with invalid/short number returns 400
- [ ] send-otp rate limit: repeated requests within window return 429
- [ ] verify-otp with correct code returns JWT + user; OTP cannot be reused
- [ ] verify-otp with wrong/expired code returns 400/401, no token
- [ ] GET /auth/me with valid JWT returns user; without token 401; with tampered/expired token 401
- [ ] Staff direct-login: registered TECHNICIAN/ADMIN number succeeds for correct portal; CUSTOMER number rejected 403; technician number rejected on ADMIN portal
- [ ] Staff send-otp/verify-otp mirror the above role checks
- [ ] Logout invalidates/accepts gracefully with and without token

## Test cases - Catalog
- [ ] Brands list returns seeded brands, sorted as app expects
- [ ] Models for a brand return only that brand's models
- [ ] Repair services/prices for a model return price, duration, warranty fields the app renders
- [ ] Unknown brand/model id returns 404, not 500

## Test cases - Booking
- [ ] Create booking as authenticated customer with valid brand/model/repair/address/slot returns booking id + initial stage
- [ ] Create booking without auth returns 401
- [ ] Create booking with missing/invalid fields returns 400 with message, creates nothing
- [ ] Price stored on booking matches catalog price at booking time (later catalog change does not alter old booking)
- [ ] Customer can list only own bookings; cannot read another customer's booking (403/404)
- [ ] Cancel own upcoming booking succeeds and stage/timeline updates; cancelling completed booking rejected
- [ ] Reschedule own booking to a valid future slot succeeds; past slot rejected
- [ ] Duplicate submit / double-tap does not create two identical bookings (idempotency or guard - if not implemented, this test should fail and drive the fix)

## Test cases - Admin / Technician flow
- [ ] Admin lists all bookings; customer token cannot access admin routes (403)
- [ ] Admin assigns technician to booking; technician then sees it in dispatch list
- [ ] Unassigned/other technician cannot update a job not assigned to them (403)
- [ ] Technician advances repair stages in order; timeline event recorded each step; customer tracking reflects latest stage
- [ ] Skipping/backwards stage transition is rejected or explicitly allowed per business rule (document the rule)
- [ ] Admin marks payment received (method + amount); booking payment status updates; daily totals reconcile
- [ ] Warranty certificate data for completed booking contains correct device, repair, date, warranty period

## Test cases - Uploads / misc
- [ ] Problem-photo upload accepts image, returns URL; rejects oversized/non-image file
- [ ] CORS: allowed origin succeeds, random origin blocked
- [ ] Health/root endpoint responds; unknown route returns JSON 404, not HTML stack trace
- [ ] Error responses never leak stack traces, SQL, or secret values

## Commands once runner is installed
```
cd backend
npm install
npm run build
npm test
```
Flutter side (each app folder): flutter pub get && flutter analyze && flutter test

## CI
Wire the chosen runner into ci/flutter_ci.yml (or GitHub Actions) so backend tests + typecheck fail the build on error. A CI file that never runs is not CI - confirm a green run on the remote.

## Security regression tests (25 Dec 2026 audit fixes)

Seed / deployment:
- [ ] Running the seed creates zero User/Technician rows; catalog rows only
- [ ] Bootstrap admin: works with BOOTSTRAP_ADMIN_PHONE/NAME in dev; in NODE_ENV=production without ALLOW_PRODUCTION_BOOTSTRAP_ADMIN=true it refuses; re-running never re-promotes a demoted account
- [ ] Catalog seed with SEED_DEACTIVATE_MISSING unset does not deactivate existing brands/models

Uploads / storage:
- [ ] POST /api/storage/upload without a token returns 401; with a customer token succeeds and returns id/uploadId + private_signed visibility
- [ ] 21st upload by the same user in one UTC day returns 429; another user is unaffected
- [ ] Oversized (>5 MB), non-image, and magic-byte-spoofed files are rejected; upstream provider errors return a generic 502 with no provider body
- [ ] DELETE /api/storage/:id as owner succeeds; as another customer returns 404; as admin succeeds
- [ ] GET /api/storage/:id/url as owner returns a fresh signed URL; as another customer returns 404
- [ ] Uploaded photo URL is not publicly fetchable without its signature (verify per provider); EXIF/GPS absent from delivered Cloudinary image (strip-profile transformation accepted by the account)

Technician queue / claim / advance:
- [ ] TECHNICIAN token whose phone has no Technician row gets 403 on queue, track, claim, and advance-stage
- [ ] Unassigned job in technician queue has customerName/customerPhone/address/latitude/longitude/problemNotes null and deviceImages empty; city/area, device, services, slot present
- [ ] POST /api/orders/:id/claim on unassigned job succeeds once; second claim (same or another technician) returns 409; concurrent claims produce exactly one winner
- [ ] Advance on unassigned job returns 409 (claim first); advance on another technician's job returns 403
- [ ] PICKUP_INSPECTION without checklist returns 400; DEVICE_SEALED without sealId/sealCode returns 400; DELIVERED_AND_VERIFIED without checklist returns 400
- [ ] Final stage without paymentAmount/paymentMethod/customerConfirmed=true returns 400; technician paying an amount different from amount due returns 400; exact amount succeeds, sets PAID + payment fields, increments totalJobs exactly once even on retry/double-submit
- [ ] Cancel racing advance: exactly one wins, the loser gets 409, cancelled booking never resurrects
- [ ] Timeline rows record actorId/actorRole and evidence metadata per transition

Booking:
- [ ] Same Idempotency-Key (or clientRequestId) submitted twice returns 201 then 200 with the same booking id; only one booking exists
- [ ] 4th active booking for one user returns 409; after cancelling one, booking succeeds again
- [ ] Past date, date >30 days out, malformed timeSlot, non-service-area city, and non-6-digit PIN return 400
- [ ] deviceImages with an arbitrary HTTPS URL returns 400; storage-issued URL and owned deviceImageUploadIds succeed; another user's upload id returns 400; >5 images returns 400
- [ ] New bookings distribute across active technicians by least active jobs; with no active technician the booking stays unassigned and claimable
- [ ] Booking create/list/track responses contain no technician phone number

Track / warranty:
- [ ] Track for nonexistent id and for another customer's booking both return identical 404 bodies; repeated track calls hit 429
- [ ] Track before completion+payment has no warrantyCertificate key
- [ ] GET /api/orders/:id/warranty before completion+payment returns 409; after PAID returns serial/bookingNumber/issuedAt/expiresAt/deviceLabel for owner and admin, 404 for other customers, and the serial is stable across calls

Admin:
- [ ] Creating/promoting ADMIN without confirmAdminCreation=true returns 400; with it succeeds and writes an AuditLog row; role change revokes the target's old token
- [ ] PATCH /api/admin/users/:id/revoke demotes to CUSTOMER, old token stops working, Technician row deactivated; revoking/demoting/deactivating the last admin returns 409
- [ ] Assigning an inactive technician returns 400; assigning a cancelled/completed order returns 409
- [ ] Status jumps (skip/backward/from CANCELLED/from PAYMENT_COMPLETED) return 409; one-step forward succeeds
- [ ] advancePaid or paymentAmount above totalAmount returns 400; admin payment completion without amount/method/customerConfirmed returns 400; with evidence succeeds and is audited
- [ ] Admin bulk lists respect limit (max 100) and offset; catalog search q over 80 chars returns 400; catalog lists cap at 100
- [ ] AuditLog rows exist for technician create/promote, revoke, assign, status/payment change, catalog writes, claim, and advance; no phone numbers or secrets in metadata
- [ ] Route error responses are generic (no error.message, SQL, or upstream bodies) while Zod validation messages still return 400 details
