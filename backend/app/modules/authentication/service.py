"""Registration, login, one-time codes, token rotation, sessions and two-factor authentication."""

import ipaddress
from datetime import timedelta

import jwt
import pyotp
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.core import ratelimit
from app.core.config import get_settings
from app.core.database import after_commit, utcnow
from app.core.errors import Conflict, Forbidden, Invalid, TooManyRequests, Unauthorized, Unavailable
from app.core.security import (
    check_password_strength,
    create_jwt,
    decode_jwt,
    decrypt,
    digest,
    digest_matches,
    encrypt,
    hash_password,
    new_token,
    numeric_code,
    verify_password,
)
from app.integrations import messaging
from app.modules.authentication import schemas as s
from app.modules.notifications.service import notify
from app.modules.platform import audit, settings_service
from app.modules.users.models import (
    AccountType,
    LoginEvent,
    OtpCode,
    OtpPurpose,
    TwoFactorMethod,
    User,
    UserSession,
    UserStatus,
)
from app.modules.users.service import create_profile

OTP_LENGTH = {AccountType.RIDER: 4}
BAD_CREDENTIALS = "Incorrect email/phone number or password."
GOOGLE_JWKS = "https://www.googleapis.com/oauth2/v3/certs"


def find_user(db: Session, account_type: AccountType, identifier: str) -> User | None:
    column = User.email if "@" in identifier else User.phone
    return db.scalar(
        select(User).where(
            column == identifier, User.account_type == account_type, User.status != UserStatus.DELETED
        )
    )


def min_password_length(db: Session) -> int:
    return max(8, settings_service.get(db, "security")["password_min_length"])


# ---------------------------------------------------------------- one-time codes


def send_otp(db: Session, user: User, purpose: OtpPurpose, destination: str | None = None) -> s.OtpSent:
    settings = get_settings()
    destination = destination or user.phone or user.email
    channel = "email" if "@" in destination else "sms"
    last = db.scalar(
        select(OtpCode)
        .where(OtpCode.user_id == user.id, OtpCode.purpose == purpose)
        .order_by(OtpCode.created_at.desc())
        .limit(1)
    )
    now = utcnow()
    if last and settings.rate_limit_enabled:
        wait = settings.otp_resend_seconds - (now - last.created_at).total_seconds()
        if wait > 0:
            raise TooManyRequests(f"Please wait {int(wait) + 1} seconds before requesting a new code.")
    ratelimit.check("otp", destination, 8, 3600)
    db.execute(
        update(OtpCode)
        .where(OtpCode.user_id == user.id, OtpCode.purpose == purpose, OtpCode.consumed_at.is_(None))
        .values(consumed_at=now)
    )
    length = OTP_LENGTH.get(user.account_type, 6)
    code = numeric_code(length)
    db.add(
        OtpCode(
            user_id=user.id,
            purpose=purpose,
            destination=destination,
            code_hash=digest(f"{user.id}:{purpose}:{code}"),
            expires_at=now + timedelta(seconds=settings.otp_ttl_seconds),
            created_at=now,
        )
    )
    text = f"StitchLink: your verification code is {code}. It expires in {settings.otp_ttl_seconds // 60} minutes."

    def deliver() -> None:
        if channel == "sms":
            messaging.send_sms(destination, text)
        else:
            messaging.send_email(destination, "Your StitchLink code", text)

    after_commit(db, deliver)
    return s.OtpSent(
        destination=destination,
        channel=channel,
        length=length,
        expires_in=settings.otp_ttl_seconds,
        resend_in=settings.otp_resend_seconds,
    )


def check_otp(db: Session, user: User, purpose: OtpPurpose, code: str) -> OtpCode:
    """Consume a valid code. Failed attempts are committed so they count."""
    otp = db.scalar(
        select(OtpCode)
        .where(OtpCode.user_id == user.id, OtpCode.purpose == purpose, OtpCode.consumed_at.is_(None))
        .order_by(OtpCode.created_at.desc())
        .limit(1)
        .with_for_update()
    )
    if otp is None or otp.expires_at <= utcnow():
        raise Invalid("This code has expired. Request a new one.", code="otp_expired")
    if otp.attempts >= get_settings().otp_max_attempts:
        raise TooManyRequests("Too many wrong codes. Request a new one.", code="otp_locked")
    if not digest_matches(f"{user.id}:{purpose}:{code}", otp.code_hash):
        otp.attempts += 1
        db.commit()
        raise Invalid("The code is incorrect.", code="otp_invalid")
    otp.consumed_at = utcnow()
    return otp


