# RESQ administrator setup

An administrator is a separate staff account. Patients and drivers register normally; they cannot choose the admin role. The existing iOS app opens its admin dashboard automatically after staff sign in.

## Create an account

Use a trusted interactive terminal with access to the backend's intended MongoDB database:

```sh
cd backend
npm ci
npm run admin:create
```

The command reads `MONGODB_URI` from `backend/.env` (or the existing environment, which takes precedence). Verify the target environment before running it. It prompts for a name, a unique staff email, optional phone number, and a password plus confirmation. Password input is hidden and must be at least 12 characters, up to bcrypt's 72-byte limit. No passwords are accepted as command-line arguments or printed in the result.

After confirming the email, the command creates a new account with a bcrypt password hash. It refuses an email already used by an admin, patient, or driver and never updates an existing account. There are no default admin credentials. Run it again with a different staff email if you need another administrator.

## Sign in and operate

1. Deploy the updated backend, including `GET /api/admin/me`, before releasing this iOS build.
2. Open the normal RESQ login screen and enter the credentials you chose. The app verifies the admin account with the server when the dashboard opens and when the app returns to the foreground.
3. Use **Providers** to review drivers and approve their submitted facility rates; use **Pricing** for regional policies, **Overview** for booking counts, and **Disputes** for fare complaints.
4. Drivers need both an approved verification status and an approved rate card before they can go online.

Administrator creation is available only through the server-side command. The previous `POST /api/auth/register/admin` shared-secret endpoint is removed, and `ADMIN_REGISTRATION_SECRET` is no longer used. Remove that setting from your deployment configuration. Existing admin credentials still work.

All `/api/admin` routes require a valid JWT and a currently active admin database record. Disabling the record's `active` flag in MongoDB rejects future sign-ins, HTTP requests, and new socket connections even if a token has not expired. Patient/driver tokens cannot access these routes. Keep server/database access limited to trusted operators.

## Verify locally

```sh
npm run check
npm test
npm run admin:create -- --help
```

The automated admin tests use isolated mocked accounts and a local HTTP server. They do not connect to the configured database or create real accounts. Before rollout, use a staging database to create an admin and confirm sign-in, a driver approval, rate approval, and sign-out in the app.
