"""AI measurement, try-on, consultation, webhooks, backups and scheduled jobs."""

import hashlib
import hmac
import json
from pathlib import Path

import httpx
import pytest

from app.ai.pose_estimation.factory import set_estimator
from app.ai.providers import llm_mock, tryon
from app.ai.providers.llm import LLMError
from app.core.config import get_settings
from app.modules.files import service as files
from app.modules.files.models import StoredFile
from app.modules.platform import webhooks
from app.workers.celery_app import JOBS, run
from tests import synthetic
from tests.helpers import photo


@pytest.fixture
def estimator():
    set_estimator(synthetic.FakeEstimator())
    yield
    set_estimator(None)


def measurement_request(world, customer, **extra):
    shirt = world.service("Shirt Stitching")
    return {
        "garment_type_id": shirt["garment_type_id"],
        "height": 175,
        "front_file_id": customer.upload("body_photo", photo(640, 960)),
        "side_file_id": customer.upload("body_photo", photo(640, 968)),
        "consent": True,
    } | extra


def test_ai_measurement_review_and_save(world, estimator):
    customer = world.customer()
    body = measurement_request(world, customer)
    assert customer.post("/ai/measurements", body | {"consent": False}, status=422)["code"] == "consent_required"
    job = customer.post("/ai/measurements", body)
    assert job["status"] == "succeeded", job["failure_reasons"]
    assert "estimates" in job["disclaimer"].lower()
    codes = {e["code"] for e in job["estimates"]}
    assert {"chest", "shoulder", "sleeve"} <= codes
    corrected = {"name": "Office Shirt Fit", "values": {"chest": 40, "neck": 15}}
    profile = customer.post(f"/ai/measurements/{job['id']}/save", corrected)
    values = {v["code"]: v["value"] for v in profile["current"]["values"]}
    assert profile["current"]["source"] == "ai" and values["chest"] == "40.0"
    other = world.customer("Someone Else")
    other.get(f"/ai/measurements/{job['id']}", status=404)
    customer.delete(f"/ai/measurements/{job['id']}/photos")
    customer.get(f"/files/{body['front_file_id']}/url", status=404)
    log = world.admin.get("/admin/ai/requests", params={"feature": "measurement"})["data"][0]
    assert log["success"] and log["provider"] == "synthetic"


def test_ai_measurement_rejects_bad_capture(world):
    set_estimator(synthetic.FakeEstimator(side_result=synthetic.front))  # not turned sideways
    try:
        customer = world.customer()
        job = customer.post("/ai/measurements", measurement_request(world, customer))
    finally:
        set_estimator(None)
    assert job["status"] == "failed" and any("sideways" in r for r in job["failure_reasons"])


def test_ai_measurement_without_a_model_fails_safely(world, monkeypatch, tmp_path):
    monkeypatch.setattr(get_settings(), "pose_model_path", tmp_path / "missing.task")
    customer = world.customer()
    job = customer.post("/ai/measurements", measurement_request(world, customer))
    assert job["status"] == "failed" and "manually" in job["failure_reasons"][0]
    errors = world.admin.get("/admin/ai/overview")["errors"]
    assert errors[0]["error_type"] == "model_unavailable"


def test_tryon_job_retry_and_delete(world, db, monkeypatch):
    customer = world.customer()
    body = {
        "person_file_id": customer.upload("tryon"),
        "garment_file_id": customer.upload("reference"),
        "consent": True,
    }

    class Failing:
        name = "failing"

        def generate(self, *_):
            raise tryon.TryOnError("timeout", "Too slow")

    monkeypatch.setattr("app.modules.virtual_tryon.service.get_tryon_provider", lambda: Failing())
    job = customer.post("/ai/tryon/jobs", body)
    assert job["status"] == "pending" and job["error"] == "Too slow"  # queued for retry
    monkeypatch.undo()
    done = customer.post("/ai/tryon/jobs", body)
    assert done["status"] == "succeeded" and done["is_demo"] and done["result_file_id"]
    customer.put(f"/ai/tryon/jobs/{done['id']}/saved", {"saved": True})
    customer.post("/customers/me/designs", {"title": "Look 1", "tryon_job_id": done["id"]})
    customer.delete(f"/ai/tryon/jobs/{done['id']}")
    assert db.get(StoredFile, done["result_file_id"]).deleted_at is not None


def test_consultation_history_limits_and_failures(world, monkeypatch):
    customer = world.customer()
    first = customer.post("/ai/consultation/messages", {"message": "Eid kurta ideas"})
    assert first["message"]["designs"][0]["fabrics"]
    cid = first["conversation"]["id"]
    customer.post("/ai/consultation/messages", {"message": "In green", "conversation_id": cid})
    assert len(customer.get(f"/ai/consultation/conversations/{cid}")["messages"]) == 4

    def refuse(self, request):
        raise LLMError("refusal", "The assistant cannot help with that request.")

    monkeypatch.setattr(llm_mock.MockLLM, "complete", refuse)
    assert customer.post("/ai/consultation/messages", {"message": "x"}, status=503)["code"] == "ai_declined"
    monkeypatch.undo()
    world.admin.put("/admin/ai/config", {"daily_consultation_limit": 2})
    customer.post("/ai/consultation/messages", {"message": "one more"}, status=429)


def test_webhooks_are_signed(world, db, monkeypatch):
    hook = world.admin.post(
        "/admin/webhooks",
        {"name": "Orders", "url": "https://partner.example.com/hooks", "events": ["order.placed"]},
    )
    customer, tailor = world.customer(), world.tailor()
    world.order(customer, workshop=tailor)
    sent = []

    def fake_post(url, content, headers, timeout):
        sent.append((url, content, headers))
        return httpx.Response(200, request=httpx.Request("POST", url))

    monkeypatch.setattr(webhooks.httpx, "post", fake_post)
    assert webhooks.deliver_pending(db) == 1
    url, content, headers = sent[0]
    expected = hmac.new(hook["secret"].encode(), content, hashlib.sha256).hexdigest()
    assert headers["X-StitchLink-Signature"] == expected
    assert json.loads(content)["event"] == "order.placed"
    rows = world.admin.get(f"/admin/webhooks/{hook['id']}/deliveries")["data"]
    assert rows[0]["status"] == "sent" and rows[0]["response_code"] == 200


def test_expired_body_photos_are_removed(world, db):
    from datetime import timedelta

    from app.core.database import utcnow

    customer = world.customer()
    file_id = customer.upload("body_photo")
    record = db.get(StoredFile, file_id)
    assert record.expires_at is not None
    record.expires_at = utcnow() - timedelta(days=1)
    db.commit()
    assert files.cleanup_expired(db) == 1


def test_backup_with_pg_dump(world, monkeypatch):
    pgserver = pytest.importorskip("pgserver")
    binary = next(Path(pgserver.__file__).parent.rglob("pg_dump*"), None)
    if binary is None:
        pytest.skip("pg_dump is not bundled")
    monkeypatch.setattr(get_settings(), "pg_dump_path", str(binary))
    monkeypatch.setattr(get_settings(), "database_url", __import__("os").environ["DATABASE_URL"])
    backup = world.admin.post("/admin/backups")
    assert backup["status"] == "completed", backup["error"]
    assert backup["size_bytes"] > 1000
    download = world.admin.get(f"/admin/backups/{backup['id']}/download")
    assert download.content.startswith(b"PGDMP")


def test_every_scheduled_job_runs(world, db):
    world.customer()
    world.tailor()
    for name in JOBS:
        if name in ("process_measurement", "process_tryon", "backup"):
            continue
        run(name)
