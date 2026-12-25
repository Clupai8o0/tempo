"""Working-muscle masks for the older pictograms, so the app can tint them too. Offline and free.

An older pictogram is one alpha mask where the muscle is a grey fill (``MUSCLE_ALPHA``) inside an opaque body.
Some equipment and a few gaps between body parts are grey too; ``ios_pictogram_equipment.json`` boxes them out,
in picture pixels.
This finds that fill and writes it as ``<slug>.muscle.png`` next to ``<slug>.png``, the same file the one-colour
pictures have. The pictogram itself does not change. Run it again after ``ios_thumbnails.py`` draws a new one.

    uv run --project scripts --with numpy python scripts/ios_pictogram_muscles.py
"""

from __future__ import annotations

import hashlib
import json
import sys
from collections.abc import Sequence
from pathlib import Path

import numpy as np
from ios_thumbnails import THUMBS, encode_thumb
from PIL import Image, ImageFilter

EQUIPMENT = Path(__file__).with_name("ios_pictogram_equipment.json")
STYLE = "ios-pictogram-muscle"
GREY = (45, 205)  # alpha of the fill, wide enough for its texture
LEAST = 25  # pixels; less than this is a smudge


def areas(region: np.ndarray) -> list[np.ndarray]:
    """The separate patches of a yes/no picture, from the top down."""
    left, found = region.copy(), []
    while left.any():
        patch = np.zeros_like(left)
        todo = [tuple(np.argwhere(left)[0])]
        left[todo[0]] = False
        while todo:
            y, x = todo.pop()
            patch[y, x] = True
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < left.shape[0] and 0 <= nx < left.shape[1] and left[ny, nx]:
                    left[ny, nx] = False
                    todo.append((ny, nx))
        found.append(patch)
    return found


def patches(alpha: Image.Image, boxes: Sequence[Sequence[int]] = ()) -> list[np.ndarray]:
    """Every grey patch outside ``boxes``. Soft line edges are grey too, but too thin to count."""
    a = np.asarray(alpha)
    fill = (a >= GREY[0]) & (a <= GREY[1])
    for left, top, right, bottom in boxes:
        if not fill[top : bottom + 1, left : right + 1].any():
            raise ValueError(f"nothing grey in box {left}, {top}, {right}, {bottom}")
        fill[top : bottom + 1, left : right + 1] = False
    grey = Image.fromarray((fill * 255).astype("uint8"))
    grey = grey.filter(ImageFilter.MedianFilter(3))
    region = np.zeros(a.shape, bool)
    for core in (5, 3):  # the thinner core is for muscles too slim for the first
        kept = grey.filter(ImageFilter.MinFilter(core))
        solid = np.asarray(kept.filter(ImageFilter.MaxFilter(core))) > 0
        wide = np.asarray(kept.filter(ImageFilter.MaxFilter(core + 2))) > 0
        for patch in areas(wide):
            if (patch & solid).sum() >= LEAST and not (patch & region).any():
                region |= patch
    return areas(region)


def muscle_mask(alpha: Image.Image, boxes: Sequence[Sequence[int]] = ()) -> Image.Image | None:
    """The muscle of one pictogram, or None. ``boxes`` (left, top, right, bottom) hold equipment drawn in grey."""
    found = patches(alpha, boxes)
    if not found:
        return None
    a, region = np.asarray(alpha).astype(float), np.any(found, axis=0)
    shape = Image.fromarray((region * 255).astype("uint8"))
    soft = np.asarray(shape.filter(ImageFilter.GaussianBlur(0.7))).astype(float)
    inside = np.median(a[region])
    return Image.fromarray(np.clip(soft * np.minimum(1, a / inside), 0, 255).astype("uint8"))


def main() -> int:
    path = THUMBS / "manifest.json"
    manifest = json.loads(path.read_text())
    files = manifest["files"]
    equipment = json.loads(EQUIPMENT.read_text())
    fresh, none = {}, []
    for slug in [name for name in files if "." not in name]:
        name = f"{slug}.muscle"
        try:
            mask = muscle_mask(
                Image.open(THUMBS / f"{slug}.png").getchannel("A"), equipment.get(slug, ())
            )
        except ValueError as fault:
            raise ValueError(f"{slug}: {fault}") from fault
        if mask is None:
            none.append(slug)
            files.pop(name, None)
            continue
        data = fresh[name] = encode_thumb(mask)
        files[name] = {
            "bytes": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "style": STYLE,
        }
    manifest["files"] = dict(sorted(files.items()))
    manifest["count"] = len(files)
    manifest["total_bytes"] = sum(f["bytes"] for f in files.values())
    if manifest["total_bytes"] > manifest["budget_bytes"]:
        print("over budget, nothing changed", file=sys.stderr)
        return 1
    for name, data in fresh.items():
        (THUMBS / f"{name}.png").write_bytes(data)
    for slug in none:
        (THUMBS / f"{slug}.muscle.png").unlink(missing_ok=True)
    path.write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{len(fresh)} muscles, {manifest['total_bytes'] // 1024} KB in all; none in: {none}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