# ---------------------------------------------------------------- registration


def register(db: Session, data: s.RegisterIn) -> s.OtpSent:
    check_password_strength(data.password, min_password_length(db))
    existing = [
        u for value in (data.phone, data.email) if value and (u := find_user(db, data.account_type, value))
    ]
    if any(u.status != UserStatus.PENDING for u in existing) or len({u.id for u in existing}) > 1:
        raise Conflict("An account with this phone number or email already exists.", code="account_exists")
    user = existing[0] if existing else User(account_type=data.account_type, status=UserStatus.PENDING)
    user.full_name, user.email, user.phone, user.gender = data.full_name, data.email, data.phone, data.gender
    user.password_hash = hash_password(data.password)
    if not existing:
        db.add(user)
        db.flush()
        create_profile(db, user)
    otp = send_otp(db, user, OtpPurpose.VERIFY_CONTACT)
    db.commit()
    return otp


def resend_verification(db: Session, data: s.IdentifierIn) -> None:
    user = find_user(db, data.account_type, data.identifier)
    if user and user.status == UserStatus.PENDING:
        send_otp(db, user, OtpPurpose.VERIFY_CONTACT, data.identifier)
        db.commit()


def verify_contact(db: Session, data: s.VerifyOtpIn, ip: str | None, agent: str | None) -> s.TokenOut:
    user = find_user(db, data.account_type, data.identifier)
    if user is None or user.status in (UserStatus.SUSPENDED,):
        raise Invalid("The code is incorrect.", code="otp_invalid")
    otp = check_otp(db, user, OtpPurpose.VERIFY_CONTACT, data.code)
    if "@" in otp.destination:
        user.email_verified_at = utcnow()
    else:
        user.phone_verified_at = utcnow()
    user.status = UserStatus.ACTIVE
    tokens = _open_session(db, user, data, ip, agent)
    db.commit()
    return tokens


# ---------------------------------------------------------------- login


def _log_login(db, account_type, identifier, user, success, reason, ip, agent) -> None:
    db.add(
        LoginEvent(
            user_id=user.id if user else None,
            identifier=identifier,
            account_type=account_type,
            success=success,
            reason=reason,
            ip_address=ip,
            user_agent=(agent or "")[:300] or None,
        )
    )


def check_admin_ip(db: Session, user: User, ip: str | None) -> None:
    allowed = settings_service.get(db, "security")["ip_allowlist"]
    if user.account_type != AccountType.ADMIN or not allowed:
        return
    try:
        address = ipaddress.ip_address(ip or "")
        if any(address in ipaddress.ip_network(net, strict=False) for net in allowed):
            return
    except ValueError:
        pass
    raise Forbidden("Sign-in from this network is not allowed.", code="ip_not_allowed")


def _ensure_can_sign_in(db: Session, user: User) -> None:
    if user.status == UserStatus.SUSPENDED:
        if user.suspended_until and user.suspended_until <= utcnow():
            user.status, user.suspended_reason, user.suspended_until = UserStatus.ACTIVE, None, None
        else:
            raise Forbidden(
                "Your account is suspended. Please contact support.",
                code="account_suspended",
                details={"reason": user.suspended_reason, "until": user.suspended_until},
            )
    if user.status == UserStatus.DEACTIVATED:
        user.status = UserStatus.ACTIVE


