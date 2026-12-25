"""One-colour exercise pictures for the iPhone app: a realistic figure, its equipment and the working muscle as masks.
**Offline only; drawing costs money** (about $0.011 a picture and $0.041 a muscle, counted by ``media-gen``).

Each move with a pose in ``ios_solid_poses.json`` gets one master in
``packages/catalog/art/masters/solid/`` (git-ignored), a copy of it with the muscle in
``ios_solid_muscles.json`` painted blue (``masters/solid-muscle/``), and alpha-only PNGs in ``v1/thumbs``:
``<slug>.solid.png`` is the whole person, ``<slug>.kit.png`` the equipment (left out when there is none) and
``<slug>.muscle.png`` the muscle, which goes on top of the person. The app tints each one. They replace the old ``<slug>.png``. Moves without a pose keep their old pictogram.

    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --draw            # missing ones
    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --draw --redo a,b # again
    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --muscles         # missing ones, also --redo
    uv run --project scripts --with numpy python scripts/ios_solid_pictures.py --install         # into v1/thumbs

``--limit N`` draws at most N pictures of each kind, for a day's portion under the spending limit.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from collections.abc import Callable
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from ios_thumbnails import MASTERS, THUMBS, encode_thumb, load_moves
from PIL import Image

POSES = Path(__file__).with_name("ios_solid_poses.json")
MUSCLES = Path(__file__).with_name("ios_solid_muscles.json")
SOLID = MASTERS / "solid"
BLUE = MASTERS / "solid-muscle"
STYLE = "ios-6-solid"
PX = 192
MARGIN = 0.06
KIT_MIN = 0.002  # less equipment than this share of the picture is noise
SAME_OUTLINE = (
    0.93  # the muscle copy has to be the same drawing, or the muscle lands beside the body
)
MUSCLE_MIN = 0.01  # of the person; less than this cannot be seen in a list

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

MUSCLE_PROMPT = (
    "Exactly the same picture as the reference: same pose, outline, size, position, equipment, colours, "
    "background and thin cream gap lines. Change one thing only: colour the working muscle, {muscle}, as one "
    "flat solid pure blue #2456FF area on the body. It has the true anatomical shape of that muscle, as in an "
    "anatomy chart, large enough to see at a glance and never a thin strip: about half as wide as the body part it "
    "lies on, or wider. It has crisp smooth edges and is drawn over the clothing as if the "
    "clothing were not there, fully inside the body outline. Everything else on the person stays one flat coral "
    "#F4604C. No other blue, no shading, no gradients, no outlines, no text."
)


def draw(slug: str, prompt: str, folder: Path, ref: Path | None = None) -> str | None:
    """Draws one master. Returns what went wrong, or None."""
    folder.mkdir(parents=True, exist_ok=True)
    target = folder / f"{slug}.png"
    fresh = folder / f"{slug}.new.png"
    fresh.unlink(missing_ok=True)
    command = ["media-gen", "image", prompt, "--provider", "gpt"]
    command += ["--quality", "low", "--aspect", "1:1", "--out", str(fresh)]
    if ref:
        command += ["--ref", str(ref)]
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


def muscle_share(painted: Image.Image, person: np.ndarray, kit: np.ndarray) -> np.ndarray:
    """How much of each pixel of ``person`` is the blue muscle in the painted copy, 0 to 1."""
    a = np.asarray(painted.convert("RGB")).astype(float)
    red = a[..., 0] - a[..., 2] > 120
    lit = a[..., 2] - a[..., 0] > 100
    if not red.any() or not lit.any():
        raise ValueError("no blue muscle on a coral person")
    paper = np.median(np.concatenate([a[:24].reshape(-1, 3), a[-24:].reshape(-1, 3)]), 0)
    then, now = person + kit > 0.5, np.abs(a - paper).sum(2) > 120
    same = (then & now).sum() / (then | now).sum()
    if same < SAME_OUTLINE:
        raise ValueError(f"the muscle copy is a different drawing, outline match {same:.2f}")
    coral, blue = np.median(a[red], 0), np.median(a[lit], 0)
    way = blue - coral
    share = np.clip((((a - coral) @ way) / (way @ way) - 0.25) / 0.5, 0, 1)
    # Paper and equipment also lie towards blue from coral, so keep only what is clearly blue itself.
    share *= np.clip((a[..., 2] - a[..., 0] - 20) / 60, 0, 1) * person
    if share.sum() < MUSCLE_MIN * person.sum():
        raise ValueError(f"the muscle is only {share.sum() / person.sum():.1%} of the person")
    return share


def masks(image: Image.Image, painted: Image.Image | None = None) -> list[Image.Image | None]:
    """Person, equipment and muscle, cropped to the same square around the first two."""
    person, kit = split(image)
    muscle = None if painted is None else muscle_share(painted, person, kit)
    ys, xs = np.where(person + kit > 0.3)
    side = round(max(np.ptp(ys), np.ptp(xs)) * (1 + 2 * MARGIN))
    top = (ys.min() + ys.max()) // 2 - side // 2
    left = (xs.min() + xs.max()) // 2 - side // 2

    def cut(share: np.ndarray) -> Image.Image:
        whole = Image.fromarray((share * 255).astype("uint8"))
        square = whole.crop((left, top, left + side, top + side))
        return square.resize((PX, PX), Image.LANCZOS)

    return [cut(person), cut(kit) if kit.any() else None, None if muscle is None else cut(muscle)]


def install(slugs: list[str]) -> int:
    """Puts the masks in place of the old pictograms and brings the manifest in line.

    Everything is made and weighed first, so a bad picture or a set over budget changes nothing.
    """
    path = THUMBS / "manifest.json"
    manifest = json.loads(path.read_text())
    files = manifest["files"]
    fresh: dict[str, bytes] = {}
    gone: list[str] = []

    def cut(slug: str) -> list[Image.Image | None]:
        painted = BLUE / f"{slug}.png"
        try:
            return masks(
                Image.open(SOLID / f"{slug}.png"), Image.open(painted) if painted.exists() else None
            )
        except ValueError as fault:
            raise ValueError(f"{slug}: {fault}") from fault

    with ThreadPoolExecutor(4) as pool:
        cuts = list(pool.map(cut, slugs))
    for slug, made in zip(slugs, cuts, strict=True):
        names = (slug, f"{slug}.solid", f"{slug}.kit", f"{slug}.muscle")
        for name, mask in zip(names, [None, *made], strict=True):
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
        print(
            f"over budget at {manifest['total_bytes'] // 1024} KB, nothing changed", file=sys.stderr
        )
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
    parser.add_argument("--muscles", action="store_true")
    parser.add_argument("--redo", default="", help="slugs to draw again, with commas between")
    parser.add_argument("--limit", type=int, help="draw at most this many of each kind")
    parser.add_argument("--install", action="store_true")
    args = parser.parse_args()
    poses = json.loads(POSES.read_text())
    unknown = set(poses) - {m["slug"] for m in load_moves()}
    if unknown:
        parser.error(f"not in the catalogue: {', '.join(sorted(unknown))}")
    redo = {s for s in args.redo.split(",") if s}
    if redo - set(poses):
        parser.error(f"no pose for: {', '.join(sorted(redo - set(poses)))}")
    where = json.loads(MUSCLES.read_text())
    if args.muscles and set(poses) - set(where):
        parser.error(f"no muscle for: {', '.join(sorted(set(poses) - set(where)))}")
    problems: dict[str, str] = {}

    def batch(
        slugs: list[str], folder: Path, price: float, one: Callable[[str], str | None]
    ) -> None:
        todo = [s for s in slugs if s in redo or not (redo or (folder / f"{s}.png").exists())]
        todo = todo[: args.limit]
        print(f"drawing {len(todo)}, about ${len(todo) * price:.2f}")
        with ThreadPoolExecutor(8) as pool:
            problems.update((s, p) for s, p in zip(todo, pool.map(one, todo), strict=True) if p)

    if args.draw:
        batch(list(poses), SOLID, 0.0115, lambda s: draw(s, PROMPT.format(pose=poses[s]), SOLID))
    if args.muscles:
        # Never pay to paint a drawing that is missing or about to be replaced.
        ready = [s for s in poses if s not in problems and (SOLID / f"{s}.png").exists()]
        for slug in sorted((redo or set(poses)) - set(ready) - set(problems)):
            problems[slug] = f"{slug}: no muscle drawn, the person is missing"
        batch(
            ready,
            BLUE,
            0.0415,
            lambda s: draw(s, MUSCLE_PROMPT.format(muscle=where[s]), BLUE, SOLID / f"{s}.png"),
        )
    if problems:
        print("\n".join(problems.values()), file=sys.stderr)
    if args.install:
        # A move waits for its muscle, or it would swap a coloured pictogram for a plain figure.
        both = [s for s in poses if all((f / f"{s}.png").exists() for f in (SOLID, BLUE))]
        return install(both) or bool(problems)
    return 1 if problems else 0


if __name__ == "__main__":
    raise SystemExit(main())
