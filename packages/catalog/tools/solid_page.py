"""Builds ``docs/previews/exercise-solid.html``: the one-colour-person look, in the app's own themes.

Splits each sample into two masks (person, equipment), so either can take any theme colour.

    uv run --with pillow --with numpy python packages/catalog/tools/solid_page.py
"""

import base64
import io
import re
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
LOOKS = ROOT / "packages/catalog/art/samples/looks"
THEMES = ROOT / "apps/ios/TempoCore/Sources/TempoCore/Shared/ThemePalette.swift"
OUT = ROOT / "docs/previews/exercise-solid.html"
MOVES = [
    ("squat", "Squat", "Legs, barbell"),
    ("bench", "Bench Press", "Chest, barbell"),
    ("pullup", "Pullups", "Back, bodyweight"),
    ("pushdown", "Triceps Pushdown", "Arms, cable"),
    ("deadlift", "Deadlift", "Back, barbell"),
    ("row", "One-Arm Row", "Back, dumbbell"),
    ("pushup", "Pushups", "Chest, bodyweight"),
    ("lunge", "Dumbbell Lunge", "Legs, dumbbell"),
]
CREAM, CORAL, CHARCOAL = "fdf1e1", "f8593f", "3a3f44"


def split(name):
    """Person and equipment coverage, trimmed to a square around the figure."""
    a = np.asarray(Image.open(LOOKS / f"solid-{name}.png").convert("RGB")).astype(float)
    paper = np.median(a[:40].reshape(-1, 3), 0)
    person = np.median(a[a[..., 0] - a[..., 2] > 120], 0)
    kit = np.median(a[a.sum(2) < 230], 0)
    mix = np.stack([person - paper, kit - paper], 1)
    share = np.clip(((a - paper) @ np.linalg.pinv(mix).T - 0.12) / 0.76, 0, 1)
    share /= np.maximum(share.sum(2, keepdims=True), 1)
    ys, xs = np.where(share.sum(2) > 0.3)
    side = int(max(np.ptp(ys), np.ptp(xs)) * 1.16)
    top = (ys.min() + ys.max()) // 2 + side - side // 2
    left = (xs.min() + xs.max()) // 2 + side - side // 2
    square = np.pad(share, ((side, side), (side, side), (0, 0)))[top : top + side, left : left + side]
    return [Image.fromarray((square[..., i] * 255).astype("uint8")) for i in (0, 1)]


def rgb(code):
    return np.array([int(code[i : i + 2], 16) for i in (0, 2, 4)], float)


def paint(masks, size, paper, person, kit):
    p, k = (
        np.asarray(m.resize((size, size), Image.LANCZOS)).astype(float)[..., None] / 255
        for m in masks
    )
    out = rgb(paper) * (1 - np.clip(p + k, 0, 1)) + rgb(person) * p + rgb(kit) * k
    image = Image.fromarray(np.clip(out, 0, 255).astype("uint8")).quantize(48, dither=0)
    buffer = io.BytesIO()
    image.save(buffer, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode()


def themes():
    found = re.findall(r'\b(?:dark|light)\("\w+", "(\w+)", "[^"]+", ([^)]+)\)', THEMES.read_text())
    return {name: [c.strip()[2:] for c in codes.split(",")] for name, codes in found}


def rows(art, theme, moves, fixed=False):
    canvas, tile, text, muted, accent = (theme[i] for i in (0, 1, 4, 6, 7))
    colours = (CREAM, CORAL, CHARCOAL) if fixed else (tile, accent, muted)
    items = "".join(
        f'<li><img src="{paint(art[key], 192, *colours)}" alt=""><span><b>{title}</b>'
        f'<small style="color:#{muted}">{detail}</small></span></li>'
        for key, title, detail in moves
    )
    return f'<ul style="background:#{canvas};color:#{text}">{items}</ul>'


def main():
    art = {key: split(key) for key, _, _ in MOVES}
    palette = themes()
    big = "".join(
        f'<figure><img src="{paint(art[key], 560, CREAM, CORAL, CHARCOAL)}" alt="{title}">'
        f"<figcaption>{title}</figcaption></figure>"
        for key, title, _ in MOVES
    )
    duo = [palette["Sunset"], palette["Dawn"]]
    themed = "".join(rows(art, t, MOVES[:5]) for t in duo)
    fixed = "".join(rows(art, t, MOVES[:5], fixed=True) for t in duo)
    each = "".join(
        f'<figure><img src="{paint(art["deadlift"], 300, t[1], t[7], t[6])}" alt="Deadlift in {n}">'
        f"<figcaption>{n}</figcaption></figure>"
        for n, t in palette.items()
    )
    OUT.write_text(PAGE.format(big=big, themed=themed, fixed=fixed, each=each))
    print(OUT.relative_to(ROOT), OUT.stat().st_size // 1024, "KB,", len(palette), "themes")


PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Exercise pictures: one-colour person</title>
<style>
:root {{ color-scheme: light; }}
* {{ box-sizing: border-box; margin: 0; }}
body {{ background: #fff; color: #161412; font: 17px/1.5 system-ui, -apple-system, sans-serif; padding: 40px 20px 80px; }}
main {{ max-width: 1080px; margin: 0 auto; }}
h1 {{ font-size: clamp(30px, 6vw, 46px); line-height: 1.08; letter-spacing: -.025em; text-wrap: balance; }}
h2 {{ font-size: 26px; letter-spacing: -.015em; line-height: 1.2; margin-top: 72px; }}
p {{ color: #55504a; margin-top: 8px; max-width: 56ch; }}
img {{ display: block; width: 100%; }}
.big, .each {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 20px 12px; margin-top: 24px; }}
figure img {{ border-radius: 14px; }}
figcaption {{ margin-top: 6px; font-size: 15px; color: #55504a; }}
.phones {{ display: grid; grid-template-columns: repeat(2, minmax(0, 360px)); gap: 12px; margin-top: 24px; }}
ul {{ list-style: none; padding: 14px 16px; border-radius: 22px; }}
li {{ display: flex; align-items: center; gap: 14px; padding: 7px 0; }}
li img {{ width: 64px; height: 64px; border-radius: 14px; flex: none; }}
li b {{ display: block; font-weight: 600; line-height: 1.3; }}
li small {{ font-size: 14px; }}
@media (max-width: 720px) {{
  .big, .each {{ grid-template-columns: repeat(2, 1fr); }}
  .phones {{ grid-template-columns: 1fr; }}
}}
</style>
<main>
<h1>One solid colour for the whole person</h1>
<p>Head to shoes in one colour, equipment in a second. Thin gaps show where an arm or leg crosses the body.</p>
<div class="big">{big}</div>
<h2>1. Follows your theme</h2>
<p>The person takes the theme colour. Shown at the size in the app, dark and light.</p>
<div class="phones">{themed}</div>
<h2>2. Same colours everywhere</h2>
<p>Coral on cream in every theme.</p>
<div class="phones">{fixed}</div>
<h2>Option 1 in every theme</h2>
<div class="each">{each}</div>
</main>
</html>
"""

if __name__ == "__main__":
    main()
