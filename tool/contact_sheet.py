"""Lay screenshots out in a labelled grid, like the design collages.

python tool/contact_sheet.py <output.png> <screenshot.png> [<screenshot.png> ...]
"""

import sys
from pathlib import Path

from PIL import Image, ImageDraw

GAP, LABEL = 12, 22
# (columns, cell width) for phone and desktop screenshots.
PHONE, DESKTOP = (5, 300), (2, 780)


def main() -> None:
    target, files = Path(sys.argv[1]), [Path(name) for name in sys.argv[2:]]
    opened = [(path.stem, Image.open(path).convert("RGB")) for path in files]
    limit, width = DESKTOP if opened[0][1].width > 1000 else PHONE
    images = [
        (name, image.resize((width, round(image.height * width / image.width)), Image.LANCZOS))
        for name, image in opened
    ]
    height = max(image.height for _, image in images) + LABEL
    columns = min(limit, len(images))
    rows = (len(images) + columns - 1) // columns
    sheet = Image.new("RGB", (columns * (width + GAP) + GAP, rows * (height + GAP) + GAP), (200, 190, 190))
    draw = ImageDraw.Draw(sheet)
    for index, (name, image) in enumerate(images):
        x = GAP + (index % columns) * (width + GAP)
        y = GAP + (index // columns) * (height + GAP)
        sheet.paste(image, (x, y))
        draw.text((x + 4, y + image.height + 4), name, fill=(0, 0, 0))
    sheet.save(target)
    print(target, sheet.size)


if __name__ == "__main__":
    main()
