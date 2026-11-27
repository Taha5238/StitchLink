import uuid
from datetime import datetime
from enum import StrEnum

from sqlalchemy import ForeignKey, String
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Entity, SoftDelete, str_enum


class FilePurpose(StrEnum):
    AVATAR = "avatar"
    PORTFOLIO = "portfolio"
    WORKSHOP = "workshop"
    CATALOG = "catalog"
    GARMENT = "garment"
    REFERENCE = "reference"
    DOCUMENT = "document"  # CNIC, vehicle papers, licences
    BODY_PHOTO = "body_photo"
    TRYON = "tryon"
    CHAT = "chat"
    PRODUCTION = "production"
    ISSUE = "issue"
    PROOF = "proof"
    REPORT = "report"


PUBLIC_PURPOSES = {FilePurpose.AVATAR, FilePurpose.PORTFOLIO, FilePurpose.WORKSHOP, FilePurpose.CATALOG}


class StoredFile(Entity, SoftDelete):
    __tablename__ = "files"

    owner_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"), index=True)
    purpose: Mapped[FilePurpose] = mapped_column(str_enum(FilePurpose), index=True)
    storage_key: Mapped[str] = mapped_column(String(300), unique=True)
    original_name: Mapped[str] = mapped_column(String(200))
    content_type: Mapped[str] = mapped_column(String(80))
    size_bytes: Mapped[int]
    sha256: Mapped[str] = mapped_column(String(64))
    expires_at: Mapped[datetime | None] = mapped_column(index=True)
