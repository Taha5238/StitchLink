"""Profiles, account lifecycle (suspend, deactivate, delete, export) and admin users/roles."""

import uuid
from datetime import datetime

from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.core.database import utcnow
from app.core.errors import Conflict, Forbidden, Invalid
from app.core.permissions import ALL_PERMISSIONS, SUPER_ADMIN
from app.core.security import hash_password, new_token, verify_password
from app.modules.customers.models import Customer, CustomerAddress, customer_code_seq
from app.modules.platform import audit
from app.modules.riders.models import Rider, rider_code_seq
from app.modules.tailors.models import Tailor, tailor_code_seq
from app.modules.users.models import (
    AccountType,
    Permission,
    Role,
    User,
    UserSession,
    UserStatus,
    user_roles,
)


def create_profile(db: Session, user: User) -> None:
    """Create the app-specific row that belongs to a new account."""
    if user.account_type == AccountType.CUSTOMER:
        db.add(Customer(user_id=user.id, code=f"C-{db.scalar(select(customer_code_seq.next_value()))}"))
    elif user.account_type == AccountType.TAILOR:
        db.add(Tailor(user_id=user.id, code=f"T-{db.scalar(select(tailor_code_seq.next_value())):03d}"))
    elif user.account_type == AccountType.RIDER:
        db.add(Rider(user_id=user.id, code=f"RDR-{db.scalar(select(rider_code_seq.next_value()))}"))
    db.flush()


def _revoke_all(db: Session, user_id: uuid.UUID) -> None:
    db.execute(
        update(UserSession)
        .where(UserSession.user_id == user_id, UserSession.revoked_at.is_(None))
        .values(revoked_at=utcnow(), push_token=None)
    )


def _open_work(db: Session, user: User) -> str | None:
    """Why this account cannot be closed yet, if anything."""
    from app.modules.logistics.models import OPEN_TASK, DeliveryTask
    from app.modules.orders.models import Order, OrderStatus
    from app.modules.payments.service import wallet_balance

    closed = (OrderStatus.COMPLETED, OrderStatus.CANCELLED)
    stmt = select(func.count()).select_from(Order).where(Order.status.not_in(closed))
    if user.account_type == AccountType.CUSTOMER:
        stmt = stmt.join(Customer, Customer.id == Order.customer_id).where(Customer.user_id == user.id)
    elif user.account_type == AccountType.TAILOR:
        tailor = db.scalar(select(Tailor).where(Tailor.user_id == user.id))
        if not tailor or not tailor.workshop:
            return None
        stmt = stmt.where(Order.workshop_id == tailor.workshop.id)
    elif user.account_type == AccountType.RIDER:
        stmt = (
            select(func.count())
            .select_from(DeliveryTask)
            .join(Rider, Rider.id == DeliveryTask.rider_id)
            .where(Rider.user_id == user.id, DeliveryTask.status.in_(OPEN_TASK))
        )
    else:
        return None
    if db.scalar(stmt):
        return "Complete or cancel your active orders first."
    if user.account_type in (AccountType.TAILOR, AccountType.RIDER) and wallet_balance(db, user.id) > 0:
        return "Withdraw your remaining wallet balance first."
    return None


def _stop_receiving_work(db: Session, user: User) -> None:
    if user.account_type == AccountType.TAILOR:
        tailor = db.scalar(select(Tailor).where(Tailor.user_id == user.id))
        if tailor and tailor.workshop:
            tailor.workshop.accepting_orders = False
    elif user.account_type == AccountType.RIDER:
        rider = db.scalar(select(Rider).where(Rider.user_id == user.id))
        if rider:
            rider.is_online, rider.auto_schedule = False, False


def deactivate(db: Session, user: User, password: str | None) -> None:
    """Self service. Signing in again reactivates the account."""
    _confirm(user, password)
    if reason := _open_work(db, user):
        raise Conflict(reason, code="account_in_use")
    user.status = UserStatus.DEACTIVATED
    _stop_receiving_work(db, user)
    _revoke_all(db, user.id)
    audit.record(db, user, "deactivate", "users", "Account deactivated by owner", user)
    db.commit()


def _confirm(user: User, password: str | None) -> None:
    if user.password_hash and not verify_password(password or "", user.password_hash):
        raise Invalid("Your password is incorrect.", code="bad_password")


