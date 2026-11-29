import uuid

from fastapi import APIRouter, Depends, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.database import get_db, utcnow
from app.core.dependencies import Auth, current_auth
from app.core.errors import NotFound
from app.core.http import Data, Message, Page, PageParams, paginate
from app.core.ratelimit import rate_limit
from app.modules.authentication import schemas as s
from app.modules.authentication import service
from app.modules.users.models import LoginEvent, TwoFactorMethod, UserSession

router = APIRouter(prefix="/auth", tags=["Authentication"])
OK = Data[Message]


def _origin(request: Request) -> tuple[str | None, str | None]:
    return request.client.host if request.client else None, request.headers.get("user-agent")


def _ok(text: str) -> dict:
    return {"data": {"message": text}}


@router.post(
    "/register", status_code=201, response_model=Data[s.OtpSent], dependencies=[rate_limit("register", 10)]
)
def register(body: s.RegisterIn, db: Session = Depends(get_db)):
    return {"data": service.register(db, body)}


@router.post(
    "/register-firebase",
    status_code=201,
    response_model=Data[s.TokenOut],
    dependencies=[rate_limit("register", 10)],
)
def register_firebase(body: s.RegisterFirebaseIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.register_firebase(db, body, *_origin(request))}


@router.post("/verify", response_model=Data[s.TokenOut], dependencies=[rate_limit("verify", 20)])
def verify(body: s.VerifyOtpIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.verify_contact(db, body, *_origin(request))}


@router.post("/resend-otp", response_model=OK, dependencies=[rate_limit("resend", 5)])
def resend(body: s.IdentifierIn, db: Session = Depends(get_db)):
    service.resend_verification(db, body)
    return _ok("If the account needs verification, a new code is on its way.")


@router.post("/login", response_model=Data[s.LoginOut], dependencies=[rate_limit("login", 20)])
def login(body: s.LoginIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.login(db, body, *_origin(request))}


@router.post("/login/2fa", response_model=Data[s.TokenOut], dependencies=[rate_limit("login-2fa", 20)])
def login_two_factor(body: s.TwoFactorLoginIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.complete_two_factor(db, body, *_origin(request))}


@router.post("/google", response_model=Data[s.TokenOut], dependencies=[rate_limit("google", 20)])
def google(body: s.GoogleLoginIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.google_login(db, body, *_origin(request))}


@router.post("/firebase-phone", response_model=Data[s.TokenOut], dependencies=[rate_limit("firebase-phone", 20)])
def firebase_phone(body: s.FirebasePhoneLoginIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.firebase_phone_login(db, body, *_origin(request))}


@router.post("/refresh", response_model=Data[s.TokenOut], dependencies=[rate_limit("refresh", 60)])
def refresh(body: s.RefreshIn, request: Request, db: Session = Depends(get_db)):
    return {"data": service.refresh_session(db, body.refresh_token, _origin(request)[0])}


@router.post("/forgot-password", response_model=OK, dependencies=[rate_limit("forgot", 5)])
def forgot(body: s.IdentifierIn, db: Session = Depends(get_db)):
    service.forgot_password(db, body)
    return _ok("If an account exists, a reset code has been sent.")


@router.post("/reset-password", response_model=OK, dependencies=[rate_limit("reset", 10)])
def reset(body: s.ResetPasswordIn, db: Session = Depends(get_db)):
    service.reset_password(db, body)
    return _ok("Password updated. Sign in with your new password.")


@router.get("/me", response_model=Data[s.UserOut])
def me(auth: Auth = Depends(current_auth)):
    return {"data": s.UserOut.of(auth.user)}


@router.post("/logout", response_model=OK)
def logout(auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    auth.session.revoked_at, auth.session.push_token = utcnow(), None
    db.commit()
    return _ok("Signed out.")


@router.post("/logout-all", response_model=OK)
def logout_all(keep_current: bool = False, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    count = service.revoke_sessions(db, auth.user.id, keep=auth.session.id if keep_current else None)
    db.commit()
    return _ok(f"Signed out of {count} session(s).")


@router.post("/change-password", response_model=OK)
def change_password(body: s.ChangePasswordIn, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    service.change_password(db, auth.user, auth.session.id, body)
    return _ok("Password updated.")


@router.post("/verify-phone-firebase", response_model=OK)
def verify_phone_firebase(
    body: s.FirebaseVerifyPhoneIn, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)
):
    phone = service.verify_phone_firebase(db, auth.user, body.id_token)
    return _ok(f"Phone number {phone} verified.")


@router.get("/sessions", response_model=Data[list[s.SessionOut]])
def sessions(auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    rows = db.scalars(
        select(UserSession)
        .where(
            UserSession.user_id == auth.user.id,
            UserSession.revoked_at.is_(None),
            UserSession.expires_at > utcnow(),
        )
        .order_by(UserSession.last_used_at.desc())
    )
    data = []
    for row in rows:
        out = s.SessionOut.model_validate(row)
        out.current = row.id == auth.session.id
        data.append(out)
    return {"data": data}


@router.delete("/sessions/{session_id}", response_model=OK)
def revoke_session(session_id: uuid.UUID, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    row = db.get(UserSession, session_id)
    if row is None or row.user_id != auth.user.id:
        raise NotFound("Session was not found.")
    row.revoked_at, row.push_token = row.revoked_at or utcnow(), None
    db.commit()
    return _ok("Session ended.")


@router.put("/push-token", response_model=OK)
def push_token(body: s.DeviceInfo, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    auth.session.push_token = body.push_token
    db.commit()
    return _ok("Device registered.")


@router.get("/login-activity", response_model=Page[s.LoginEventOut])
def login_activity(
    params: PageParams = Depends(), auth: Auth = Depends(current_auth), db: Session = Depends(get_db)
):
    stmt = select(LoginEvent).where(LoginEvent.user_id == auth.user.id)
    return paginate(db, stmt, params, default_sort=LoginEvent.created_at.desc())


@router.post("/2fa/setup", response_model=Data[s.TwoFactorSetupOut])
def two_factor_setup(body: s.TwoFactorSetupIn, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    return {"data": service.setup_two_factor(db, auth.user, body)}


@router.post("/2fa/confirm/{method}", response_model=OK)
def two_factor_confirm(
    method: TwoFactorMethod,
    body: s.CodeIn,
    auth: Auth = Depends(current_auth),
    db: Session = Depends(get_db),
):
    service.confirm_two_factor(db, auth.user, method, body.code)
    return _ok("Two-factor authentication enabled.")
