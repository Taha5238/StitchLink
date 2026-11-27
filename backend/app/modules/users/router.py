import uuid
from datetime import date, time
from zoneinfo import available_timezones

from fastapi import APIRouter, Depends
from pydantic import EmailStr, Field, field_validator
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import Auth, current_auth, current_user, require_permission
from app.core.errors import Invalid, NotFound
from app.core.http import Data, Message, Page, PageParams, Schema, apply_changes, get_or_404, like, paginate
from app.core.permissions import ALL_PERMISSIONS, MODULES
from app.modules.authentication.schemas import PasswordIn, UserOut, normalize_phone
from app.modules.files.models import FilePurpose
from app.modules.files.service import claim_file
from app.modules.users import service
from app.modules.users.models import AccountType, Gender, Role, User, UserStatus, user_roles

router = APIRouter(tags=["Users & Roles"])


class ProfileIn(Schema):
    full_name: str | None = Field(None, min_length=2, max_length=120)
    gender: Gender | None = None
    date_of_birth: date | None = None
    avatar_file_id: uuid.UUID | None = None
    language: str | None = Field(None, pattern=r"^[a-z]{2}$")
    theme: str | None = Field(None, pattern=r"^(light|dark|system)$")
    timezone: str | None = None
    push_enabled: bool | None = None
    quiet_hours_start: time | None = None
    quiet_hours_end: time | None = None

    @field_validator("date_of_birth")
    @classmethod
    def _past(cls, v):
        if v and v >= date.today():
            raise ValueError("Date of birth must be in the past.")
        return v

    @field_validator("timezone")
    @classmethod
    def _zone(cls, v):
        if v and v not in available_timezones():
            raise ValueError("Unknown timezone.")
        return v


class ProfileOut(UserOut):
    push_enabled: bool
    quiet_hours_start: time | None
    quiet_hours_end: time | None


class AdminIn(Schema):
    full_name: str = Field(min_length=2, max_length=120)
    email: EmailStr
    phone: str | None = None
    role_ids: list[uuid.UUID] = Field(min_length=1)
    password: str | None = Field(None, max_length=128)
    send_email: bool = True

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v) if v else None)


class AdminPatch(Schema):
    full_name: str | None = Field(None, min_length=2, max_length=120)
    email: EmailStr | None = None
    phone: str | None = None
    role_ids: list[uuid.UUID] | None = None

    _phone = field_validator("phone")(lambda cls, v: normalize_phone(v) if v else None)


class StatusIn(Schema):
    status: UserStatus
    reason: str | None = Field(None, max_length=300)


class RoleIn(Schema):
    name: str = Field(min_length=2, max_length=60)
    description: str = Field("", max_length=255)
    permissions: list[str]


class RoleOut(Schema):
    id: uuid.UUID
    name: str
    description: str
    is_system: bool
    permissions: list[str]
    user_count: int = 0


class PermissionOut(Schema):
    module: str
    label: str
    codes: list[str]


def _profile(user: User) -> ProfileOut:
    out = ProfileOut.model_validate(user)
    out.permissions = sorted(user.permission_codes)
    return out


@router.get("/me/profile", response_model=Data[ProfileOut])
def my_profile(user: User = Depends(current_user)):
    return {"data": _profile(user)}


