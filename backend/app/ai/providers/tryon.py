"""Virtual try-on provider abstraction."""

import base64
import io
from typing import Protocol

import httpx
from PIL import Image, ImageDraw

from app.core.config import get_settings


class TryOnError(Exception):
    def __init__(self, kind: str, message: str, retryable: bool = True):
        super().__init__(message)
        self.kind, self.retryable = kind, retryable


class TryOnProvider(Protocol):
    name: str

    def generate(self, person: bytes, garment: bytes) -> bytes: ...


class HttpTryOn:
    """Generic contract: multipart `person_image` + `garment_image`; the response is an image,
    or JSON with `image_base64`. Adapt this class to the chosen vendor."""

    name = "http"

    def generate(self, person: bytes, garment: bytes) -> bytes:
        settings = get_settings()
        if not settings.tryon_api_url:
            raise TryOnError("configuration", "The try-on service is not configured.", retryable=False)
        try:
            response = httpx.post(
                settings.tryon_api_url,
                files={
                    "person_image": ("person.jpg", person, "image/jpeg"),
                    "garment_image": ("garment.jpg", garment, "image/jpeg"),
                },
                headers={"Authorization": f"Bearer {settings.tryon_api_key}"},
                timeout=120,
            )
            response.raise_for_status()
            if response.headers.get("content-type", "").startswith("image/"):
                return response.content
            return base64.b64decode(response.json()["image_base64"], validate=True)
        except httpx.TimeoutException as exc:
            raise TryOnError("timeout", "The try-on service took too long.") from exc
        except httpx.HTTPStatusError as exc:
            code = exc.response.status_code
            kind = "rate_limit" if code == 429 else "provider_error"
            raise TryOnError(kind, f"The try-on service returned {code}.", code == 429 or code >= 500) from exc
        except httpx.HTTPError as exc:
            raise TryOnError("network", "The try-on service could not be reached.") from exc
        except (ValueError, KeyError) as exc:
            raise TryOnError("invalid_response", "Unexpected try-on response.") from exc


class MockTryOn:
    """Places the garment as a labelled inset so workflows can be exercised offline."""

    name = "mock"

    def generate(self, person: bytes, garment: bytes) -> bytes:
        base = Image.open(io.BytesIO(person)).convert("RGB")
        inset = Image.open(io.BytesIO(garment)).convert("RGB")
        inset.thumbnail((base.width // 3, base.height // 3))
        base.paste(inset, (base.width - inset.width - 8, 8))
        ImageDraw.Draw(base).text((8, base.height - 20), "DEMO PREVIEW - not a real try-on", fill=(122, 13, 44))
        out = io.BytesIO()
        base.save(out, format="JPEG", quality=90)
        return out.getvalue()


def get_tryon_provider() -> TryOnProvider:
    return HttpTryOn() if get_settings().tryon_provider == "http" else MockTryOn()
