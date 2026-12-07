#!/usr/bin/env python
"""Tintable move thumbnails for the iPhone app (docs/21 step D). **Offline only; GPT costs money.**

One master per move, then one small alpha-only PNG per move that iOS draws as a template image,
tinted with the theme colour. Lines are fully opaque; the working muscle is a lighter fill
(``MUSCLE_ALPHA``), so one tint still shows which muscle the move trains.

Two sources make a master (both end as the same alpha mask):

* ``server``: the live server art (off-white lines, amber muscle, already transparent). Free.
* ``gpt``: GPT Image 2 draws black lines and a grey muscle on white; alpha = darkness.

Idempotent and resumable: a master or thumbnail that exists is skipped (``--force`` redoes it).
Masters live in ``packages/catalog/art/masters/<source>/`` (git-ignored; re-making them costs
money for ``gpt``). Thumbnails and ``manifest.json`` go to ``packages/catalog/v1/thumbs/``.

    uv run --project scripts python scripts/ios_thumbnails.py --source server --samples
    uv run --project scripts python scripts/ios_thumbnails.py --source gpt --samples --dry-run
    uv run --project scripts python scripts/ios_thumbnails.py --source gpt --quality low
    uv run --project scripts python scripts/ios_thumbnails.py --thumbs-only   # rebuild thumbs
"""

from __future__ import annotations

import argparse
import base64
import hashlib
import io
import json
import os
import shutil
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import httpx
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parent.parent
CATALOG = ROOT / "packages" / "catalog"
MOVES = CATALOG / "v1" / "moves.json"
MASTERS = CATALOG / "art" / "masters"
THUMBS = CATALOG / "v1" / "thumbs"
FIXES = ROOT / "scripts" / "ios_thumbnail_fixes.json"

SERVER_ART = "https://e5bcdyfrocurklpo.public.blob.vercel-storage.com/exercises/{slug}.png"
OPENAI_URL = "https://api.openai.com/v1/images/generations"
MODEL = "gpt-image-2"
USD_PER_IMAGE = {"low": 0.011, "medium": 0.042, "high": 0.167}  # 1024x1024, apps/api cost.py

STYLE_VERSION = "ios-5-pictogram"
THUMB_PX = 192  # 64 pt at @3x, the library row size
MUSCLE_ALPHA = 0.42  # muscle fill strength relative to a line
ALPHA_LEVELS = 32  # coverage steps kept in a thumbnail
MARGIN = 0.08  # empty border around the trimmed figure, as a share of the side
BUDGET_BYTES = 6 * 1024 * 1024  # all thumbnails together; the whole app must stay under 30 MB

# The approval set: a spread of equipment, views and body shapes.
SAMPLES = (
    "barbell-squat",
    "barbell-bench-press-medium-grip",
    "pullups",
    "plank",
    "triceps-pushdown",
    "dumbbell-shoulder-press",
    "barbell-deadlift",
    "pushups",
)

_PROMPT = (
    "Solid black filled silhouette pictogram of {subject}, like a sports pictogram. "
    "Figure style, identical for every image: the head is a plain perfect circle with a small white "
    "gap above the neck, no face, no hair, no nose. Torso and limbs are smooth tapered capsules of "
    "even, fairly thick width, no fingers. Both arms and both legs are there wherever the pose "
    "shows them. The person fills about 70% of the image height or width. "
    "Equipment is solid black, simplified but correct and complete, as it really looks and works: a "
    "barbell is one straight bar with a plate at each end, held across the body from left to right, so in "
    "side view the bar points at the viewer and the near plate hides the far one; a Smith machine bar slides on two rigid "
    "upright rails; only cable machines have cables. Nothing floats; every hand holds what it grips. "
    "{equipment}{cues}{fix}"
    "One single pose only, never a sequence or several figures. Side view (profile) wherever the "
    "movement allows. Simple rounded body shapes, no outlines inside, no face. The {muscles} "
    "muscles are a solid mid grey area inside the black body. Pure black on a pure white "
    "background. No text, no scenery, no floor line, no shading, no gradients. Only the "
    "implement named. Exactly one figure, centered, generous margins, square composition."
)


