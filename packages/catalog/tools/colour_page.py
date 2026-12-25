"""Builds ``docs/previews/exercise-colours.html``: colour sets and coloured muscles, to choose from.

Each picture is three masks (person, working muscle, equipment), so a colour set is only four colours.
The muscle comes from a copy of the master with that muscle painted blue
(``art/samples/muscles``); the person and equipment stay the approved drawing.

    uv run --project scripts --with numpy python packages/catalog/tools/colour_page.py
"""

import base64
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path[:0] = [str(ROOT / "scripts"), str(Path(__file__).parent)]
from ios_solid_pictures import SOLID, split  # noqa: E402
from ios_thumbnails import encode_thumb  # noqa: E402
from solid_page import themes  # noqa: E402

BLUE = ROOT / "packages/catalog/art/samples/muscles"
OUT = ROOT / "docs/previews/exercise-colours.html"
PX = 320
MOVES = {
    "barbell-full-squat": "Squat",
    "barbell-bench-press-medium-grip": "Bench Press",
    "pullups": "Pullups",
    "romanian-deadlift": "Romanian Deadlift",
    "side-lateral-raise": "Side Lateral Raise",
    "barbell-curl": "Barbell Curl",
    "crunches": "Crunches",
    "triceps-pushdown": "Triceps Pushdown",
}
# Name, background, person, muscle, equipment.
SETS = [
    ("Ember", "171513", "f6f2ec", "ff7a17", "7d756c"),
    ("Coral and navy", "fdf1e1", "f8593f", "1f2a5c", "8d8a86"),
    ("Cobalt", "dfe9ff", "2456ff", "ffc933", "5d6c96"),
    ("Ink and orange", "ececea", "1a1a1a", "ff5a1f", "a2a29d"),
    ("Forest", "e6efdf", "1f5a43", "ff8a5b", "93a48d"),
    ("Plum", "2a1633", "ff8fb8", "ffe27a", "856a92"),
    ("Clay", "ecdcc5", "7a3b20", "f2ae2e", "ab977c"),
    ("Ice", "0e1a24", "8fd3ff", "ff6b4a", "57718b"),
]


def layers(slug):
    person, kit = split(Image.open(SOLID / f"{slug}.png"))
    a = np.asarray(Image.open(BLUE / f"{slug}.png").convert("RGB")).astype(float)
    coral = np.median(a[a[..., 0] - a[..., 2] > 120], 0)
    blue = np.median(a[a[..., 2] - a[..., 0] > 100], 0)
    way = blue - coral
    muscle = np.clip((((a - coral) @ way) / (way @ way) - 0.25) / 0.5, 0, 1)
    # Paper and equipment are bluer than coral too: keep only what is clearly blue.
    muscle *= np.clip((a[..., 2] - a[..., 0] - 20) / 60, 0, 1)
    body = person + kit > 0.5
    now = np.abs(a - np.median(a[:24].reshape(-1, 3), 0)).sum(2) > 120
    print(f"{slug}: outline match {(body & now).sum() / (body | now).sum():.3f}, muscle {(muscle > 0.5).mean():.3f}")
    muscle *= person
    person = person - muscle
    ys, xs = np.where(body)
    side = round(max(np.ptp(ys), np.ptp(xs)) * 1.12)
    top, left = (ys.min() + ys.max()) // 2 - side // 2, (xs.min() + xs.max()) // 2 - side // 2
    for share in (person, muscle, kit):
        whole = Image.fromarray((share * 255).astype("uint8"))
        square = whole.crop((left, top, left + side, top + side)).resize((PX, PX), Image.LANCZOS)
        yield "data:image/png;base64," + base64.b64encode(encode_thumb(square)).decode()


def tile(slug, colours, muscle=True):
    paper, person, lit, kit = (c if c.startswith("#") else f"#{c}" for c in colours)
    style = f"--b:{paper};--p:{person};--m:{lit if muscle else person};--k:{kit}"
    return f'<div class="tile {slug}" style="{style}" role="img" aria-label="{MOVES[slug]}"><i></i><i></i><i></i></div>'


def main():
    css = ""
    for slug in MOVES:
        for n, url in enumerate(layers(slug), 1):
            css += f".{slug} i:nth-child({n}){{-webkit-mask-image:url({url});mask-image:url({url})}}\n"
    sets = ""
    for n, (name, *colours) in enumerate(SETS, 1):
        lit = "".join(tile(s, colours) for s in MOVES)
        plain = "".join(tile(s, colours, muscle=False) for s in list(MOVES)[:4])
        sets += f"<h2>{n}. {name}</h2><div class='grid'>{lit}</div><details><summary>Without the muscle</summary><div class='grid'>{plain}</div></details>"
    bright, calm = "", ""
    for name, t in themes():
        flat = t["accent"] == t["text"]  # Chalk is black on paper, so its body goes grey instead
        some = list(MOVES)[:4]
        a = (t["tile"], t["accent"], t["canvas"] if flat else t["text"], t["muted"])
        b = (t["tile"], "#a3a39c" if flat else t["text"], t["accent"], t["muted"])
        for out, colours in (("bright", a), ("calm", b)):
            row = f"<h3>{name}</h3><div class='grid'>{''.join(tile(s, colours) for s in some)}</div>"
            if out == "bright":
                bright += row
            else:
                calm += row
    page = PAGE.replace("@CSS", css).replace("@SETS", sets).replace("@BRIGHT", bright).replace("@CALM", calm)
    OUT.write_text(page)
    print(OUT.relative_to(ROOT), OUT.stat().st_size // 1024, "KB")


PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Exercise pictures: colours and muscles</title>
<style>
:root { color-scheme: light; }
* { box-sizing: border-box; margin: 0; }
body { background: #fff; color: #161412; font: 17px/1.5 system-ui, -apple-system, sans-serif; padding: 40px 20px 80px; }
main { max-width: 1080px; margin: 0 auto; }
h1 { font-size: clamp(30px, 6vw, 46px); line-height: 1.08; letter-spacing: -.025em; text-wrap: balance; }
h2 { font-size: 24px; letter-spacing: -.015em; margin: 56px 0 14px; }
.part { font-size: 32px; margin-top: 96px; }
h3 { font-size: 16px; font-weight: 600; margin: 24px 0 8px; }
p { color: #55504a; margin-top: 8px; max-width: 58ch; }
.part + p { margin-top: 0; }
.grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }
.tile { position: relative; aspect-ratio: 1; border-radius: 16px; background: var(--b); }
.tile i { position: absolute; inset: 5%; -webkit-mask-size: contain; mask-size: contain; }
.tile i:nth-child(1) { background: var(--p); }
.tile i:nth-child(2) { background: var(--m); }
.tile i:nth-child(3) { background: var(--k); }
summary { cursor: pointer; padding: 12px 0; color: #55504a; font-size: 15px; }
@media (max-width: 720px) { .grid { grid-template-columns: repeat(2, 1fr); } }
@CSS
</style>
<main>
<h1>Colours, and the muscle you're training</h1>
<p>Eight colour sets on the same eight exercises. The second colour on the body is the main working muscle.</p>
@SETS
<h2 class="part">Following the app's themes</h2>
<p>Instead of one fixed set, the pictures can use whichever theme you have on. There are two ways to do it.</p>
<h2>A. Plain body, bright muscle</h2>
@CALM
<h2>B. Bright body, plain muscle</h2>
@BRIGHT
</main>
</html>
"""

if __name__ == "__main__":
    main()
