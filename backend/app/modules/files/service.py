"""Upload validation, private storage, access control and signed download URLs."""

import hashlib
import io
import uuid
import warnings
from datetime import timedelta

from PIL import Image, ImageOps, UnidentifiedImageError
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.database import utcnow
from app.core.errors import Forbidden, Invalid, NotFound
from app.core.security import digest, digest_matches
from app.modules.files.models import PUBLIC_PURPOSES, FilePurpose, StoredFile
from app.modules.users.models import AccountType, User
from app.storage.base import get_storage

MB = 1024 * 1024
MAX_PIXELS = 40_000_000
IMAGE_FORMATS = {"JPEG": ("image/jpeg", "jpg"), "PNG": ("image/png", "png"), "WEBP": ("image/webp", "webp")}
PDF_PURPOSES = {FilePurpose.DOCUMENT, FilePurpose.CHAT, FilePurpose.ISSUE, FilePurpose.REPORT}
SIZE_LIMITS = {FilePurpose.DOCUMENT: 5 * MB, FilePurpose.AVATAR: 5 * MB}
DEFAULT_LIMIT = 10 * MB


def size_limit(purpose: FilePurpose) -> int:
    return SIZE_LIMITS.get(purpose, DEFAULT_LIMIT)


def _sanitize(data: bytes, purpose: FilePurpose) -> tuple[bytes, str, str]:
    """Verify the real content type and strip metadata (location EXIF) from images."""
    if data.startswith(b"%PDF-"):
        if purpose not in PDF_PURPOSES:
            raise Invalid("Only JPG, PNG or WebP images are allowed here.", code="bad_file_type")
        return data, "application/pdf", "pdf"
    try:
        with warnings.catch_warnings():
            warnings.simplefilter("error", Image.DecompressionBombWarning)
            image = Image.open(io.BytesIO(data))
            fmt = image.format
            if fmt not in IMAGE_FORMATS:
                raise Invalid("Supported formats: JPG, PNG, WebP.", code="bad_file_type")
            if image.width * image.height > MAX_PIXELS:
                raise Invalid("The image resolution is too large.", code="file_too_large")
            image = ImageOps.exif_transpose(image)
            if fmt == "JPEG" and image.mode not in ("RGB", "L"):
                image = image.convert("RGB")
            out = io.BytesIO()
            image.save(out, format=fmt, **({"quality": 90} if fmt != "PNG" else {}))
    except (
        UnidentifiedImageError,
        OSError,
        SyntaxError,
        ValueError,
        Image.DecompressionBombError,
        Image.DecompressionBombWarning,
    ) as exc:
        raise Invalid("The file is not a readable image or PDF.", code="bad_file_type") from exc
    content_type, ext = IMAGE_FORMATS[fmt]
    return out.getvalue(), content_type, ext


def store(db: Session, owner_id: uuid.UUID | None, purpose: FilePurpose, name: str, data: bytes) -> StoredFile:
    """Validate and persist bytes. The caller commits."""
    if not data:
        raise Invalid("The file is empty.", code="bad_file_type")
    if len(data) > size_limit(purpose):
        raise Invalid(f"The file is larger than {size_limit(purpose) // MB} MB.", code="file_too_large")
    clean, content_type, ext = _sanitize(data, purpose)
    now = utcnow()
    file_id = uuid.uuid4()
    key = f"{purpose.value}/{now:%Y/%m}/{file_id.hex}.{ext}"
    get_storage().put(key, clean, content_type)
    expires = None
    if purpose in (FilePurpose.BODY_PHOTO,):
        expires = now + timedelta(days=get_settings().body_photo_retention_days)
    record = StoredFile(
        id=file_id,
        owner_id=owner_id,
        purpose=purpose,
        storage_key=key,
        original_name=(name or f"upload.{ext}")[-200:],
        content_type=content_type,
        size_bytes=len(clean),
        sha256=hashlib.sha256(clean).hexdigest(),
        expires_at=expires,
    )
    db.add(record)
    db.flush()
    return record


def get_file(db: Session, file_id: uuid.UUID) -> StoredFile:
    record = db.get(StoredFile, file_id)
    if record is None or record.deleted_at:
        raise NotFound("File was not found.")
    return record


def claim_file(db: Session, file_id: uuid.UUID, user: User, *purposes: FilePurpose) -> StoredFile:
    """A client may only attach files it uploaded itself, for a compatible purpose."""
    record = db.get(StoredFile, file_id)
    if record is None or record.deleted_at or record.owner_id != user.id:
        raise Invalid("The attached file was not found.", code="bad_file")
    if purposes and record.purpose not in purposes:
        raise Invalid("This file was uploaded for a different purpose.", code="bad_file")
    return record


def read_bytes(record: StoredFile) -> bytes:
    return get_storage().get(record.storage_key)


# ---------------------------------------------------------------- access control

_ADMIN_ACCESS: dict[FilePurpose, tuple[str, ...]] = {
    FilePurpose.DOCUMENT: ("tailors:read", "riders:read"),
    FilePurpose.GARMENT: ("orders:read",),
    FilePurpose.REFERENCE: ("orders:read",),
    FilePurpose.PRODUCTION: ("orders:read",),
    FilePurpose.ISSUE: ("orders:read", "support:read"),
    FilePurpose.PROOF: ("orders:read", "operations:read"),
    FilePurpose.REPORT: ("reports:read",),
    # Body photos, try-on photos and private chat attachments are not browsable by staff.
}


