"""Reject captures that cannot give usable estimates. Messages are shown to the customer."""

from math import atan2, degrees

from app.ai.geometry.shapes import vertical_extent
from app.ai.pose_estimation.base import LANDMARKS, PoseResult

MIN_SHORT_SIDE = 480
BRIGHTNESS = (45.0, 225.0)
MIN_CONTRAST = 18.0
MIN_SHARPNESS = 12.0  # variance of the Laplacian
MIN_VISIBILITY = 0.5
MAX_TILT_DEGREES = 8.0
MIN_BODY_FRACTION = 0.55  # the person should fill most of the frame height


def image_quality(image) -> list[str]:
    import numpy as np

    problems = []
    height, width = image.shape[:2]
    if min(height, width) < MIN_SHORT_SIDE:
        problems.append("The photo resolution is too low.")
    gray = image[..., 0] * 0.299 + image[..., 1] * 0.587 + image[..., 2] * 0.114
    mean = float(gray.mean())
    if mean < BRIGHTNESS[0]:
        problems.append("The photo is too dark. Use good lighting.")
    elif mean > BRIGHTNESS[1]:
        problems.append("The photo is overexposed. Reduce direct light.")
    if float(gray.std()) < MIN_CONTRAST:
        problems.append("You do not stand out from the background. Use a plain, contrasting background.")
    center = gray[1:-1, 1:-1]
    laplacian = gray[:-2, 1:-1] + gray[2:, 1:-1] + gray[1:-1, :-2] + gray[1:-1, 2:] - 4 * center
    if center.size and float(np.var(laplacian)) < MIN_SHARPNESS:
        problems.append("The photo is blurred. Hold the camera steady.")
    return problems


def _tilt(a, b) -> float:
    angle = abs(degrees(atan2(b.y - a.y, b.x - a.x)))
    return min(angle, 180 - angle)


def pose_problems(pose: PoseResult, view: str) -> list[str]:
    """`view` is "front" or "side"."""
    label = "front photo" if view == "front" else "side photo"
    if pose.people == 0:
        return [f"No person was detected in the {label}."]
    if pose.people > 1:
        return [f"Only one person may appear in the {label}."]
    needed = LANDMARKS
    if view == "side":
        # One side of the body is hidden in profile; require the clearer side only.
        needed = ("nose", "shoulder", "hip", "knee", "ankle")
    hidden = []
    for name in needed:
        options = (
            [pose.landmarks.get(name)]
            if name == "nose" or view == "front"
            else [pose.landmarks.get(f"left_{name}"), pose.landmarks.get(f"right_{name}")]
        )
        if max((p.visibility for p in options if p), default=0) < MIN_VISIBILITY:
            hidden.append(name.replace("_", " "))
    if hidden:
        return [f"Your full body must be visible in the {label} (not clear: {', '.join(hidden)})."]
    extent = vertical_extent(pose.mask)
    if extent is None:
        return [f"Your body outline could not be found in the {label}."]
    top, bottom = extent
    problems = []
    if top <= 1 or bottom >= pose.height - 2:
        problems.append(f"Keep your head and feet inside the frame in the {label}.")
    body = bottom - top
    if body < pose.height * MIN_BODY_FRACTION:
        problems.append(f"Move closer so your body fills more of the {label}.")
    left, right = pose.landmarks["left_shoulder"], pose.landmarks["right_shoulder"]
    spread = abs(left.x - right.x) / max(body, 1)
    if view == "front":
        if spread < 0.13:
            problems.append("Face the camera directly for the front photo.")
        else:
            hips = (pose.landmarks["left_hip"], pose.landmarks["right_hip"])
            if max(_tilt(left, right), _tilt(*hips)) > MAX_TILT_DEGREES:
                problems.append("Stand straight with your weight on both feet.")
    elif spread > 0.10:
        problems.append("Turn fully sideways for the side photo.")
    return problems


def arm_warnings(front: PoseResult) -> list[str]:
    """Arms touching the torso widen the silhouette and make chest and waist less reliable."""
    marks = front.landmarks
    hip_center = (marks["left_hip"].x + marks["right_hip"].x) / 2
    shoulder_span = abs(marks["left_shoulder"].x - marks["right_shoulder"].x)
    close = any(abs(marks[f"{s}_wrist"].x - hip_center) < shoulder_span * 0.55 for s in ("left", "right"))
    return ["Hold your arms slightly away from your body for better accuracy."] if close else []
