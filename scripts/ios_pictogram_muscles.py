"""Working-muscle masks for the older pictograms, so the app can tint them too. Offline and free.

An older pictogram is one alpha mask where the muscle is a grey fill (``MUSCLE_ALPHA``) inside an opaque body.
This finds that fill and writes it as ``<slug>.muscle.png`` next to ``<slug>.png``, the same file the one-colour
pictures have. The pictogram itself does not change. Run it again after ``ios_thumbnails.py`` draws a new one.

    uv run --project scripts --with numpy python scripts/ios_pictogram_muscles.py
"""

from __future__ import annotations

import hashlib
import json
import sys

import numpy as np
from ios_thumbnails import THUMBS, encode_thumb
from PIL import Image, ImageFilter

STYLE = "ios-pictogram-muscle"
GREY = (45, 205)  # alpha of the fill, wide enough for its texture
LEAST = 25  # pixels; less than this is a smudge


def muscle_mask(alpha: Image.Image) -> Image.Image | None:
    """The grey fill of one pictogram, or None when it has none. Soft line edges are grey too but thin."""
    a = np.asarray(alpha).astype(float)
    grey = Image.fromarray((((a >= GREY[0]) & (a <= GREY[1])) * 255).astype("uint8"))
    grey = grey.filter(ImageFilter.MedianFilter(3))
    for core in (5, 3):  # the thinner core is only for muscles too slim for the first
        found = grey.filter(ImageFilter.MinFilter(core)).filter(ImageFilter.MaxFilter(core + 2))
        region = np.asarray(found) > 0
        if region.sum() >= LEAST:
            break
    else:
        return None
    soft = np.asarray(found.filter(ImageFilter.GaussianBlur(0.7))).astype(float)
    inside = np.median(a[region])
    return Image.fromarray(np.clip(soft * np.minimum(1, a / inside), 0, 255).astype("uint8"))


def main() -> int:
    path = THUMBS / "manifest.json"
    manifest = json.loads(path.read_text())
    files = manifest["files"]
    fresh, none = {}, []
    for slug in [name for name in files if "." not in name]:
        mask = muscle_mask(Image.open(THUMBS / f"{slug}.png").getchannel("A"))
        if mask is None:
            none.append(slug)
            continue
        name = f"{slug}.muscle"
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
    path.write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{len(fresh)} muscles, {manifest['total_bytes'] // 1024} KB in all; none in: {none}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