def _order_participant(db: Session, user: User, order_id: uuid.UUID) -> bool:
    from app.modules.assignments.models import ACTIVE_ASSIGNMENT, Assignment
    from app.modules.customers.models import Customer
    from app.modules.logistics.models import OPEN_TASK, DeliveryTask
    from app.modules.orders.models import Order
    from app.modules.riders.models import Rider
    from app.modules.tailors.models import Tailor, Workshop

    order = db.get(Order, order_id)
    if user.account_type == AccountType.CUSTOMER:
        return db.get(Customer, order.customer_id).user_id == user.id
    if user.account_type == AccountType.TAILOR:
        stmt = select(Workshop.id).join(Tailor, Tailor.id == Workshop.tailor_id).where(Tailor.user_id == user.id)
        workshop_id = db.scalar(stmt)
        if workshop_id is None:
            return False
        if order.workshop_id == workshop_id:
            return True
        return (
            db.scalar(
                select(Assignment.id)
                .where(
                    Assignment.order_id == order_id,
                    Assignment.workshop_id == workshop_id,
                    Assignment.status.in_(ACTIVE_ASSIGNMENT),
                )
                .limit(1)
            )
            is not None
        )
    if user.account_type == AccountType.RIDER:
        return (
            db.scalar(
                select(DeliveryTask.id)
                .join(Rider, Rider.id == DeliveryTask.rider_id)
                .where(
                    DeliveryTask.order_id == order_id, Rider.user_id == user.id, DeliveryTask.status.in_(OPEN_TASK)
                )
                .limit(1)
            )
            is not None
        )
    return False


def can_access(db: Session, user: User, record: StoredFile) -> bool:
    if record.owner_id == user.id or record.purpose in PUBLIC_PURPOSES:
        return True
    if user.account_type == AccountType.ADMIN:
        if user.permission_codes.intersection(_ADMIN_ACCESS.get(record.purpose, ())):
            return True
    from app.modules.logistics.models import DeliveryTask
    from app.modules.messaging.models import ChatMessage, ConversationParticipant
    from app.modules.orders.models import OrderImage
    from app.modules.support.models import SupportTicket, TicketAttachment, TicketMessage
    from app.modules.virtual_tryon.models import TryOnOutfit

    if db.scalar(select(TryOnOutfit.id).where(TryOnOutfit.image_file_id == record.id).limit(1)):
        return True
    shared_in_chat = db.scalar(
        select(ChatMessage.id)
        .join(ConversationParticipant, ConversationParticipant.conversation_id == ChatMessage.conversation_id)
        .where(ChatMessage.file_id == record.id, ConversationParticipant.user_id == user.id)
        .limit(1)
    )
    if shared_in_chat:
        return True
    ticket_owner = db.scalar(
        select(SupportTicket.user_id)
        .join(TicketMessage, TicketMessage.ticket_id == SupportTicket.id)
        .join(TicketAttachment, TicketAttachment.message_id == TicketMessage.id)
        .where(TicketAttachment.file_id == record.id)
        .limit(1)
    )
    if ticket_owner and (ticket_owner == user.id or "support:read" in user.permission_codes):
        return True
    order_ids = set(db.scalars(select(OrderImage.order_id).where(OrderImage.file_id == record.id)))
    order_ids |= set(db.scalars(select(DeliveryTask.order_id).where(DeliveryTask.proof_file_id == record.id)))
    return any(_order_participant(db, user, order_id) for order_id in order_ids)


def signed_path(record: StoredFile) -> tuple[str, int]:
    seconds = get_settings().signed_url_seconds
    direct = get_storage().presigned_url(record.storage_key, seconds)
    if direct:
        return direct, seconds
    expires = int(utcnow().timestamp()) + seconds
    settings = get_settings()
    url = (
        f"{settings.public_base_url}{settings.api_prefix}/files/{record.id}/content"
        f"?expires={expires}&signature={digest(f'file:{record.id}:{expires}')}"
    )
    return url, seconds


def verify_signature(file_id: uuid.UUID, expires: int, signature: str) -> None:
    if expires < utcnow().timestamp() or not digest_matches(f"file:{file_id}:{expires}", signature):
        raise Forbidden("This download link is invalid or has expired.", code="bad_signature")


# ---------------------------------------------------------------- removal


def remove(db: Session, record: StoredFile) -> None:
    get_storage().delete(record.storage_key)
    record.deleted_at = utcnow()


def purge_private_files(db: Session, owner_id: uuid.UUID) -> None:
    purposes = (FilePurpose.AVATAR, FilePurpose.BODY_PHOTO, FilePurpose.TRYON, FilePurpose.DOCUMENT)
    for record in db.scalars(
        select(StoredFile).where(
            StoredFile.owner_id == owner_id, StoredFile.purpose.in_(purposes), StoredFile.deleted_at.is_(None)
        )
    ):
        remove(db, record)


def cleanup_expired(db: Session) -> int:
    rows = db.scalars(
        select(StoredFile).where(StoredFile.expires_at <= utcnow(), StoredFile.deleted_at.is_(None)).limit(500)
    ).all()
    for record in rows:
        remove(db, record)
    db.commit()
    return len(rows)
