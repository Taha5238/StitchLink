import numpy as np
import pytest

from app.ai.geometry.shapes import ellipse_circumference, run_width, vertical_extent
from app.ai.measurement_engine.engine import MeasurementError, measure
from app.ai.pose_estimation.base import PoseResult
from app.ai.validation import capture
from tests import synthetic


def test_ellipse_circumference_of_a_circle():
    assert ellipse_circumference(20, 20) == pytest.approx(62.832, abs=0.001)
    assert ellipse_circumference(0, 20) == 0


def test_run_width_picks_the_segment_at_the_centre():
    mask = np.zeros((3, 20), dtype=bool)
    mask[1, 0:3] = True  # an arm
    mask[1, 8:14] = True  # torso
    assert run_width(mask, 1, 10) == 6
    assert run_width(mask, 1, 1) == 3
    assert run_width(mask, 0, 10) == 0 and run_width(mask, 99, 10) == 0
    assert vertical_extent(np.zeros((4, 4), dtype=bool)) is None


def test_estimates_follow_the_silhouette_geometry():
    result = measure(synthetic.front(), synthetic.side(), 175)
    scale = 175 / (synthetic.BOTTOM - synthetic.TOP + 1)
    chest = result.estimates["chest"]
    assert chest.value_cm == pytest.approx(ellipse_circumference(150 * scale, 110 * scale), abs=0.1)
    assert result.estimates["shoulder"].value_cm == pytest.approx(160 * 1.12 * scale, abs=0.1)
    assert set(result.estimates) >= {"neck", "waist", "hip", "sleeve", "length", "thigh", "trouser_length"}
    assert all(0 < e.confidence < 100 for e in result.estimates.values())
    assert result.estimates["armhole"].confidence < chest.confidence  # derived values score lower


def test_taller_person_gives_proportionally_larger_values():
    short = measure(synthetic.front(), synthetic.side(), 160).estimates["sleeve"].value_cm
    tall = measure(synthetic.front(), synthetic.side(), 180).estimates["sleeve"].value_cm
    assert tall / short == pytest.approx(180 / 160, rel=0.01)


def test_empty_silhouette_is_rejected():
    pose = synthetic.front()
    pose.mask[:] = False
    with pytest.raises(MeasurementError):
        measure(pose, synthetic.side(), 175)


def test_capture_validation():
    assert capture.pose_problems(synthetic.front(), "front") == []
    assert capture.pose_problems(synthetic.side(), "side") == []
    assert "Face the camera" in capture.pose_problems(synthetic.side(), "front")[0]
    assert "sideways" in capture.pose_problems(synthetic.front(), "side")[-1]
    nobody = PoseResult(640, 960, 0, {}, np.zeros((960, 640), dtype=bool))
    assert "No person" in capture.pose_problems(nobody, "front")[0]
    cropped = synthetic.front()
    cropped.mask[:100, 300:340] = True
    assert any("head and feet" in p for p in capture.pose_problems(cropped, "front"))


def test_image_quality():
    rng = np.random.default_rng(1)
    good = rng.integers(0, 255, (800, 600, 3), dtype=np.uint8)
    assert capture.image_quality(good) == []
    dark = np.zeros((800, 600, 3), dtype=np.uint8)
    assert any("dark" in p for p in capture.image_quality(dark))
    assert any("resolution" in p for p in capture.image_quality(good[:200, :200]))
    flat = np.full((800, 600, 3), 128, dtype=np.uint8)
    assert any("blurred" in p for p in capture.image_quality(flat))