def login(db: Session, data: s.LoginIn, ip: str | None, agent: str | None) -> s.LoginOut:
    ratelimit.check("login-id", f"{data.account_type}:{data.identifier}", 20, 900)
    user = find_user(db, data.account_type, data.identifier)
    policy = settings_service.get(db, "security")
    if user and user.locked_until and user.locked_until > utcnow():
        _log_login(db, data.account_type, data.identifier, user, False, "locked", ip, agent)
        db.commit()
        raise TooManyRequests("Account temporarily locked after failed attempts.", code="account_locked")
    if not verify_password(data.password, user.password_hash if user else None):
        if user:
            user.failed_login_count += 1
            if user.failed_login_count >= policy["max_failed_logins"]:
                user.locked_until = utcnow() + timedelta(minutes=policy["lockout_minutes"])
                user.failed_login_count = 0
        _log_login(db, data.account_type, data.identifier, user, False, "bad_credentials", ip, agent)
        db.commit()
        raise Unauthorized(BAD_CREDENTIALS, code="bad_credentials")
    user.failed_login_count, user.locked_until = 0, None
    if user.status == UserStatus.PENDING:
        send_otp(db, user, OtpPurpose.VERIFY_CONTACT, data.identifier)
        db.commit()
        raise Forbidden("Verify your account to continue. We sent you a new code.", code="verification_required")
    check_admin_ip(db, user, ip)
    _ensure_can_sign_in(db, user)

    method = user.two_factor_method
    if (
        method == TwoFactorMethod.NONE
        and user.account_type == AccountType.ADMIN
        and policy["require_2fa_for_admins"]
    ):
        method = TwoFactorMethod.EMAIL
    if method != TwoFactorMethod.NONE:
        otp = None
        if method != TwoFactorMethod.TOTP:
            destination = user.email if method == TwoFactorMethod.EMAIL else user.phone
            otp = send_otp(db, user, OtpPurpose.TWO_FACTOR, destination)
        challenge = create_jwt(user.id, "2fa", timedelta(minutes=10), method=method)
        db.commit()
        return s.LoginOut(two_factor_required=True, challenge_token=challenge, two_factor_method=method, otp=otp)
    _log_login(db, data.account_type, data.identifier, user, True, None, ip, agent)
    tokens = _open_session(db, user, data, ip, agent)
    db.commit()
    return s.LoginOut(tokens=tokens)


def _verify_totp(user: User, code: str) -> None:
    if not user.totp_secret_encrypted or not pyotp.TOTP(decrypt(user.totp_secret_encrypted)).verify(
        code, valid_window=1
    ):
        raise Invalid("The code is incorrect.", code="otp_invalid")


def complete_two_factor(db: Session, data: s.TwoFactorLoginIn, ip: str | None, agent: str | None) -> s.TokenOut:
    payload = decode_jwt(data.challenge_token, "2fa")
    ratelimit.check("2fa", payload["sub"], 10, 600)
    user = db.get(User, payload["sub"])
    if user is None or user.status != UserStatus.ACTIVE:
        raise Unauthorized("Please sign in again.")
    if payload["method"] == TwoFactorMethod.TOTP:
        _verify_totp(user, data.code)
    else:
        check_otp(db, user, OtpPurpose.TWO_FACTOR, data.code)
    _log_login(db, user.account_type, user.email or user.phone, user, True, "2fa", ip, agent)
    tokens = _open_session(db, user, data, ip, agent)
    db.commit()
    return tokens


def verify_google_token(id_token: str) -> dict:
    client_ids = get_settings().google_client_ids
    if not client_ids:
        raise Unavailable("Google sign-in is not configured.", code="google_not_configured")
    try:
        key = jwt.PyJWKClient(GOOGLE_JWKS).get_signing_key_from_jwt(id_token).key
        claims = jwt.decode(id_token, key, algorithms=["RS256"], audience=client_ids)
    except jwt.PyJWTError as exc:
        raise Unauthorized("Google sign-in failed.", code="google_failed") from exc
    if claims.get("iss") not in ("accounts.google.com", "https://accounts.google.com"):
        raise Unauthorized("Google sign-in failed.", code="google_failed")
    if not claims.get("email_verified"):
        raise Unauthorized("Your Google email is not verified.", code="google_failed")
    return claims


def google_login(db: Session, data: s.GoogleLoginIn, ip: str | None, agent: str | None) -> s.TokenOut:
    claims = verify_google_token(data.id_token)
    email = claims["email"].lower()
    user = db.scalar(
        select(User).where(User.google_sub == claims["sub"], User.account_type == data.account_type)
    ) or find_user(db, data.account_type, email)
    if user is None:
        if data.account_type == AccountType.ADMIN:
            raise Forbidden("No admin account exists for this Google email.")
        user = User(
            account_type=data.account_type,
            status=UserStatus.ACTIVE,
            full_name=claims.get("name") or email.split("@")[0],
            email=email,
        )
        db.add(user)
        db.flush()
        create_profile(db, user)
    elif user.status == UserStatus.PENDING:
        # Whoever registered this unverified account must not keep a working password.
        user.password_hash, user.phone, user.status = None, None, UserStatus.ACTIVE
        user.email = email
    check_admin_ip(db, user, ip)
    _ensure_can_sign_in(db, user)
    if user.two_factor_method != TwoFactorMethod.NONE:
        raise Forbidden("Sign in with your password to complete two-factor authentication.")
    user.google_sub, user.email_verified_at = claims["sub"], user.email_verified_at or utcnow()
    _log_login(db, data.account_type, email, user, True, "google", ip, agent)
    tokens = _open_session(db, user, data, ip, agent)
    db.commit()
    return tokens


