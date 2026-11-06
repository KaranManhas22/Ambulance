# Pricing, provider, and fare rollout

The backend is now authoritative for quotes, policy versions, provider rates, booking fare snapshots, invoices, and disputes. All monetary values are integer paise. The iOS patient and driver flows consume these APIs; do not release the updated app before deploying the matching backend.

## Safe deployment order

1. Back up MongoDB and deploy the backend code.
2. Set a random `JWT_SECRET` of at least 32 characters in the server environment.
3. From `backend`, run `npm run seed:pricing` to install the versioned Jalandhar/Punjab BLS, ALS, ICU, and Neonatal policies.
4. Run `npm run migrate:drivers` for a read-only count, review it, then run `npm run migrate:drivers:apply`. Migrated drivers are deliberately offline and `pending_verification`.
5. From a trusted terminal in `backend`, run `npm run admin:create` against the intended database. It prompts for the administrator's name, email, optional phone, and a hidden password. See [ADMIN_SETUP.md](backend/ADMIN_SETUP.md). The old `/api/auth/register/admin` route has been removed; remove any obsolete `ADMIN_REGISTRATION_SECRET` environment setting.
6. In the admin app, verify each provider and facility, then approve a submitted rate card. A driver cannot go online without both approvals.
7. Smoke-test a patient quote, booking acceptance, facility start/stop, fare finalization, invoice, and dispute before releasing the iOS build.

Going online now requires a current iOS location. Dispatch selects approved, online providers with fresh locations, matching verified facilities, no active trip, and a pickup inside their service radius. Requests are ranked by approximate arrival time and offered in groups of five, expanding twice at 30-second intervals.

## Core API surface

- `GET /api/pricing/policy`
- `POST /api/fares/quote`
- `POST /api/bookings` (one-time, unexpired quote required)
- `GET|PUT /api/driver/rate-card`
- `PUT /api/driver/availability`
- `POST /api/bookings/:bookingId/facilities/start|stop`
- `POST /api/bookings/:bookingId/fare/finalize`
- `GET /api/bookings/:bookingId/invoice`
- `POST /api/bookings/:bookingId/disputes`
- `/api/admin/pricing-policies`, `/api/admin/rate-cards`, `/api/admin/drivers`, and `/api/admin/fare-disputes`

Payment methods currently supported by invoices are `cash`, `upi_direct`, `unpaid`, `waived`, and `subsidized`. No payment gateway is implied by these states.

## Important operational rules

- Medical transport requires the patient client to explicitly send `emergency: false` and is seeded only for BLS.
- Quote ownership, expiry, and one-time use are enforced server-side.
- Provider rates are approved only for verified facilities and cannot exceed the active policy maximum.
- Accepted bookings retain their policy version and locked provider rates even after an admin publishes a newer policy.
- Never approve migrated drivers automatically. Their documents, equipment evidence, staff details, insurance, and facility availability need human review.
- JWTs are migrated from UserDefaults into the device Keychain. Authentication, quote creation, and general API traffic are rate-limited.
- Pricing changes, verification decisions, rate-card decisions, availability changes, facility use, and fare finalization create audit records.