def load_moves() -> list[dict]:
    return json.loads(MOVES.read_text())["moves"]


def build_prompt(move: dict, anonymous: bool = False) -> str:
    muscles = ", ".join(move["primary"]) or "working"
    if anonymous:
        subject = f"a person doing a {move['pattern']} exercise for the {muscles}"
    else:
        subject = f'a person performing "{move["name"]}"'
    eq = move["equipment"]
    if eq == "Bodyweight":  # "Air Bike" is a crunch; a name can sound like a machine
        equipment = "Bodyweight only: no machine, bike or weight, whatever the name suggests. "
    else:
        equipment = f"Using a {eq.lower()}. "
    # The cues pin down the pose ("Pullups" alone was drawn as a pulldown). Left out when the name
    # is left out, since a refused name can hide in a cue too.
    cues = "" if anonymous else "The movement: " + "; ".join(move["cues"]) + ". "
    note = load_fixes().get(move.get("slug", ""))
    fix = f"Get this right: {note.rstrip('.')}. " if note and not anonymous else ""
    return _PROMPT.format(subject=subject, equipment=equipment, cues=cues, fix=fix, muscles=muscles)


def load_fixes() -> dict[str, str]:
    """Per-move corrections from the image check (slug -> what the drawing got wrong)."""
    return json.loads(FIXES.read_text()) if FIXES.exists() else {}


# --- masks -----------------------------------------------------------------------------------


def _chroma(rgb: Image.Image) -> Image.Image:
    r, g, b = rgb.split()
    lo = ImageChops.darker(ImageChops.darker(r, g), b)
    hi = ImageChops.lighter(ImageChops.lighter(r, g), b)
    return ImageChops.subtract(hi, lo)


def mask_from_server(img: Image.Image) -> Image.Image:
    """Keyed server art to coverage: neutral line = 255, amber muscle = MUSCLE_ALPHA."""
    rgba = img.convert("RGBA")
    chroma = _chroma(rgba.convert("RGB"))
    muscle = round(255 * MUSCLE_ALPHA)

    def weight(c: int) -> int:
        if c <= 30:
            return 255
        if c >= 90:
            return muscle
        return round(255 - (255 - muscle) * (c - 30) / 60)

    return ImageChops.multiply(rgba.getchannel("A"), chroma.point(weight))


def mask_from_gpt(img: Image.Image) -> Image.Image:
    """Black on white to coverage: darkness, with near-white snapped to clear.

    The grey muscle fill lands near MUSCLE_ALPHA on its own; paper noise under 6% is dropped.
    """
    dark = Image.eval(img.convert("L"), lambda v: 255 - v)
    return dark.point(lambda v: 0 if v < 16 else min(255, round((v - 16) * 255 / 224)))


def thumbnail(mask: Image.Image, px: int = THUMB_PX) -> Image.Image:
    """Trim to the figure, pad to a square with MARGIN, downscale. Returns an L (alpha) image."""
    bbox = mask.point(lambda v: 255 if v > 8 else 0).getbbox() or (0, 0, *mask.size)
    x0, y0, x1, y1 = bbox
    side = max(x1 - x0, y1 - y0)
    side += 2 * round(side * MARGIN)
    left = (x0 + x1) // 2 - side // 2
    top = (y0 + y1) // 2 - side // 2
    square = Image.new("L", (side, side), 0)
    square.paste(mask.crop((left, top, left + side, top + side)), (0, 0))
    return square.resize((px, px), Image.LANCZOS)


def quantize_alpha(alpha: Image.Image) -> Image.Image:
    """Snap coverage to ALPHA_LEVELS even steps (0 and 255 kept). Invisible at thumbnail size,
    and it is what keeps the full set inside BUDGET_BYTES (6.0 MB at 256 levels, 3.7 MB at 32)."""
    step = 255 / (ALPHA_LEVELS - 1)
    return alpha.point(lambda v: round(round(v / step) * step))