FIREBASE_JWKS = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com"


def verify_firebase_token(id_token: str) -> dict:
    project_id = get_settings().firebase_project_id
    if not project_id:
        raise Unavailable("Firebase authentication is not configured.", code="firebase_not_configured")
    try:
        key = jwt.PyJWKClient(FIREBASE_JWKS).get_signing_key_from_jwt(id_token).key
        claims = jwt.decode(
            id_token,
            key,
            algorithms=["RS256"],
            audience=project_id,
            issuer=f"https://securetoken.google.com/{project_id}",
        )
    except jwt.PyJWTError as exc:
        raise Unauthorized("Firebase phone verification failed.", code="firebase_failed") from exc
    if not claims.get("sub") or not claims.get("phone_number"):
        raise Unauthorized(
            "Firebase token does not contain a verified phone number.",
            code="firebase_phone_missing",
        )
    return claims


def firebase_phone_login(
    db: Session, data: s.FirebasePhoneLoginIn, ip: str | None, agent: str | None
) -> s.TokenOut:
    claims = verify_firebase_token(data.id_token)
    phone = s.normalize_phone(claims["phone_number"])
    user = find_user(db, data.account_type, phone)
    if user is None:
        if data.account_type == AccountType.ADMIN:
            if data.admin_email and data.admin_password:
                admin_user = find_user(db, AccountType.ADMIN, data.admin_email.strip())
                if not admin_user or not verify_password(data.admin_password, admin_user.password_hash):
                    raise Unauthorized("Invalid admin credentials.", code="bad_credentials")
                admin_user.phone = phone
                admin_user.phone_verified_at = utcnow()
                user = admin_user
            else:
                raise Forbidden(
                    "No admin account exists for this phone number.",
                    code="admin_not_found",
                )
        else:
            name = (data.full_name or "").strip() or f"User {phone[-4:]}"
            user = User(
                account_type=data.account_type,
                status=UserStatus.ACTIVE,
                full_name=name,
                phone=phone,
                phone_verified_at=utcnow(),
            )
            db.add(user)
            db.flush()
            create_profile(db, user)
    elif user.status == UserStatus.PENDING:
        user.status = UserStatus.ACTIVE
    check_admin_ip(db, user, ip)
    _ensure_can_sign_in(db, user)
    user.phone_verified_at = user.phone_verified_at or utcnow()
    _log_login(db, data.account_type, phone, user, True, "firebase_phone", ip, agent)
    tokens = _open_session(db, user, data, ip, agent)
    db.commit()
    return tokens


def verify_phone_firebase(db: Session, user: User, id_token: str) -> str:
    claims = verify_firebase_token(id_token)
    phone = s.normalize_phone(claims["phone_number"])
    existing = find_user(db, user.account_type, phone)
    if existing and existing.id != user.id:
        raise Conflict("This phone number is already linked to another account.")
    user.phone = phone
    user.phone_verified_at = utcnow()
    db.commit()
    return phone


def register_firebase(
    db: Session, data: s.RegisterFirebaseIn, ip: str | None, agent: str | None
) -> s.TokenOut:
    if not data.accept_terms:
        raise Invalid("You must accept the terms of service to create an account.")
    claims = verify_firebase_token(data.id_token)
    phone = s.normalize_phone(claims["phone_number"])
    email = data.email.lower() if data.email else None

    user = find_user(db, data.account_type, phone)
    if user:
        if user.status == UserStatus.SUSPENDED:
            raise Forbidden("Your account is suspended. Please contact support.")
        if user.status == UserStatus.PENDING:
            user.status = UserStatus.ACTIVE
            user.phone_verified_at = utcnow()
        tokens = _open_session(db, user, data, ip, agent)
        db.commit()
        return tokens

    if email:
        existing_email = find_user(db, data.account_type, email)
        if existing_email:
            raise Conflict("An account with this email address already exists.", code="email_exists")

    pwd_hash = hash_password(data.password) if data.password else None
    user = User(
        account_type=data.account_type,
        status=UserStatus.ACTIVE,
        full_name=data.full_name.strip(),
        phone=phone,
        email=email,
        password_hash=pwd_hash,
        phone_verified_at=utcnow(),
    )
    db.add(user)
    db.flush()
    create_profile(db, user)
    _log_login(db, data.account_type, phone, user, True, "firebase_register", ip, agent)
    tokens = _open_session(db, user, data, ip, agent)
    db.commit()
    return tokens