def delete_account(db: Session, user: User, password: str | None) -> None:
    """Anonymise personal data. Order and financial records are retained without identifiers."""
    from app.modules.files.service import purge_private_files

    _confirm(user, password)
    if user.account_type == AccountType.ADMIN:
        raise Forbidden("Admin accounts are removed by another administrator.")
    if reason := _open_work(db, user):
        raise Conflict(reason, code="account_in_use")
    _stop_receiving_work(db, user)
    _revoke_all(db, user.id)
    purge_private_files(db, user.id)
    if user.account_type == AccountType.CUSTOMER:
        customer = db.scalar(select(Customer).where(Customer.user_id == user.id))
        customer.notes = None
        db.execute(
            update(CustomerAddress)
            .where(CustomerAddress.customer_id == customer.id)
            .values(
                recipient_name="Deleted",
                phone="",
                line1="Deleted",
                landmark=None,
                instructions=None,
                latitude=None,
                longitude=None,
                is_default=False,
                deleted_at=utcnow(),
            )
        )
    if user.account_type == AccountType.RIDER:
        rider = db.scalar(select(Rider).where(Rider.user_id == user.id))
        rider.cnic_encrypted = rider.emergency_name = rider.emergency_phone = None
        rider.address, rider.latitude, rider.longitude = "", None, None
    audit.record(db, user, "delete", "users", f"{user.account_type} account deleted by owner", user)
    user.full_name = "Deleted user"
    user.email = user.phone = user.password_hash = user.google_sub = user.totp_secret_encrypted = None
    user.date_of_birth = user.gender = user.avatar_file_id = None
    user.status, user.deleted_at = UserStatus.DELETED, utcnow()
    db.commit()


def export_data(db: Session, user: User) -> dict:
    """'Download my data' (customer privacy screen)."""
    from app.modules.measurements.models import MeasurementProfile
    from app.modules.orders.models import Order
    from app.modules.support.models import SupportTicket

    data: dict = {
        "generated_at": utcnow(),
        "account": {
            "name": user.full_name,
            "email": user.email,
            "phone": user.phone,
            "gender": user.gender,
            "date_of_birth": user.date_of_birth,
            "joined": user.created_at,
        },
        "support_tickets": [
            {"code": t.code, "subject": t.subject, "status": t.status, "messages": [m.body for m in t.messages]}
            for t in db.scalars(select(SupportTicket).where(SupportTicket.user_id == user.id))
        ],
    }
    customer = db.scalar(select(Customer).where(Customer.user_id == user.id))
    if customer:
        data["addresses"] = [
            {"title": a.title, "address": a.line1, "area": a.area, "city": a.city}
            for a in db.scalars(
                select(CustomerAddress).where(
                    CustomerAddress.customer_id == customer.id, CustomerAddress.deleted_at.is_(None)
                )
            )
        ]
        data["orders"] = [
            {
                "code": o.code,
                "status": o.status,
                "total": str(o.total),
                "placed": o.created_at,
                "items": [i.title for i in o.items],
            }
            for o in db.scalars(select(Order).where(Order.customer_id == customer.id))
        ]
        data["measurements"] = [
            {
                "name": p.name,
                "versions": [
                    {"number": v.number, "values_cm": {x.field.code: str(x.value_cm) for x in v.values}}
                    for v in p.versions
                ],
            }
            for p in db.scalars(
                select(MeasurementProfile).where(
                    MeasurementProfile.customer_id == customer.id, MeasurementProfile.deleted_at.is_(None)
                )
            )
        ]
    return data


# ---------------------------------------------------------------- administration


def set_status(
    db: Session,
    actor: User,
    user: User,
    status: UserStatus,
    reason: str | None = None,
    until: datetime | None = None,
    module: str = "users",
) -> None:
    """Admin block / suspend / deactivate / reactivate."""
    if user.id == actor.id:
        raise Forbidden("You cannot change the status of your own account.")
    if user.status == UserStatus.DELETED:
        raise Conflict("This account has been deleted.")
    if status not in (UserStatus.ACTIVE, UserStatus.SUSPENDED, UserStatus.DEACTIVATED):
        raise Invalid("Unsupported account status.")
    if status != UserStatus.ACTIVE and not reason:
        raise Invalid("A reason is required.")
    if user.account_type == AccountType.ADMIN and status != UserStatus.ACTIVE:
        _guard_last_super_admin(db, user)
    before = user.status
    user.status = status
    user.suspended_reason = reason if status != UserStatus.ACTIVE else None
    user.suspended_until = until if status == UserStatus.SUSPENDED else None
    if status != UserStatus.ACTIVE:
        # A deactivation by staff must not be undone by signing in again.
        if status == UserStatus.DEACTIVATED:
            user.status, user.suspended_until = UserStatus.SUSPENDED, None
        _stop_receiving_work(db, user)
        _revoke_all(db, user.id)
    audit.record(
        db, actor, status.value, module, f"{user.full_name}: {before} -> {user.status}. {reason or ''}", user
    )