def encode_thumb(alpha: Image.Image) -> bytes:
    """Alpha-only PNG (grey+alpha, grey all black). iOS uses only alpha for a template image."""
    out = io.BytesIO()
    merged = Image.merge("LA", (Image.new("L", alpha.size, 0), quantize_alpha(alpha)))
    merged.save(out, "PNG", optimize=True)
    return out.getvalue()


# --- masters ---------------------------------------------------------------------------------


def fetch_server(move: dict, client: httpx.Client) -> bytes:
    r = client.get(SERVER_ART.format(slug=move["slug"]), timeout=60)
    r.raise_for_status()
    return r.content


def generate_gpt(move: dict, client: httpx.Client, quality: str) -> tuple[bytes, str]:
    key = os.environ.get("OPENAI_API_KEY")
    if not key:
        raise SystemExit("OPENAI_API_KEY is not set")
    for anonymous in (False, True):
        prompt = build_prompt(move, anonymous)
        body = {"model": MODEL, "prompt": prompt, "size": "1024x1024", "quality": quality, "n": 1}
        r = client.post(
            OPENAI_URL, json=body, headers={"Authorization": f"Bearer {key}"}, timeout=180
        )
        if r.status_code == 200:
            return base64.b64decode(r.json()["data"][0]["b64_json"]), prompt
        refused = any(m in r.text for m in ("safety system", "moderation_blocked", "content_policy"))
        if not (refused and not anonymous):
            raise RuntimeError(f"{move['slug']}: OpenAI {r.status_code}: {r.text[:300]}")
    raise AssertionError("unreachable")


def master_current(source: str, slug: str) -> bool:
    """A master exists and, for GPT, was drawn in the current style."""
    path = MASTERS / source / f"{slug}.png"
    if not path.exists():
        return False
    if source == "server":
        return True
    meta_path = path.with_suffix(".json")
    return meta_path.exists() and json.loads(meta_path.read_text()).get("style") == STYLE_VERSION


def make_master(move: dict, source: str, quality: str, force: bool) -> dict:
    path = MASTERS / source / f"{move['slug']}.png"
    meta_path = path.with_suffix(".json")
    if master_current(source, move["slug"]) and not force:
        return json.loads(meta_path.read_text()) if meta_path.exists() else {"source": source}
    path.parent.mkdir(parents=True, exist_ok=True)
    with httpx.Client() as client:
        if source == "server":
            data, meta = fetch_server(move, client), {"source": "server", "style": "server-3"}
        else:
            data, prompt = generate_gpt(move, client, quality)
            meta = {
                "source": "gpt",
                "style": STYLE_VERSION,
                "model": MODEL,
                "quality": quality,
                "prompt_sha256": hashlib.sha256(prompt.encode()).hexdigest(),
                "prompt": prompt,
            }
    path.write_bytes(data)
    meta_path.write_text(json.dumps(meta, indent=1) + "\n")
    return meta


def make_thumb(move: dict, source: str, out: Path) -> int:
    img = Image.open(MASTERS / source / f"{move['slug']}.png")
    mask = mask_from_server(img) if source == "server" else mask_from_gpt(img)
    data = encode_thumb(thumbnail(mask))
    out.mkdir(parents=True, exist_ok=True)
    (out / f"{move['slug']}.png").write_bytes(data)
    return len(data)


