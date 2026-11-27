import uuid
from datetime import date, datetime, time
from enum import StrEnum

from sqlalchemy import CheckConstraint, Column, ForeignKey, String, Table, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.core.database import Base, Entity, SoftDelete, str_enum


class AccountType(StrEnum):
    CUSTOMER = "customer"
    TAILOR = "tailor"
    RIDER = "rider"
    ADMIN = "admin"


class UserStatus(StrEnum):
    PENDING = "pending"  # contact not verified yet
    ACTIVE = "active"
    SUSPENDED = "suspended"
    DEACTIVATED = "deactivated"  # by the user; reactivates on next login
    DELETED = "deleted"


class TwoFactorMethod(StrEnum):
    NONE = "none"
    TOTP = "totp"
    SMS = "sms"
    EMAIL = "email"


class Gender(StrEnum):
    MALE = "male"
    FEMALE = "female"
    OTHER = "other"


role_permissions = Table(
    "role_permissions",
    Base.metadata,
    Column("role_id", ForeignKey("roles.id", ondelete="CASCADE"), primary_key=True),
    Column("permission_id", ForeignKey("permissions.id", ondelete="CASCADE"), primary_key=True),
)

user_roles = Table(
    "user_roles",
    Base.metadata,
    Column("user_id", ForeignKey("users.id", ondelete="CASCADE"), primary_key=True),
    Column("role_id", ForeignKey("roles.id", ondelete="CASCADE"), primary_key=True),
)


class Permission(Entity):
    __tablename__ = "permissions"

    code: Mapped[str] = mapped_column(String(60), unique=True)
    module: Mapped[str] = mapped_column(String(40))
    description: Mapped[str] = mapped_column(String(200), default="")


class Role(Entity):
    __tablename__ = "roles"

    name: Mapped[str] = mapped_column(String(60), unique=True)
    description: Mapped[str] = mapped_column(String(255), default="")
    is_system: Mapped[bool] = mapped_column(default=False)
    permissions: Mapped[list[Permission]] = relationship(secondary=role_permissions, lazy="selectin")


class User(Entity, SoftDelete):
    """One account per (contact, app): the same phone may own a customer and a rider account."""

    __tablename__ = "users"
    __table_args__ = (
        UniqueConstraint("email", "account_type"),
        UniqueConstraint("phone", "account_type"),
        CheckConstraint("email IS NOT NULL OR phone IS NOT NULL OR status = 'deleted'", name="has_contact"),
    )

    account_type: Mapped[AccountType] = mapped_column(str_enum(AccountType), index=True)
    status: Mapped[UserStatus] = mapped_column(str_enum(UserStatus), default=UserStatus.PENDING, index=True)
    full_name: Mapped[str] = mapped_column(String(120))
    email: Mapped[str | None] = mapped_column(String(254))
    phone: Mapped[str | None] = mapped_column(String(20))
    password_hash: Mapped[str | None] = mapped_column(String(255))
    google_sub: Mapped[str | None] = mapped_column(String(64), index=True)
    avatar_file_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("files.id", ondelete="SET NULL", use_alter=True)
    )
    gender: Mapped[Gender | None] = mapped_column(str_enum(Gender))
    date_of_birth: Mapped[date | None]

    email_verified_at: Mapped[datetime | None]
    phone_verified_at: Mapped[datetime | None]
    two_factor_method: Mapped[TwoFactorMethod] = mapped_column(
        str_enum(TwoFactorMethod), default=TwoFactorMethod.NONE
    )
    totp_secret_encrypted: Mapped[str | None] = mapped_column(String(255))
    failed_login_count: Mapped[int] = mapped_column(default=0)
    locked_until: Mapped[datetime | None]
    last_login_at: Mapped[datetime | None]
    suspended_reason: Mapped[str | None] = mapped_column(String(300))
    suspended_until: Mapped[datetime | None]

    language: Mapped[str] = mapped_column(String(8), default="en")
    theme: Mapped[str] = mapped_column(String(10), default="light")
    timezone: Mapped[str] = mapped_column(String(50), default="Asia/Karachi")
    push_enabled: Mapped[bool] = mapped_column(default=True)
    quiet_hours_start: Mapped[time | None]
    quiet_hours_end: Mapped[time | None]

    roles: Mapped[list[Role]] = relationship(secondary=user_roles, lazy="selectin")

    @property
    def permission_codes(self) -> set[str]:
        return {p.code for role in self.roles for p in role.permissions}


class UserSession(Entity):
    __tablename__ = "user_sessions"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    refresh_hash: Mapped[str] = mapped_column(String(64), unique=True)
    previous_refresh_hash: Mapped[str | None] = mapped_column(String(64), index=True)
    device_name: Mapped[str | None] = mapped_column(String(120))
    platform: Mapped[str | None] = mapped_column(String(40))
    ip_address: Mapped[str | None] = mapped_column(String(45))
    user_agent: Mapped[str | None] = mapped_column(String(300))
    push_token: Mapped[str | None] = mapped_column(String(300))
    expires_at: Mapped[datetime]
    last_used_at: Mapped[datetime]
    revoked_at: Mapped[datetime | None]


class OtpPurpose(StrEnum):
    VERIFY_CONTACT = "verify_contact"
    RESET_PASSWORD = "reset_password"
    TWO_FACTOR = "two_factor"


class OtpCode(Entity):
    __tablename__ = "otp_codes"

    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    purpose: Mapped[OtpPurpose] = mapped_column(str_enum(OtpPurpose))
    destination: Mapped[str] = mapped_column(String(254))
    code_hash: Mapped[str] = mapped_column(String(64))
    expires_at: Mapped[datetime]
    consumed_at: Mapped[datetime | None]
    attempts: Mapped[int] = mapped_column(default=0)


class LoginEvent(Entity):
    __tablename__ = "login_events"

    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    identifier: Mapped[str] = mapped_column(String(254))
    account_type: Mapped[AccountType] = mapped_column(str_enum(AccountType))
    success: Mapped[bool]
    reason: Mapped[str | None] = mapped_column(String(60))
    ip_address: Mapped[str | None] = mapped_column(String(45))
    user_agent: Mapped[str | None] = mapped_column(String(300))
