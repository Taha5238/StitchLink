"""Admin permission catalogue. Codes are `<module>:<read|write>`."""

MODULES: dict[str, str] = {
    "dashboard": "Dashboard and global search",
    "users": "Admin users and roles",
    "customers": "Customer management",
    "tailors": "Tailor management",
    "riders": "Rider management",
    "orders": "Order management",
    "assignments": "Assignments",
    "operations": "Pickup and delivery",
    "deadlines": "Deadline and SLA",
    "finance": "Payments, commissions, payouts",
    "reports": "Reports and analytics",
    "ai": "AI monitoring and configuration",
    "catalog": "Services and pricing",
    "settings": "Platform settings",
    "notifications": "Notifications and campaigns",
    "support": "Support tickets and content",
    "security": "Audit logs, sessions, API keys, backups",
}

ALL_PERMISSIONS = [f"{m}:{a}" for m in MODULES for a in ("read", "write")]
SUPER_ADMIN = "Super Admin"


def _grant(write: tuple[str, ...], read: tuple[str, ...] = ()) -> list[str]:
    codes = [f"{m}:{a}" for m in write for a in ("read", "write")]
    return codes + [f"{m}:read" for m in read]


SYSTEM_ROLES: dict[str, tuple[str, list[str]]] = {
    SUPER_ADMIN: ("Full system access", ALL_PERMISSIONS),
    "Operations Manager": (
        "Manage orders, assignments and operations",
        _grant(
            ("orders", "assignments", "operations", "deadlines"),
            ("dashboard", "customers", "tailors", "riders", "reports", "catalog"),
        ),
    ),
    "Support Admin": (
        "Handle customers, disputes and support",
        _grant(("customers", "support"), ("dashboard", "orders", "tailors", "riders", "operations")),
    ),
    "Finance Admin": (
        "Payments, payouts and financial reports",
        _grant(("finance",), ("dashboard", "orders", "reports")),
    ),
    "Viewer": ("Read-only access to reports and data", [f"{m}:read" for m in MODULES if m != "security"]),
}