# ---------------------------------------------------------------- sessions


def _tokens(user: User, session: UserSession, refresh: str) -> s.TokenOut:
    minutes = get_settings().access_token_minutes
    access = create_jwt(user.id, "access", timedelta(minutes=minutes), sid=str(session.id))
    return s.TokenOut(access_token=access, refresh_token=refresh, expires_in=minutes * 60, user=s.UserOut.of(user))


def _open_session(db: Session, user: User, device: s.DeviceInfo, ip, agent) -> s.TokenOut:
    now = utcnow()
    known = db.scalar(
        select(UserSession.id)
        .where(UserSession.user_id == user.id, UserSession.user_agent == ((agent or "")[:300] or None))
        .limit(1)
    )
    refresh = new_token()
    session = UserSession(
        user_id=user.id,
        refresh_hash=digest(refresh),
        device_name=device.device_name,
        platform=device.platform,
        push_token=device.push_token,
        ip_address=ip,
        user_agent=(agent or "")[:300] or None,
        expires_at=now + timedelta(days=get_settings().refresh_token_days),
        last_used_at=now,
    )
    db.add(session)
    if user.account_type == AccountType.ADMIN and user.last_login_at and not known:
        notify(db, user.id, "security.new_login", device=device.device_name or "a new device")
    user.last_login_at = now
    db.flush()
    return _tokens(user, session, refresh)


def refresh_session(db: Session, token: str, ip: str | None) -> s.TokenOut:
    hashed = digest(token)
    now = utcnow()
    session = db.scalar(select(UserSession).where(UserSession.refresh_hash == hashed).with_for_update())
    if session is None:
        reused = db.scalar(select(UserSession).where(UserSession.previous_refresh_hash == hashed))
        if reused and not reused.revoked_at:
            # A rotated token came back: assume it was stolen and end the session.
            reused.revoked_at = now
            audit.record(db, None, "revoke", "security", "Refresh token reuse detected", reused)
            db.commit()
        raise Unauthorized("Please sign in again.", code="session_expired")
    user = db.get(User, session.user_id)
    idle_limit = settings_service.get(db, "security")["session_timeout_minutes"]
    idle = (
        user.account_type == AccountType.ADMIN
        and idle_limit
        and now - session.last_used_at > timedelta(minutes=max(idle_limit, get_settings().access_token_minutes))
    )
    if session.revoked_at or session.expires_at <= now or user.status != UserStatus.ACTIVE or idle:
        raise Unauthorized("Please sign in again.", code="session_expired")
    check_admin_ip(db, user, ip)
    new_refresh = new_token()
    session.previous_refresh_hash, session.refresh_hash = session.refresh_hash, digest(new_refresh)
    session.last_used_at, session.ip_address = now, ip
    session.expires_at = now + timedelta(days=get_settings().refresh_token_days)
    db.commit()
    return _tokens(user, session, new_refresh)


def revoke_sessions(db: Session, user_id, *, keep=None) -> int:
    """Revoke a user's sessions. The caller commits."""
    stmt = update(UserSession).where(UserSession.user_id == user_id, UserSession.revoked_at.is_(None))
    if keep:
        stmt = stmt.where(UserSession.id != keep)
    return db.execute(stmt.values(revoked_at=utcnow(), push_token=None)).rowcount


# ---------------------------------------------------------------- passwords


def forgot_password(db: Session, data: s.IdentifierIn) -> None:
    """Silent for unknown accounts so the endpoint cannot be used to discover users."""
    user = find_user(db, data.account_type, data.identifier)
    if user and user.status != UserStatus.SUSPENDED:
        try:
            send_otp(db, user, OtpPurpose.RESET_PASSWORD, data.identifier)
        except TooManyRequests:
            return
        db.commit()


