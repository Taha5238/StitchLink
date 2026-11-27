"""Estimate body measurements from a front and a side pose, calibrated with the customer's height.

These are estimates. Single-camera photos cannot give tape-measure accuracy, so every value carries a
confidence and must be reviewed by the customer (and confirmed by the tailor).
Level fractions and correction factors are anthropometric approximations; tune them against measured
samples before relying on them.
"""

from dataclasses import dataclass, field

from app.ai.geometry.shapes import distance, ellipse_circumference, extreme_width, vertical_extent
from app.ai.pose_estimation.base import PoseResult


@dataclass(frozen=True)
class Calibration:
    chest_level: float = 0.28  # fraction of the shoulder-to-hip distance below the shoulders
    waist_level: float = 0.70
    neck_band: tuple[float, float] = (-0.22, -0.08)
    hip_band: tuple[float, float] = (-0.05, 0.18)
    thigh_level: float = 0.22  # fraction of hip-to-knee below the hips
    shoulder_factor: float = 1.12  # joint centres sit inside the outer shoulder points
    sleeve_factor: float = 1.04
    torso_cap: float = 1.08  # chest silhouette cannot exceed this multiple of shoulder joint span
    armhole_ratio: float = 0.45  # of chest circumference


@dataclass(frozen=True)
class Estimate:
    value_cm: float
    confidence: float  # 0-100


@dataclass
class Measured:
    estimates: dict[str, Estimate] = field(default_factory=dict)
    warnings: list[str] = field(default_factory=list)

    @property
    def confidence(self) -> float:
        values = [e.confidence for e in self.estimates.values()]
        return round(sum(values) / len(values), 1) if values else 0.0


class MeasurementError(Exception):
    pass


# Plausible adult / child ranges in centimetres; values outside are discarded as detection errors.
RANGES = {
    "neck": (22, 60),
    "shoulder": (25, 65),
    "chest": (50, 170),
    "waist": (45, 170),
    "hip": (55, 175),
    "sleeve": (30, 85),
    "length": (35, 110),
    "armhole": (22, 75),
    "thigh": (25, 100),
    "trouser_length": (50, 130),
}
METHOD_WEIGHT = {"direct": 0.92, "ellipse": 0.84, "derived": 0.6}


class _Frame:
    """One photo with its own pixel scale, derived from the head-to-heel silhouette height."""

    def __init__(self, pose: PoseResult, height_cm: float):
        extent = vertical_extent(pose.mask)
        if extent is None or extent[1] - extent[0] < 50:
            raise MeasurementError("The body outline is too small to measure.")
        self.pose = pose
        self.top, self.bottom = extent
        self.pixels = self.bottom - self.top + 1
        self.scale = height_cm / self.pixels  # cm per pixel

    def y(self, *names: str) -> float:
        points = [self.pose.landmarks[n] for n in names]
        best = max(p.visibility for p in points)
        chosen = [p for p in points if p.visibility >= best - 0.2]
        return sum(p.y for p in chosen) / len(chosen)

    def x(self, *names: str) -> float:
        points = [self.pose.landmarks[n] for n in names]
        return sum(p.x for p in points) / len(points)

    def at_same_height(self, other: "_Frame", other_row: float) -> float:
        """Map a row of another photo to the equivalent body height in this one."""
        return self.top + (other_row - other.top) / other.pixels * self.pixels


def _visibility(pose: PoseResult, *names: str) -> float:
    return min(pose.landmarks[n].visibility for n in names)


def measure(
    front: PoseResult, side: PoseResult, height_cm: float, calibration: Calibration = Calibration()
) -> Measured:
    c = calibration
    f, s = _Frame(front, height_cm), _Frame(side, height_cm)
    marks = front.landmarks
    shoulders = ("left_shoulder", "right_shoulder")
    hips = ("left_hip", "right_hip")
    shoulder_y, hip_y = f.y(*shoulders), f.y(*hips)
    torso = hip_y - shoulder_y
    if torso <= 0:
        raise MeasurementError("The pose could not be read. Stand upright and retake the photos.")
    front_x = f.x(*shoulders, *hips)
    side_x = s.x(*shoulders, *hips)
    span = distance(marks["left_shoulder"], marks["right_shoulder"])
    result = Measured()
    torso_visibility = _visibility(front, *shoulders, *hips)

    def add(code: str, value_cm: float, visibility: float, method: str) -> None:
        low, high = RANGES[code]
        if not low <= value_cm <= high:
            result.warnings.append(f"The {code.replace('_', ' ')} estimate was unreliable. Measure it by tape.")
            return
        confidence = round(100 * max(0.0, min(1.0, visibility)) * METHOD_WEIGHT[method], 1)
        result.estimates[code] = Estimate(round(value_cm, 1), confidence)

    def girth(
        code: str,
        front_top: float,
        front_bottom: float,
        pick=max,
        cap: float | None = None,
        center: float = front_x,
        visibility: float = torso_visibility,
    ) -> None:
        width = extreme_width(front.mask, front_top, front_bottom, center, pick) * f.scale
        if cap:
            width = min(width, cap * f.scale)
        depth = (
            extreme_width(
                side.mask, s.at_same_height(f, front_top), s.at_same_height(f, front_bottom), side_x, pick
            )
            * s.scale
        )
        add(code, ellipse_circumference(width, depth), visibility, "ellipse")

    chest_row = shoulder_y + c.chest_level * torso
    waist_row = shoulder_y + c.waist_level * torso
    girth("chest", chest_row, chest_row, cap=span * c.torso_cap)
    girth("waist", waist_row, waist_row, cap=span * c.torso_cap)
    girth("hip", hip_y + c.hip_band[0] * torso, hip_y + c.hip_band[1] * torso)
    girth("neck", shoulder_y + c.neck_band[0] * torso, shoulder_y + c.neck_band[1] * torso, pick=min)
    knee_y = f.y("left_knee", "right_knee")
    thigh_row = hip_y + c.thigh_level * (knee_y - hip_y)
    girth(
        "thigh",
        thigh_row,
        thigh_row,
        center=marks["left_hip"].x,
        visibility=_visibility(front, "left_hip", "left_knee"),
    )

    add("shoulder", span * c.shoulder_factor * f.scale, _visibility(front, *shoulders), "direct")
    arms = []
    for side_name in ("left", "right"):
        joints = [f"{side_name}_{j}" for j in ("shoulder", "elbow", "wrist")]
        length = distance(marks[joints[0]], marks[joints[1]]) + distance(marks[joints[1]], marks[joints[2]])
        arms.append((_visibility(front, *joints), length))
    visibility, arm = max(arms)
    add("sleeve", arm * c.sleeve_factor * f.scale, visibility, "direct")
    add("length", (torso * 1.2) * f.scale, torso_visibility, "direct")
    ankle_y = f.y("left_ankle", "right_ankle")
    add(
        "trouser_length",
        (ankle_y - waist_row) * f.scale,
        _visibility(front, "left_ankle", "right_ankle"),
        "direct",
    )
    if chest := result.estimates.get("chest"):
        add("armhole", chest.value_cm * c.armhole_ratio, chest.confidence / 100, "derived")
    chest, waist = result.estimates.get("chest"), result.estimates.get("waist")
    if chest and waist and not 0.6 <= waist.value_cm / chest.value_cm <= 1.35:
        result.warnings.append("Chest and waist look inconsistent. Please check them by tape.")
    return result
