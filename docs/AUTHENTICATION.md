# Authentication

## Accounts
One account per `(phone or email, account_type)`. Types: `customer`, `tailor`, `rider`, `admin`.
Admins cannot self-register; the first Super Admin is created by `scripts/seed.py`.

| Step | Endpoint |
|---|---|
| Register | `POST /auth/register` → sends a one-time code |
| Verify contact | `POST /auth/verify` → tokens |
| Login | `POST /auth/login` → tokens, or a 2FA challenge |
| Complete 2FA | `POST /auth/login/2fa` |
| Google | `POST /auth/google` (needs `GOOGLE_CLIENT_IDS`) |
| Refresh | `POST /auth/refresh` |
| Forgot / reset | `POST /auth/forgot-password`, `POST /auth/reset-password` |
| Sessions | `GET/DELETE /auth/sessions`, `POST /auth/logout`, `/logout-all` |
| 2FA setup | `POST /auth/2fa/setup`, `/2fa/confirm/{method}` (authenticator, SMS, email) |

## Rules
- Passwords: Argon2id; at least 8 characters with upper, lower and a number.
- Codes: 6 digits (riders 4, per the design), 5 minutes, 5 attempts, 30 s resend cooldown, hashed at rest.
- Access token: JWT, 15 minutes, bound to a session row — logout, suspension and password reset apply at once.
- Refresh token: random, stored hashed, rotated on every use. Reusing a rotated token revokes the session.
- Lockout: 5 failures → 15 minutes (admin configurable). Per-IP and per-identifier rate limits.
- Admin extras: IP allow-list, idle session timeout, mandatory 2FA switch.
- Unknown accounts get the same response as wrong passwords / forgot-password requests.
- Deactivation is reversible by signing in; deletion anonymises personal data and keeps financial records.

## Client notes
Store tokens in `flutter_secure_storage`. On `401 token_expired` refresh once; on any other 401 sign out and
show the *Session Expired* screen.