def _guard_last_super_admin(db: Session, user: User) -> None:
    if SUPER_ADMIN not in {r.name for r in user.roles}:
        return
    others = db.scalar(
        select(func.count())
        .select_from(User)
        .join(user_roles, user_roles.c.user_id == User.id)
        .join(Role, Role.id == user_roles.c.role_id)
        .where(Role.name == SUPER_ADMIN, User.status == UserStatus.ACTIVE, User.id != user.id)
    )
    if not others:
        raise Conflict("The last active Super Admin cannot be removed.")


def _roles(db: Session, actor: User, role_ids: list[uuid.UUID]) -> list[Role]:
    roles = list(db.scalars(select(Role).where(Role.id.in_(role_ids))))
    if len(roles) != len(set(role_ids)) or not roles:
        raise Invalid("Choose at least one existing role.")
    _no_escalation(actor, {p.code for r in roles for p in r.permissions})
    return roles


def _no_escalation(actor: User, codes: set[str]) -> None:
    extra = codes - actor.permission_codes
    if extra:
        raise Forbidden("You cannot grant permissions you do not have.", details=sorted(extra))


def create_admin(
    db: Session,
    actor: User,
    full_name: str,
    email: str,
    phone: str | None,
    role_ids: list[uuid.UUID],
    password: str | None,
    send_email: bool,
) -> User:
    from app.core.security import check_password_strength
    from app.modules.authentication.service import find_user, min_password_length
    from app.modules.notifications.service import notify

    if find_user(db, AccountType.ADMIN, email) or (phone and find_user(db, AccountType.ADMIN, phone)):
        raise Conflict("An admin with this email or phone already exists.")
    if password:
        check_password_strength(password, min_password_length(db))
    user = User(
        account_type=AccountType.ADMIN,
        status=UserStatus.ACTIVE,
        full_name=full_name,
        email=email,
        phone=phone,
        password_hash=hash_password(password or new_token(32)),
        roles=_roles(db, actor, role_ids),
    )
    db.add(user)
    db.flush()
    if send_email:
        notify(db, user.id, "admin.credentials", email=email)
    audit.record(db, actor, "create", "users", f"Created admin {email}", user)
    db.commit()
    return user


def update_admin(db: Session, actor: User, user: User, changes: dict, role_ids: list[uuid.UUID] | None) -> User:
    if role_ids is not None:
        if user.id == actor.id:
            raise Forbidden("You cannot change your own roles.")
        _no_escalation(actor, user.permission_codes)
        roles = _roles(db, actor, role_ids)
        if SUPER_ADMIN not in {r.name for r in roles}:
            _guard_last_super_admin(db, user)
        user.roles = roles
        changes = changes | {"roles": [r.name for r in roles]}
    for key in ("full_name", "email", "phone"):
        if key in changes:
            setattr(user, key, changes[key])
    audit.record(db, actor, "update", "users", f"Updated admin {user.email}", user, changes)
    db.commit()
    return user


def _permissions(db: Session, codes: list[str]) -> list[Permission]:
    unknown = set(codes) - set(ALL_PERMISSIONS)
    if unknown:
        raise Invalid("Unknown permissions.", details=sorted(unknown))
    return list(db.scalars(select(Permission).where(Permission.code.in_(codes))))


def save_role(db: Session, actor: User, role: Role | None, name: str, description: str, codes: list[str]) -> Role:
    if role and role.is_system and (role.name == SUPER_ADMIN or name != role.name):
        raise Forbidden("This system role cannot be renamed or reduced.")
    _no_escalation(actor, set(codes))
    if role:
        _no_escalation(actor, {p.code for p in role.permissions})
    creating = role is None
    role = role or Role()
    role.name, role.description, role.permissions = name, description, _permissions(db, codes)
    db.add(role)
    db.flush()
    audit.record(
        db,
        actor,
        "create" if creating else "update",
        "users",
        f"Role {name} saved",
        role,
        {"permissions": sorted(codes)},
    )
    db.commit()
    return role


def delete_role(db: Session, actor: User, role: Role) -> None:
    if role.is_system:
        raise Forbidden("System roles cannot be deleted.")
    if db.scalar(select(func.count()).select_from(user_roles).where(user_roles.c.role_id == role.id)):
        raise Conflict("Remove this role from all users first.")
    audit.record(db, actor, "delete", "users", f"Role {role.name} deleted", role)
    db.delete(role)
    db.commit()