def write_manifest(folder: Path, moves: list[dict], source: str) -> dict:
    files = {}
    for m in moves:
        p = folder / f"{m['slug']}.png"
        if p.exists():
            digest = hashlib.sha256(p.read_bytes()).hexdigest()
            files[m["slug"]] = {"bytes": p.stat().st_size, "sha256": digest}
    total = sum(f["bytes"] for f in files.values())
    manifest = {
        "style": STYLE_VERSION,
        "source": source,
        "px": THUMB_PX,
        "muscle_alpha": MUSCLE_ALPHA,
        "count": len(files),
        "total_bytes": total,
        "budget_bytes": BUDGET_BYTES,
        "files": dict(sorted(files.items())),
    }
    (folder / "manifest.json").write_text(json.dumps(manifest, indent=1) + "\n")
    return manifest


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--source", choices=("server", "gpt"), default="server")
    ap.add_argument("--quality", choices=tuple(USD_PER_IMAGE), default="low")
    ap.add_argument("--samples", action="store_true", help="only the 8 approval moves")
    ap.add_argument("--only", help="comma-separated slugs")
    ap.add_argument("--limit", type=int)
    ap.add_argument("--concurrency", type=int, default=6)
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--thumbs-only", action="store_true", help="rebuild thumbs from masters")
    ap.add_argument("--dry-run", action="store_true", help="count and price, change nothing")
    args = ap.parse_args(argv)

    moves = load_moves()
    if args.samples:
        moves = [m for m in moves if m["slug"] in SAMPLES]
    if args.only:
        wanted = set(args.only.split(","))
        moves = [m for m in moves if m["slug"] in wanted]
    if args.limit:
        moves = moves[: args.limit]

    todo = [m for m in moves if args.force or not master_current(args.source, m["slug"])]
    cost = len(todo) * USD_PER_IMAGE[args.quality] if args.source == "gpt" else 0.0
    print(f"{len(moves)} moves, {len(todo)} masters to make, about ${cost:.2f}")
    if args.dry_run:
        return 0

    failures: list[str] = []
    if not args.thumbs_only:
        def one(m: dict) -> None:
            try:
                make_master(m, args.source, args.quality, args.force)
            except Exception as exc:  # noqa: BLE001 - report and carry on; rerun resumes
                failures.append(f"{m['slug']}: {exc}")
                print(f"FAIL {m['slug']}: {exc}", file=sys.stderr)

        with ThreadPoolExecutor(max_workers=args.concurrency) as pool:
            list(pool.map(one, todo))

    # Only a full run replaces the bundled set, and only once the whole set is built and inside the
    # budget, so v1/thumbs never mixes sources or holds a partial set. It is built in a git-ignored
    # staging folder first. Subset runs (samples, --only, --limit) go to art/samples for review.
    full = not (args.samples or args.only or args.limit)
    if full:  # a folder per run, so two runs at once cannot mix sets
        (CATALOG / "art").mkdir(parents=True, exist_ok=True)
        out = Path(tempfile.mkdtemp(prefix="staging-", dir=CATALOG / "art"))
    else:
        out = CATALOG / "art" / "samples" / args.source
    missing = []
    for m in moves:
        if (MASTERS / args.source / f"{m['slug']}.png").exists():
            make_thumb(m, args.source, out)
        else:
            missing.append(m["slug"])
    if missing:
        print(f"no master for {len(missing)}: {', '.join(missing[:10])}", file=sys.stderr)
    if not full:
        print(f"{len(moves) - len(missing)} sample thumbs in {out}; {len(failures)} failures")
        return 1 if failures or missing else 0
    out.mkdir(parents=True, exist_ok=True)
    manifest = write_manifest(out, moves, args.source)
    over = manifest["total_bytes"] > BUDGET_BYTES
    print(
        f"thumbs {manifest['count']} ({len(missing)} missing), "
        f"{manifest['total_bytes'] / 1024:.0f} KB of {BUDGET_BYTES / 1024:.0f} KB budget; "
        f"{len(failures)} failures"
    )
    if failures or missing or over:
        print(f"v1/thumbs left as it was; the rejected set is in {out}", file=sys.stderr)
        return 1
    shutil.rmtree(THUMBS, ignore_errors=True)
    THUMBS.parent.mkdir(parents=True, exist_ok=True)
    out.rename(THUMBS)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
