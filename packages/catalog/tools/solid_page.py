"""Builds ``docs/previews/exercise-solid.html``: every one-colour exercise picture, in the app's themes.

Reads the masks the app ships (``v1/thumbs``), so the page shows exactly what is on the phone.

    python packages/catalog/tools/solid_page.py
"""

import base64
import html
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CATALOG = ROOT / "packages/catalog/v1"
THEMES = ROOT / "apps/ios/TempoCore/Sources/TempoCore/Shared/ThemePalette.swift"
OUT = ROOT / "docs/previews/exercise-solid.html"


def layer(path, kind):
    if not path.exists():
        return ""
    url = "data:image/png;base64," + base64.b64encode(path.read_bytes()).decode()
    return f'<i class="{kind}" style="-webkit-mask-image:url({url});mask-image:url({url})"></i>'


def themes():
    """Name, canvas, tile, text, muted and accent of each theme, from the app's own list."""
    found = re.findall(r'\b(dark|light)\("\w+", "(\w+)", "[^"]+", ([^)]+)\)', THEMES.read_text())
    for kind, name, codes in found:
        code = [c.strip().replace("0x", "#") for c in codes.split(",")]
        t = dict(zip(("canvas", "tile", "text", "muted", "accent"), (code[i] for i in (0, 1, 4, 6, 7)), strict=True))
        t["ink"] = t["text"] if kind == "dark" else "#141413"
        t["muscle"] = "#ffffff" if t["accent"] == t["ink"] else t["accent"]
        yield name, t


def main():
    moves = json.loads((CATALOG / "moves.json").read_text())["moves"]
    groups = {}
    for move in moves:
        person = CATALOG / "thumbs" / f"{move['slug']}.solid.png"
        if person.exists():
            art = layer(person.with_name(f"{move['slug']}.kit.png"), "kit") + layer(person, "person")
            art += layer(person.with_name(f"{move['slug']}.muscle.png"), "muscle")
            name = html.escape(move["short"] or move["name"])
            groups.setdefault(move["muscle"], []).append(
                f"<figure><div>{art}</div><figcaption>{name}</figcaption></figure>"
            )
    body = "".join(f"<h2>{g}</h2><section>{''.join(f)}</section>" for g, f in sorted(groups.items()))
    picks, rules = "", ""
    for i, (name, colours) in enumerate(themes()):
        picks += f'<label><input type="radio" name="t" id="t{i}"{" checked" * (not i)}>{name}</label>'
        rules += f"body:has(#t{i}:checked){{{''.join(f'--{k}:{v};' for k, v in colours.items())}}}\n"
    count = sum(map(len, groups.values()))
    OUT.write_text(PAGE.replace("@RULES", rules).replace("@PICKS", picks).replace("@BODY", body).replace("@N", str(count)))
    print(OUT.relative_to(ROOT), count, "moves,", OUT.stat().st_size // 1024, "KB")


PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>The new exercise pictures</title>
<style>
@RULES
* { box-sizing: border-box; margin: 0; }
body { background: var(--canvas); color: var(--text); font: 17px/1.5 system-ui, -apple-system, sans-serif; padding: 40px 20px 80px; }
main { max-width: 1080px; margin: 0 auto; }
h1 { font-size: clamp(30px, 6vw, 46px); line-height: 1.08; letter-spacing: -.025em; text-wrap: balance; }
h1 + p { color: var(--muted); margin-top: 8px; }
h2 { font-size: 24px; letter-spacing: -.015em; margin: 56px 0 16px; }
nav { position: sticky; top: 0; z-index: 1; display: flex; flex-wrap: wrap; gap: 8px; padding: 14px 0; margin-top: 12px; background: var(--canvas); }
label { padding: 7px 14px; border-radius: 99px; background: var(--tile); cursor: pointer; font-size: 15px; }
label:has(:checked) { background: var(--accent); color: var(--canvas); font-weight: 600; }
label:has(:focus-visible) { outline: 2px solid var(--text); outline-offset: 2px; }
input { position: absolute; opacity: 0; }
section { display: grid; grid-template-columns: repeat(auto-fill, minmax(150px, 1fr)); gap: 20px 12px; }
figure div { position: relative; aspect-ratio: 1; border-radius: 18px; background: var(--tile); }
i { position: absolute; inset: 8%; -webkit-mask-size: contain; mask-size: contain; }
.person { background: var(--ink); }
.muscle { background: var(--muscle); }
.kit { background: var(--muted); }
figcaption { margin-top: 6px; font-size: 14px; line-height: 1.3; }
</style>
<main>
<h1>The new exercise pictures</h1>
<p>@N most-used exercises, exactly as the app shows them. Tap a theme to see it change.</p>
<nav>@PICKS</nav>
@BODY
</main>
</html>
"""

if __name__ == "__main__":
    main()
