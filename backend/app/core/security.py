"""Password hashing, tokens, one-time codes and field encryption."""

import base64
import hashlib
import hmac
import re
import secrets
import uuid
from datetime import timedelta

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import Argon2Error, InvalidHashError
from cryptography.fernet import Fernet

from app.core.config import get_settings
from app.core.database import utcnow
from app.core.errors import Invalid, Unauthorized

_hasher = PasswordHasher()
ALGORITHM = "HS256"


def hash_password(password: str) -> str:
    return _hasher.hash(password)


def verify_password(password: str, password_hash: str | None) -> bool:
    if not password_hash:
        _hasher.hash(password)  # keep timing similar for unknown / passwordless accounts
        return False
    try:
        return _hasher.verify(password_hash, password)
    except (Argon2Error, InvalidHashError):
        return False


def check_password_strength(password: str, min_length: int = 8) -> None:
    """Rules shown on the reset-password screens."""
    missing = []
    if len(password) < min_length:
        missing.append(f"at least {min_length} characters")
    if not re.search(r"[A-Z]", password):
        missing.append("one uppercase letter")
    if not re.search(r"[a-z]", password):
        missing.append("one lowercase letter")
    if not re.search(r"\d", password):
        missing.append("one number")
    if missing:
        raise Invalid("Password needs " + ", ".join(missing) + ".", code="weak_password", details=missing)


def create_jwt(subject: uuid.UUID, kind: str, lifetime: timedelta, **claims) -> str:
    now = utcnow()
    payload = {"sub": str(subject), "typ": kind, "iat": now, "exp": now + lifetime, "jti": uuid.uuid4().hex}
    return jwt.encode(payload | claims, get_settings().secret_key, algorithm=ALGORITHM)


def decode_jwt(token: str, kind: str) -> dict:
    try:
        payload = jwt.decode(
            token,
            get_settings().secret_key,
            algorithms=[ALGORITHM],
            options={"require": ["sub", "exp", "typ"]},
        )
    except jwt.ExpiredSignatureError as exc:
        raise Unauthorized("Your session has expired.", code="token_expired") from exc
    except jwt.PyJWTError as exc:
        raise Unauthorized("Invalid token.", code="invalid_token") from exc
    if payload["typ"] != kind:
        raise Unauthorized("Invalid token.", code="invalid_token")
    return payload


def new_token(nbytes: int = 48) -> str:
    return secrets.token_urlsafe(nbytes)


def digest(value: str) -> str:
    """Keyed hash for refresh tokens, one-time codes and API keys (safe to index)."""
    return hmac.new(get_settings().secret_key.encode(), value.encode(), hashlib.sha256).hexdigest()


def digest_matches(value: str, expected: str) -> bool:
    return hmac.compare_digest(digest(value), expected)


def numeric_code(length: int) -> str:
    return "".join(secrets.choice("0123456789") for _ in range(length))


def _fernet() -> Fernet:
    settings = get_settings()
    if settings.encryption_key:
        return Fernet(settings.encryption_key)
    derived = hashlib.sha256(b"stitchlink-field-encryption:" + settings.secret_key.encode()).digest()
    return Fernet(base64.urlsafe_b64encode(derived))


def encrypt(value: str) -> str:
    return _fernet().encrypt(value.encode()).decode()


def decrypt(value: str) -> str:
    return _fernet().decrypt(value.encode()).decode()


def mask(value: str, visible: int = 4) -> str:
    return "•" * max(len(value) - visible, 0) + value[-visible:]
