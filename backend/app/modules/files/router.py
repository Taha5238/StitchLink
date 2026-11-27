import uuid

from fastapi import APIRouter, Depends, File, Form, Response, UploadFile
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.dependencies import current_user
from app.core.errors import Forbidden
from app.core.http import Data, Message, Schema
from app.core.ratelimit import rate_limit
from app.modules.files import service
from app.modules.files.models import FilePurpose
from app.modules.users.models import AccountType, User

router = APIRouter(prefix="/files", tags=["Files"])


class FileOut(Schema):
    id: uuid.UUID
    purpose: FilePurpose
    original_name: str
    content_type: str
    size_bytes: int


class SignedUrl(Schema):
    url: str
    expires_in: int


@router.post("", status_code=201, response_model=Data[FileOut], dependencies=[rate_limit("upload", 60)])
def upload(
    purpose: FilePurpose = Form(...),
    file: UploadFile = File(...),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    if purpose in (FilePurpose.CATALOG, FilePurpose.REPORT) and user.account_type != AccountType.ADMIN:
        raise Forbidden("Only administrators can upload this kind of file.")
    data = file.file.read(service.size_limit(purpose) + 1)
    record = service.store(db, user.id, purpose, file.filename or "", data)
    db.commit()
    return {"data": record}


@router.get("/{file_id}/url", response_model=Data[SignedUrl])
def signed_url(file_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    record = service.get_file(db, file_id)
    if not service.can_access(db, user, record):
        raise Forbidden("You do not have access to this file.")
    url, seconds = service.signed_path(record)
    return {"data": {"url": url, "expires_in": seconds}}


@router.get("/{file_id}/content", include_in_schema=True)
def content(file_id: uuid.UUID, expires: int, signature: str, db: Session = Depends(get_db)):
    service.verify_signature(file_id, expires, signature)
    record = service.get_file(db, file_id)
    return Response(
        service.read_bytes(record),
        media_type=record.content_type,
        headers={"Cache-Control": "private, max-age=300", "X-Content-Type-Options": "nosniff"},
    )


@router.delete("/{file_id}", response_model=Data[Message])
def delete(file_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """Only unattached uploads and private AI photos can be removed by their owner."""
    record = service.get_file(db, file_id)
    if record.owner_id != user.id:
        raise Forbidden("You do not have access to this file.")
    if record.purpose not in (FilePurpose.BODY_PHOTO, FilePurpose.TRYON):
        raise Forbidden("This file is part of your records and cannot be deleted here.")
    service.remove(db, record)
    db.commit()
    return {"data": {"message": "File deleted."}}
