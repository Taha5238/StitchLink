"""Download the MediaPipe Pose Landmarker model (about 9 MB) used by AI measurement.

python scripts/download_models.py
"""

import sys
from pathlib import Path

import httpx

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app.core.config import get_settings  # noqa: E402

URL = (
    "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_full/"
    "float16/latest/pose_landmarker_full.task"
)


def main() -> None:
    target = get_settings().pose_model_path
    if target.is_file():
        print(f"Already present: {target}")
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_suffix(".part")
    with httpx.stream("GET", URL, follow_redirects=True, timeout=120) as response:
        response.raise_for_status()
        with temporary.open("wb") as out:
            for chunk in response.iter_bytes():
                out.write(chunk)
    temporary.replace(target)
    print(f"Saved {target} ({target.stat().st_size:,} bytes)")


if __name__ == "__main__":
    main()
