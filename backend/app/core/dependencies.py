"""Current user, account-type and permission guards."""

from dataclasses import dataclass

from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.errors import Forbidden, Unauthorized
from app.core.security import decode_jwt
from app.modules.customers.models import Customer
from app.modules.riders.models import Rider
from app.modules.tailors.models import Tailor, VerificationStatus, Workshop
from app.modules.users.models import AccountType, User, UserSession, UserStatus

_bearer = HTTPBearer(auto_error=False)


@dataclass
class Auth:
    user: User
    session: UserSession


def authenticate_token(db: Session, token: str) -> Auth:
    """Access tokens are checked against the session, so logout and suspension apply immediately."""
    payload = decode_jwt(token, "access")
    session = db.get(UserSession, payload["sid"])
    if session is None or session.revoked_at or session.expires_at <= utcnow():
        raise Unauthorized("Your session has expired.", code="session_expired")
    user = db.get(User, session.user_id)
    if user is None or str(user.id) != payload["sub"] or user.status != UserStatus.ACTIVE:
        raise Unauthorized("Your session has expired.", code="session_expired")
    return Auth(user, session)


def current_auth(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer), db: Session = Depends(get_db)
) -> Auth:
    if credentials is None:
        raise Unauthorized("Please sign in to continue.")
    return authenticate_token(db, credentials.credentials)


def current_user(auth: Auth = Depends(current_auth)) -> User:
    return auth.user


def require_account(*types: AccountType):
    def dependency(user: User = Depends(current_user)) -> User:
        if user.account_type not in types:
            raise Forbidden("This action is not available for your account.")
        return user

    return dependency


def require_permission(code: str):
    def dependency(user: User = Depends(require_account(AccountType.ADMIN))) -> User:
        if code not in user.permission_codes:
            raise Forbidden("You do not have permission to do this.", details={"required": code})
        return user

    return dependency


def current_customer(
    user: User = Depends(require_account(AccountType.CUSTOMER)), db: Session = Depends(get_db)
) -> Customer:
    return db.query(Customer).filter_by(user_id=user.id).one()


def current_tailor(
    user: User = Depends(require_account(AccountType.TAILOR)), db: Session = Depends(get_db)
) -> Tailor:
    return db.query(Tailor).filter_by(user_id=user.id).one()


def current_workshop(tailor: Tailor = Depends(current_tailor)) -> Workshop:
    if tailor.workshop is None:
        raise Forbidden("Set up your workshop first.", code="workshop_required")
    return tailor.workshop


def verified_workshop(workshop: Workshop = Depends(current_workshop)) -> Workshop:
    if workshop.tailor.verification_status != VerificationStatus.APPROVED:
        raise Forbidden("Your account is pending verification.", code="verification_required")
    return workshop


def current_rider(
    user: User = Depends(require_account(AccountType.RIDER)), db: Session = Depends(get_db)
) -> Rider:
    return db.query(Rider).filter_by(user_id=user.id).one()


def verified_rider(rider: Rider = Depends(current_rider)) -> Rider:
    if rider.verification_status != VerificationStatus.APPROVED:
        raise Forbidden("Your account is pending verification.", code="verification_required")
    return rider
