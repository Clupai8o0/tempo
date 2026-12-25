"""One self-contained page with the exercise picture samples, to choose a look from.

    uv run --with pillow python packages/catalog/tools/looks_page.py
"""

from __future__ import annotations

import base64
import io
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
LOOKS = ROOT / "packages" / "catalog" / "art" / "samples" / "looks"
THUMBS = ROOT / "packages" / "catalog" / "v1" / "thumbs"
OUT = ROOT / "docs" / "previews" / "exercise-looks.html"

MOVES = [
    ("squat", "barbell-full-squat", "Squat", "Legs, barbell"),
    ("bench", "barbell-bench-press-medium-grip", "Bench Press", "Chest, barbell"),
    ("pullup", "pullups", "Pullups", "Back, bodyweight"),
    ("pushdown", "triceps-pushdown", "Triceps Pushdown", "Arms, cable"),
]
STYLES = [
    ("photo", "A", "Studio photo", "A real person in one solid colour, on one solid colour."),
    ("flat", "B", "Solid colour drawing", "Real body and real pose, drawn in flat solid colours."),
    ("muscle", "C", "Photo with the muscle lit", "Real person in grey. Orange shows what the exercise trains."),
]


def url(path: Path, px: int, kind: str = "JPEG") -> str:
    image = Image.open(path)
    image = image.convert("RGB" if kind == "JPEG" else "RGBA").resize((px, px), Image.LANCZOS)
    out = io.BytesIO()
    image.save(out, kind, **({"quality": 84} if kind == "JPEG" else {"optimize": True}))
    return f"data:image/{kind.lower()};base64,{base64.b64encode(out.getvalue()).decode()}"


def rows(style: str | None) -> str:
    out = []
    for key, slug, name, note in MOVES:
        if style:
            tile = f'<img class="tile" src="{url(LOOKS / f"{style}-{key}.png", 192)}" alt="">'
        else:
            mask = url(THUMBS / f"{slug}.png", 192, "PNG")
            tile = f'<span class="tile old"><i style="-webkit-mask-image:url({mask});mask-image:url({mask})"></i></span>'
        out.append(f'<li>{tile}<span><b>{name}</b><small>{note}</small></span></li>')
    return "\n".join(out)


def main() -> None:
    looks = []
    for style, letter, title, note in STYLES:
        big = "".join(
            f'<img src="{url(LOOKS / f"{style}-{key}.png", 640)}" alt="{name}, {title.lower()}">' for key, _, name, _ in MOVES
        )
        looks.append(
            f'<section><h2><em>{letter}</em>{title}</h2><p>{note}</p>'
            f'<div class="big">{big}</div>'
            f'<div class="phones"><ul class="dark">{rows(style)}</ul><ul class="light">{rows(style)}</ul></div></section>'
        )
    OUT.write_text(PAGE.format(now=f'<ul class="dark">{rows(None)}</ul>', looks="\n".join(looks)))
    print(OUT, OUT.stat().st_size // 1024, "KB")


PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Exercise pictures: pick a look</title>
<style>
:root {{ color-scheme: light; }}
* {{ box-sizing: border-box; margin: 0; }}
body {{ background: #fff; color: #161412; font: 17px/1.5 system-ui, -apple-system, "Segoe UI", sans-serif; padding: 40px 20px 80px; }}
main {{ max-width: 1080px; margin: 0 auto; }}
h1 {{ font-size: clamp(30px, 6vw, 46px); line-height: 1.08; letter-spacing: -.025em; text-wrap: balance; }}
h1 + p {{ margin-top: 12px; max-width: 56ch; color: #55504a; }}
section {{ margin-top: 72px; }}
h2 {{ font-size: 26px; letter-spacing: -.015em; line-height: 1.2; }}
h2 em {{ font-style: normal; color: #c43d1a; margin-right: 12px; }}
section > p {{ color: #55504a; margin-top: 4px; }}
.big {{ display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; margin-top: 20px; }}
.big img {{ width: 100%; aspect-ratio: 1; border-radius: 14px; display: block; }}
.phones {{ display: grid; grid-template-columns: repeat(2, minmax(0, 360px)); gap: 10px; margin-top: 10px; }}
ul {{ list-style: none; padding: 14px 16px; border-radius: 22px; max-width: 360px; }}
.dark {{ background: #0c0b0a; color: #f6f2ec; --muted: #968e84; --tile: #171513; --ink: #ff7a17; }}
.light {{ background: #f6f0e8; color: #1d1612; --muted: #64574e; --tile: #ece4d9; --ink: #c43d1a; }}
li {{ display: flex; align-items: center; gap: 14px; padding: 7px 0; }}
li b {{ display: block; font-weight: 600; line-height: 1.3; }}
li small {{ color: var(--muted); font-size: 14px; }}
.tile {{ width: 64px; height: 64px; border-radius: 14px; flex: none; display: block; }}
.old {{ background: var(--tile); padding: 5px; }}
.old i {{ display: block; width: 100%; height: 100%; background: var(--ink); -webkit-mask-size: contain; mask-size: contain; }}
.now {{ margin-top: 40px; }}
.now ul {{ margin-top: 16px; }}
@media (max-width: 720px) {{
  .big {{ grid-template-columns: repeat(2, 1fr); }}
  .phones {{ grid-template-columns: 1fr; }}
  ul {{ max-width: none; }}
}}
</style>
<main>
<h1>Exercise pictures: pick a look</h1>
<p>The same four exercises in three looks. Under each look, the pictures at the size they have in the app, on a dark and a light theme.</p>
{looks}
<section class="now"><h2>What the app has now</h2>{now}</section>
</main>
</html>
"""


if __name__ == "__main__":
    main()