@router.patch("/me/profile", response_model=Data[ProfileOut])
def update_profile(body: ProfileIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    user = db.merge(user)
    for required in ("full_name", "language", "theme", "timezone", "push_enabled"):
        if required in body.model_fields_set and getattr(body, required) is None:
            raise Invalid(f"{required} cannot be empty.")
    if body.avatar_file_id:
        claim_file(db, body.avatar_file_id, user, FilePurpose.AVATAR)
    apply_changes(user, body)
    db.commit()
    return {"data": _profile(user)}


@router.get("/me/export", response_model=Data[dict])
def export_my_data(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return {"data": service.export_data(db, user)}


@router.post("/me/deactivate", response_model=Data[Message])
def deactivate_me(body: PasswordIn, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    service.deactivate(db, auth.user, body.password)
    return {"data": {"message": "Your account is deactivated. Sign in again to reactivate it."}}


@router.post("/me/delete", response_model=Data[Message])
def delete_me(body: PasswordIn, auth: Auth = Depends(current_auth), db: Session = Depends(get_db)):
    service.delete_account(db, auth.user, body.password)
    return {"data": {"message": "Your account has been deleted."}}


# ---------------------------------------------------------------- admin users & roles


def _admin(db: Session, user_id: uuid.UUID) -> User:
    user = db.get(User, user_id)
    if user is None or user.account_type != AccountType.ADMIN or user.deleted_at:
        raise NotFound("Admin user was not found.")
    return user


@router.get("/admin/users", response_model=Page[UserOut])
def list_admins(
    status: UserStatus | None = None,
    role_id: uuid.UUID | None = None,
    params: PageParams = Depends(),
    _: User = Depends(require_permission("users:read")),
    db: Session = Depends(get_db),
):
    stmt = select(User).where(User.account_type == AccountType.ADMIN, User.deleted_at.is_(None))
    if params.q:
        stmt = stmt.where(User.full_name.ilike(like(params.q)) | User.email.ilike(like(params.q)))
    if status:
        stmt = stmt.where(User.status == status)
    if role_id:
        stmt = stmt.where(User.roles.any(Role.id == role_id))
    page = paginate(
        db, stmt, params, {"name": User.full_name, "created_at": User.created_at}, User.created_at.desc()
    )
    page["data"] = [UserOut.of(u) for u in page["data"]]
    return page


@router.post("/admin/users", status_code=201, response_model=Data[UserOut])
def create_admin(
    body: AdminIn, actor: User = Depends(require_permission("users:write")), db: Session = Depends(get_db)
):
    user = service.create_admin(
        db,
        db.merge(actor),
        body.full_name,
        body.email.lower(),
        body.phone,
        body.role_ids,
        body.password,
        body.send_email,
    )
    return {"data": UserOut.of(user)}


@router.get("/admin/users/{user_id}", response_model=Data[UserOut])
def get_admin(
    user_id: uuid.UUID, _: User = Depends(require_permission("users:read")), db: Session = Depends(get_db)
):
    return {"data": UserOut.of(_admin(db, user_id))}


@router.patch("/admin/users/{user_id}", response_model=Data[UserOut])
def update_admin(
    user_id: uuid.UUID,
    body: AdminPatch,
    actor: User = Depends(require_permission("users:write")),
    db: Session = Depends(get_db),
):
    changes = body.model_dump(exclude_unset=True, exclude={"role_ids"})
    if changes.get("email"):
        changes["email"] = changes["email"].lower()
    user = service.update_admin(db, db.merge(actor), _admin(db, user_id), changes, body.role_ids)
    return {"data": UserOut.of(user)}


@router.post("/admin/users/{user_id}/status", response_model=Data[UserOut])
def admin_status(
    user_id: uuid.UUID,
    body: StatusIn,
    actor: User = Depends(require_permission("users:write")),
    db: Session = Depends(get_db),
):
    user = _admin(db, user_id)
    service.set_status(db, actor, user, body.status, body.reason)
    db.commit()
    return {"data": UserOut.of(user)}


def _role_out(db: Session, role: Role) -> RoleOut:
    count = db.scalar(select(func.count()).select_from(user_roles).where(user_roles.c.role_id == role.id))
    return RoleOut(
        id=role.id,
        name=role.name,
        description=role.description,
        is_system=role.is_system,
        permissions=sorted(p.code for p in role.permissions),
        user_count=count,
    )


@router.get("/admin/permissions", response_model=Data[list[PermissionOut]])
def list_permissions(_: User = Depends(require_permission("users:read"))):
    return {
        "data": [
            {"module": m, "label": label, "codes": [c for c in ALL_PERMISSIONS if c.startswith(f"{m}:")]}
            for m, label in MODULES.items()
        ]
    }


@router.get("/admin/roles", response_model=Data[list[RoleOut]])
def list_roles(_: User = Depends(require_permission("users:read")), db: Session = Depends(get_db)):
    return {"data": [_role_out(db, r) for r in db.scalars(select(Role).order_by(Role.name))]}


@router.post("/admin/roles", status_code=201, response_model=Data[RoleOut])
def create_role(
    body: RoleIn, actor: User = Depends(require_permission("users:write")), db: Session = Depends(get_db)
):
    role = service.save_role(db, actor, None, body.name, body.description, body.permissions)
    return {"data": _role_out(db, role)}


@router.put("/admin/roles/{role_id}", response_model=Data[RoleOut])
def update_role(
    role_id: uuid.UUID,
    body: RoleIn,
    actor: User = Depends(require_permission("users:write")),
    db: Session = Depends(get_db),
):
    role = get_or_404(db, Role, role_id, "Role")
    role = service.save_role(db, actor, role, body.name, body.description, body.permissions)
    return {"data": _role_out(db, role)}


@router.delete("/admin/roles/{role_id}", response_model=Data[Message])
def remove_role(
    role_id: uuid.UUID, actor: User = Depends(require_permission("users:write")), db: Session = Depends(get_db)
):
    service.delete_role(db, actor, get_or_404(db, Role, role_id, "Role"))
    return {"data": {"message": "Role deleted."}}
