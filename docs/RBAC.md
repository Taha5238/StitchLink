# Roles and Permissions

Two layers:

1. **Account type** guards app endpoints (a customer token cannot call tailor, rider or admin routes).
   Resource ownership is then checked per object; foreign objects answer `404`.
2. **Admin permissions** `<module>:read|write`, grouped into roles.

Modules: dashboard, users, customers, tailors, riders, orders, assignments, operations, deadlines, finance,
reports, ai, catalog, settings, notifications, support, security.

| System role | Access |
|---|---|
| Super Admin | everything (cannot be edited; last active one cannot be removed) |
| Operations Manager | write orders, assignments, operations, deadlines; read people, reports, catalogue |
| Support Admin | write customers, support; read orders, tailors, riders, operations |
| Finance Admin | write finance; read orders, reports |
| Viewer | read everything except security |

Custom roles are created at `/admin/roles`. An admin can never grant a permission they do not hold, change
their own roles, or change their own status. Pricing and payment settings need `settings:write` **and**
`finance:write`. Source: `backend/app/core/permissions.py`.

## Privacy boundaries
- Body and try-on photos: owner only (not even staff).
- Verification documents: owner and staff with `tailors:read` / `riders:read`.
- Order images: the order's customer, its tailor, the rider currently on the job, staff with `orders:read`.
- Tailors see addresses and phone numbers only after accepting; riders see phone numbers only after accepting.
- Viewing CNICs, bank accounts or customer measurements as staff is audit logged.
