"""Model independent pose representation. Any estimator that fills `PoseResult` can be plugged in."""

from dataclasses import dataclass
from typing import TYPE_CHECKING, Protocol

if TYPE_CHECKING:  # numpy ships with the optional `ai` extra
    import numpy as np

LANDMARKS = (
    "nose",
    "left_shoulder",
    "right_shoulder",
    "left_elbow",
    "right_elbow",
    "left_wrist",
    "right_wrist",
    "left_hip",
    "right_hip",
    "left_knee",
    "right_knee",
    "left_ankle",
    "right_ankle",
)


class PoseUnavailable(Exception):
    """The estimator cannot run (missing model or library)."""


@dataclass(frozen=True)
class Landmark:
    x: float  # pixels
    y: float
    visibility: float


@dataclass
class PoseResult:
    width: int
    height: int
    people: int
    landmarks: dict[str, Landmark]
    mask: "np.ndarray"  # bool, True where the person is


class PoseEstimator(Protocol):
    name: str

    def estimate(self, image: "np.ndarray") -> PoseResult:
        """`image` is RGB uint8 (height, width, 3)."""
