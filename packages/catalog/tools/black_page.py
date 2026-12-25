"""Builds ``docs/previews/exercise-black.html``: a black body with the muscle in the selected primary colour.

    uv run --project scripts --with numpy python packages/catalog/tools/black_page.py
"""

from colour_page import MOVES, ROOT, layers
from solid_page import themes

OUT = ROOT / "docs/previews/exercise-black.html"
# Name, what it is, then background, body and equipment. The muscle is always the primary colour.
LOOKS = [
    ("Paper", "Black body, grey equipment, soft grey background.", "#ececea", "#141414", "#a3a39e"),
    ("Tinted", "The background is a pale version of the primary colour.",
     "color-mix(in srgb, var(--p) 24%, #fff)", "#141414", "color-mix(in srgb, var(--p) 38%, #77736d)"),
    ("All black", "The equipment is black too, so the muscle is the only colour.", "#ececea", "#141414", "#141414"),
    ("Stone", "A darker background that glares less inside a dark app.", "#8d8a84", "#111", "#5f5c57"),
    ("Night", "Black background, with the body lifted to charcoal so it still shows.", "#0c0c0c", "#45423e", "#76716a"),
    ("Reversed", "Black background and a white body, in case that is the black you meant.", "#0c0c0c", "#f5f2ec", "#76716a"),
]


def primaries():
    for name, t in themes():
        # Chalk's own primary is black and would vanish on a black body, so its muscle is white.
        yield name, "#ffffff" if t["accent"] == t["text"] else t["accent"]


def tile(slug, look):
    return f'<div class="tile l{look} {slug}" role="img" aria-label="{MOVES[slug]}"><i></i><i></i><i></i></div>'


def main():
    css, picks, body, rows, every = "", "", "", "", ""
    for slug in MOVES:
        for n, url in enumerate(layers(slug), 1):
            css += f".{slug} i:nth-child({n}){{-webkit-mask-image:url({url});mask-image:url({url})}}\n"
    for n, (name, colour) in enumerate(primaries()):
        css += f"body:has(#c{n}:checked){{--p:{colour}}}\n"
        if colour == "#ffffff":  # on the white body of the last look its own black shows, and white would not
            css += f"body:has(#c{n}:checked) .l{len(LOOKS)}{{--p:#141413}}\n"
        picks += f'<label><input type="radio" name="c" id="c{n}"{" checked" * (not n)}><b style="background:{colour}"></b>{name}</label>'
        pair = "".join(tile(s, 1) for s in ("barbell-full-squat", "pullups"))
        every += f'<div style="--p:{colour}"><div class="pair">{pair}</div><p>{name}</p></div>'
    for n, (name, note, paper, person, kit) in enumerate(LOOKS, 1):
        css += f".l{n}{{--b:{paper};--k:{kit};--body:{person}}}\n"
        body += f"<h2>{n}. {name}</h2><p>{note}</p><div class='grid'>{''.join(tile(s, n) for s in MOVES)}</div>"
        rows += f"<div class='row'>{''.join(tile(s, n) for s in list(MOVES)[:4])}<span>{n}. {name}</span></div>"
    page = PAGE.replace("@CSS", css).replace("@PICKS", picks).replace("@BODY", body)
    OUT.write_text(page.replace("@ROWS", rows).replace("@EVERY", every))
    print(OUT.relative_to(ROOT), OUT.stat().st_size // 1024, "KB")


PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Black body, coloured muscle</title>
<style>
:root { color-scheme: light; }
* { box-sizing: border-box; margin: 0; }
body { --p: #ff7a17; background: #fff; color: #161412; font: 17px/1.5 system-ui, -apple-system, sans-serif; padding: 40px 20px 80px; }
main { max-width: 1080px; margin: 0 auto; }
h1 { font-size: clamp(30px, 6vw, 46px); line-height: 1.08; letter-spacing: -.025em; text-wrap: balance; }
h2 { font-size: 24px; letter-spacing: -.015em; margin: 56px 0 2px; }
p { color: #55504a; max-width: 58ch; }
h1 + p { margin-top: 8px; }
h2 + p { margin-bottom: 14px; }
nav { position: sticky; top: 0; z-index: 1; display: flex; flex-wrap: wrap; gap: 6px; padding: 12px 0; margin-top: 12px; background: #fff; }
label { display: flex; align-items: center; gap: 7px; padding: 6px 12px 6px 8px; border-radius: 99px; background: #f1f0ee; cursor: pointer; font-size: 15px; }
label b { width: 18px; height: 18px; border-radius: 50%; box-shadow: inset 0 0 0 1px #0002; }
label:has(:checked) { background: #161412; color: #fff; }
label:has(:focus-visible) { outline: 2px solid #2456ff; outline-offset: 2px; }
input { position: absolute; opacity: 0; }
.grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }
.tile { position: relative; aspect-ratio: 1; border-radius: 16px; background: var(--b); }
.tile i { position: absolute; inset: 5%; -webkit-mask-size: contain; mask-size: contain; }
.tile i:nth-child(1) { background: var(--body); }
.tile i:nth-child(2) { background: var(--p); }
.tile i:nth-child(3) { background: var(--k); }
.every { display: grid; grid-template-columns: repeat(4, 1fr); gap: 20px 16px; }
.pair { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; margin-bottom: 4px; }
.lists { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
.lists > div { border-radius: 22px; padding: 18px; display: grid; gap: 12px; }
.dark { background: #0b0a09; color: #f5f2ec; }
.light { background: #f6f1e9; }
.row { display: flex; align-items: center; gap: 6px; font-size: 15px; }
.row .tile { width: 56px; flex: none; border-radius: 12px; }
.row span { margin-left: 8px; }
@media (max-width: 720px) {
  .grid, .every { grid-template-columns: repeat(2, 1fr); }
  .lists { grid-template-columns: 1fr; }
}
@CSS
</style>
<main>
<h1>Black body, muscle in your colour</h1>
<p>Tap a primary colour and every picture below follows it.</p>
<nav>@PICKS</nav>
@BODY
<h2>At list size</h2>
<p>How each one sits in a dark and a light app.</p>
<div class="lists"><div class="dark">@ROWS</div><div class="light">@ROWS</div></div>
<h2>Every primary colour</h2>
<p>Shown on Paper. Chalk's own colour is black, so its muscle turns white.</p>
<div class="every">@EVERY</div>
</main>
</html>
"""

if __name__ == "__main__":
    main()
