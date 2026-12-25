"""One-colour exercise pictures for the iPhone app: a realistic figure and its equipment as two masks.
**Offline only; drawing costs money** (about $0.011 a picture, counted by ``media-gen``).

Each move with a pose in ``ios_solid_poses.json`` gets one master in
``packages/catalog/art/masters/solid/`` (git-ignored) and two alpha-only PNGs in ``v1/thumbs``:
``<slug>.solid.png`` is the person and ``<slug>.kit.png`` the equipment (left out when there is none).
The app tints them separately. They replace the old ``<slug>.png``. Moves without a pose keep their old pictogram.

    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --draw            # missing ones
    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --draw --redo a,b # again
    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --install         # into v1/thumbs
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from ios_thumbnails import MASTERS, THUMBS, encode_thumb, load_moves
from PIL import Image

POSES = Path(__file__).with_name("ios_solid_poses.json")
SOLID = MASTERS / "solid"
STYLE = "ios-6-solid"
PX = 192
MARGIN = 0.06
KIT_MIN = 0.002  # less equipment than this share of the picture is noise

PROMPT = (
    "Flat two-colour illustration of one adult athlete, {pose}. The ENTIRE person is one single flat "
    "solid colour: coral red #F4604C. Head, hair, face, neck, arms, hands, t-shirt, knee-length "
    "shorts, legs and shoes are all exactly the same coral, like a cut paper figure traced from a "
    "photograph. No skin tone, no separate clothing colours, no facial features, no shading, no "
    "gradients, no texture, no outlines. Realistic adult body proportions, natural outline, short "
    "hair, hands and shoes readable from the shape alone. Two arms, two legs. Only where one body part "
    "overlaps another, separate them with a thin clean gap line in the background colour, as few lines "
    "as possible. All equipment is one flat dark charcoal #3A3F44. Background is one perfectly flat "
    "cream #FDF1E1, no shadow, no floor, no text. Whole body and all equipment in frame, centred, with "
    "even space around."
)


def draw(slug: str, pose: str) -> str | None:
    """Draws one master. Returns what went wrong, or None."""
    SOLID.mkdir(parents=True, exist_ok=True)
    target = SOLID / f"{slug}.png"
    fresh = SOLID / f"{slug}.new.png"
    fresh.unlink(missing_ok=True)
    command = ["media-gen", "image", PROMPT.format(pose=pose), "--provider", "gpt"]
    command += ["--quality", "low", "--aspect", "1:1", "--out", str(fresh)]
    done = subprocess.run(command, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    if done.returncode or not fresh.exists():
        return f"{slug}: {(done.stdout or done.stderr)[-300:]}"
    fresh.replace(target)
    return None


def split(image: Image.Image) -> tuple[np.ndarray, np.ndarray]:
    """How much of each pixel is person and how much is equipment, 0 to 1."""
    a = np.asarray(image.convert("RGB")).astype(float)
    paper = np.median(np.concatenate([a[:24].reshape(-1, 3), a[-24:].reshape(-1, 3)]), 0)
    red = a[..., 0] - a[..., 2] > 120
    dark = a.sum(2) < 260
    if not red.any():
        raise ValueError("no coral person in the picture")
    person = np.median(a[red], 0)
    kit = np.median(a[dark], 0) if dark.mean() > KIT_MIN else np.array([58.0, 63.0, 68.0])
    mix = np.stack([person - paper, kit - paper], 1)
    share = np.clip(((a - paper) @ np.linalg.pinv(mix).T - 0.12) / 0.76, 0, 1)
    share /= np.maximum(share.sum(2, keepdims=True), 1)
    return share[..., 0], share[..., 1] if dark.mean() > KIT_MIN else np.zeros(red.shape)


def masks(image: Image.Image) -> tuple[Image.Image, Image.Image | None]:
    """Person and equipment, cropped to the same square around both."""
    person, kit = split(image)
    ys, xs = np.where(person + kit > 0.3)
    side = round(max(np.ptp(ys), np.ptp(xs)) * (1 + 2 * MARGIN))
    top = (ys.min() + ys.max()) // 2 - side // 2
    left = (xs.min() + xs.max()) // 2 - side // 2

    def cut(share: np.ndarray) -> Image.Image:
        whole = Image.fromarray((share * 255).astype("uint8"))
        square = whole.crop((left, top, left + side, top + side))
        return square.resize((PX, PX), Image.LANCZOS)

    return cut(person), cut(kit) if kit.any() else None


def install(slugs: list[str]) -> int:
    """Puts the masks in place of the old pictograms and brings the manifest in line.

    Everything is made and weighed first, so a bad picture or a set over budget changes nothing.
    """
    path = THUMBS / "manifest.json"
    manifest = json.loads(path.read_text())
    files = manifest["files"]
    fresh: dict[str, bytes] = {}
    gone: list[str] = []
    for slug in slugs:
        person, kit = masks(Image.open(SOLID / f"{slug}.png"))
        for name, mask in ((slug, None), (f"{slug}.solid", person), (f"{slug}.kit", kit)):
            if mask is None:
                gone.append(name)
                files.pop(name, None)
                continue
            data = fresh[name] = encode_thumb(mask)
            digest = hashlib.sha256(data).hexdigest()
            files[name] = {"bytes": len(data), "sha256": digest, "style": STYLE}
    manifest["files"] = dict(sorted(files.items()))
    manifest["count"] = len(files)
    manifest["total_bytes"] = sum(f["bytes"] for f in files.values())
    if manifest["total_bytes"] > manifest["budget_bytes"]:
        print(f"over budget at {manifest['total_bytes'] // 1024} KB, nothing changed", file=sys.stderr)
        return 1
    for name, data in fresh.items():
        (THUMBS / f"{name}.png").write_bytes(data)
    for name in gone:
        (THUMBS / f"{name}.png").unlink(missing_ok=True)
    path.write_text(json.dumps(manifest, indent=1) + "\n")
    print(f"{len(slugs)} moves in, {manifest['total_bytes'] // 1024} KB in all")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--draw", action="store_true")
    parser.add_argument("--redo", default="", help="slugs to draw again, with commas between")
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    poses = json.loads(POSES.read_text())
    unknown = set(poses) - {m["slug"] for m in load_moves()}
    if unknown:
        parser.error(f"not in the catalogue: {', '.join(sorted(unknown))}")
    redo = {s for s in args.redo.split(",") if s}
    if redo - set(poses):
        parser.error(f"no pose for: {', '.join(sorted(redo - set(poses)))}")
    problems = []
    if args.draw:
        todo = [s for s in poses if s in redo or not (redo or (SOLID / f"{s}.png").exists())]
        print(f"drawing {len(todo)}, about ${len(todo) * 0.0115:.2f}")
        with ThreadPoolExecutor(8) as pool:
            problems = [p for p in pool.map(lambda s: draw(s, poses[s]), todo) if p]
        print("\n".join(problems), file=sys.stderr)
    if args.install:
        return install([s for s in poses if (SOLID / f"{s}.png").exists()]) or bool(problems)
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