def reset_password(db: Session, data: s.ResetPasswordIn) -> None:
    check_password_strength(data.new_password, min_password_length(db))
    user = find_user(db, data.account_type, data.identifier)
    if user is None:
        raise Invalid("The code is incorrect.", code="otp_invalid")
    otp = check_otp(db, user, OtpPurpose.RESET_PASSWORD, data.code)
    user.password_hash = hash_password(data.new_password)
    user.failed_login_count, user.locked_until = 0, None
    if user.status == UserStatus.PENDING:
        user.status = UserStatus.ACTIVE
    if "@" in otp.destination:
        user.email_verified_at = user.email_verified_at or utcnow()
    else:
        user.phone_verified_at = user.phone_verified_at or utcnow()
    revoke_sessions(db, user.id)
    audit.record(db, user, "reset_password", "security", "Password reset")
    db.commit()


def change_password(db: Session, user: User, session_id, data: s.ChangePasswordIn) -> None:
    ratelimit.check("change-password", str(user.id), 10, 900)
    if not verify_password(data.current_password, user.password_hash):
        raise Invalid("Your current password is incorrect.", code="bad_password")
    check_password_strength(data.new_password, min_password_length(db))
    if data.new_password == data.current_password:
        raise Invalid("Choose a password you have not used just now.")
    user.password_hash = hash_password(data.new_password)
    revoke_sessions(db, user.id, keep=session_id)
    audit.record(db, user, "change_password", "security", "Password changed")
    db.commit()


# ---------------------------------------------------------------- two factor


def _require_password(user: User, password: str | None) -> None:
    ratelimit.check("reauth", str(user.id), 10, 900)
    if user.password_hash and not verify_password(password or "", user.password_hash):
        raise Invalid("Your password is incorrect.", code="bad_password")


def setup_two_factor(db: Session, user: User, data: s.TwoFactorSetupIn) -> s.TwoFactorSetupOut:
    _require_password(user, data.password)
    if data.method == TwoFactorMethod.NONE:
        if (
            user.account_type == AccountType.ADMIN
            and settings_service.get(db, "security")["require_2fa_for_admins"]
        ):
            raise Forbidden("Two-factor authentication is required for admin accounts.")
        user.two_factor_method, user.totp_secret_encrypted = TwoFactorMethod.NONE, None
        audit.record(db, user, "disable_2fa", "security", "Two-factor authentication disabled")
        db.commit()
        return s.TwoFactorSetupOut(method=data.method)
    if data.method == TwoFactorMethod.TOTP:
        if user.two_factor_method == TwoFactorMethod.TOTP:
            raise Conflict("The authenticator app is already enabled. Disable it first.")
        secret = pyotp.random_base32()
        user.totp_secret_encrypted = encrypt(secret)
        db.commit()
        url = pyotp.TOTP(secret).provisioning_uri(user.email or user.phone, issuer_name="StitchLink")
        return s.TwoFactorSetupOut(method=data.method, secret=secret, otpauth_url=url)
    destination = user.email if data.method == TwoFactorMethod.EMAIL else user.phone
    if not destination:
        raise Invalid(f"Add {'an email address' if data.method == 'email' else 'a phone number'} first.")
    otp = send_otp(db, user, OtpPurpose.TWO_FACTOR, destination)
    db.commit()
    return s.TwoFactorSetupOut(method=data.method, otp=otp)


def confirm_two_factor(db: Session, user: User, method: TwoFactorMethod, code: str) -> None:
    ratelimit.check("2fa", str(user.id), 10, 600)
    if method == TwoFactorMethod.TOTP:
        _verify_totp(user, code)
    elif method in (TwoFactorMethod.SMS, TwoFactorMethod.EMAIL):
        otp = check_otp(db, user, OtpPurpose.TWO_FACTOR, code)
        if ("@" in otp.destination) != (method == TwoFactorMethod.EMAIL):
            raise Invalid("The code is incorrect.", code="otp_invalid")
    else:
        raise Invalid("Choose a verification method.")
    user.two_factor_method = method
    audit.record(db, user, "enable_2fa", "security", f"Two-factor authentication enabled ({method})")
    db.commit()
