import re
import uuid
from datetime import date, datetime

from pydantic import EmailStr, Field, field_validator, model_validator

from app.core.http import Schema
from app.modules.users.models import AccountType, Gender, TwoFactorMethod, UserStatus

PHONE = re.compile(r"^\+[1-9]\d{7,14}$")


def normalize_phone(value: str) -> str:
    """Accept '0300 1234567' or '+92 300 1234567'; store E.164."""
    cleaned = re.sub(r"[\s\-()]", "", value)
    if cleaned.startswith("00"):
        cleaned = "+" + cleaned[2:]
    elif cleaned.startswith("0"):
        cleaned = "+92" + cleaned[1:]
    if not PHONE.match(cleaned):
        raise ValueError("Enter a valid phone number.")
    return cleaned


def normalize_identifier(value: str) -> str:
    value = value.strip()
    return value.lower() if "@" in value else normalize_phone(value)


class DeviceInfo(Schema):
    device_name: str | None = Field(None, max_length=120)
    platform: str | None = Field(None, max_length=40)
    push_token: str | None = Field(None, max_length=300)


class RegisterIn(Schema):
    account_type: AccountType
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr | None = None
    phone: str | None = None
    password: str = Field(max_length=128)
    gender: Gender | None = None
    accept_terms: bool

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v) if v else None)
    _email = field_validator("email")(lambda cls, v: v.lower() if v else None)

    @model_validator(mode="after")
    def _check(self):
        if self.account_type == AccountType.ADMIN:
            raise ValueError("Admin accounts are created by an administrator.")
        if not self.phone and not self.email:
            raise ValueError("Provide a phone number or email address.")
        if self.account_type != AccountType.CUSTOMER and not self.phone:
            raise ValueError("A phone number is required.")
        if not self.accept_terms:
            raise ValueError("Accept the Terms & Conditions to continue.")
        return self


class OtpSent(Schema):
    destination: str
    channel: str
    length: int
    expires_in: int
    resend_in: int


class IdentifierIn(Schema):
    account_type: AccountType
    identifier: str = Field(max_length=254)

    _identifier = field_validator("identifier")(lambda cls, v: normalize_identifier(v))


class VerifyOtpIn(IdentifierIn, DeviceInfo):
    code: str = Field(min_length=4, max_length=8)


class LoginIn(IdentifierIn, DeviceInfo):
    password: str = Field(max_length=128)


class GoogleLoginIn(DeviceInfo):
    account_type: AccountType
    id_token: str = Field(max_length=4096)


class FirebasePhoneLoginIn(DeviceInfo):
    account_type: AccountType
    id_token: str = Field(max_length=4096)
    full_name: str | None = Field(default=None, max_length=120)
    admin_email: str | None = Field(default=None, max_length=255)
    admin_password: str | None = Field(default=None, max_length=128)


class FirebaseVerifyPhoneIn(Schema):
    id_token: str = Field(max_length=4096)


class RegisterFirebaseIn(DeviceInfo):
    account_type: AccountType
    id_token: str = Field(max_length=4096)
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr | None = None
    password: str | None = Field(default=None, max_length=128)
    accept_terms: bool = True


class TwoFactorLoginIn(DeviceInfo):
    challenge_token: str
    code: str = Field(min_length=4, max_length=8)


class RefreshIn(Schema):
    refresh_token: str


class ResetPasswordIn(IdentifierIn):
    code: str = Field(min_length=4, max_length=8)
    new_password: str = Field(max_length=128)


class ChangePasswordIn(Schema):
    current_password: str = Field(max_length=128)
    new_password: str = Field(max_length=128)


class TwoFactorSetupIn(Schema):
    method: TwoFactorMethod
    password: str = Field(max_length=128)


class TwoFactorSetupOut(Schema):
    method: TwoFactorMethod
    secret: str | None = None
    otpauth_url: str | None = None
    otp: OtpSent | None = None


class CodeIn(Schema):
    code: str = Field(min_length=4, max_length=8)


class PasswordIn(Schema):
    password: str | None = Field(None, max_length=128)


class UserOut(Schema):
    id: uuid.UUID
    account_type: AccountType
    status: UserStatus
    full_name: str
    email: str | None
    phone: str | None
    gender: Gender | None
    date_of_birth: date | None
    avatar_file_id: uuid.UUID | None
    email_verified_at: datetime | None
    phone_verified_at: datetime | None
    two_factor_method: TwoFactorMethod
    language: str
    theme: str
    timezone: str
    created_at: datetime
    roles: list[str] = []
    permissions: list[str] = []

    @field_validator("roles", mode="before")
    @classmethod
    def _role_names(cls, v):
        return [getattr(r, "name", r) for r in v]

    @classmethod
    def of(cls, user) -> "UserOut":
        out = cls.model_validate(user)
        out.permissions = sorted(user.permission_codes)
        return out


class TokenOut(Schema):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    user: UserOut


class LoginOut(Schema):
    two_factor_required: bool = False
    challenge_token: str | None = None
    two_factor_method: TwoFactorMethod | None = None
    otp: OtpSent | None = None
    tokens: TokenOut | None = None


class SessionOut(Schema):
    id: uuid.UUID
    device_name: str | None
    platform: str | None
    ip_address: str | None
    last_used_at: datetime
    created_at: datetime
    current: bool = False


class LoginEventOut(Schema):
    id: uuid.UUID
    identifier: str
    success: bool
    reason: str | None
    ip_address: str | None
    user_agent: str | None
    created_at: datetime
