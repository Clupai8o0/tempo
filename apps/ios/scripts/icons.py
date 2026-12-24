#!/usr/bin/env python3
"""Write the app's stroke icons into the asset catalogue as template SVGs.

The shapes are the approved prototype's 24 px icon set, plus the few the food screens need, drawn on the
same grid. Run it after changing ICONS: python3 apps/ios/scripts/icons.py
"""
import json
import pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "Tempo/Resources/Assets.xcassets/Icons"

ICONS = {
    "home": ["M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6h-6v6H4a1 1 0 0 1-1-1z"],
    "book": ["M4 4.5A1.5 1.5 0 0 1 5.5 3H20v15H5.5A1.5 1.5 0 0 0 4 19.5z", "M4 19.5A1.5 1.5 0 0 0 5.5 21H20v-3"],
    "dumbbell": ["M6.5 6.5v11M17.5 6.5v11M3.5 9v6M20.5 9v6M6.5 12h11"],
    "chart": ["M4 20V10M10 20V4M16 20v-7M22 20H2"],
    "trophy": ["M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0z", "M17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3"],
    "flame": ["M12 22c4 0 7-2.7 7-6.8 0-3.9-2.9-6.4-4.5-9.2-.6 2.3-1.8 3.6-3 4.2C11.6 7 10.8 4.3 8.7 2 8.4 6.6 5 9.4 5 15.2 5 19.3 8 22 12 22z"],
    "check": ["M5 12.5 10 17.5 19 7"],
    "x": ["M6 6l12 12M18 6 6 18"],
    "search": ["M4 11a7 7 0 1 0 14 0a7 7 0 1 0 -14 0z", "m20 20-3.5-3.5"],
    "plus": ["M12 5v14M5 12h14"],
    "minus": ["M5 12h14"],
    "lock": ["M7 11h10a2 2 0 0 1 2 2v6a2 2 0 0 1 -2 2h-10a2 2 0 0 1 -2 -2v-6a2 2 0 0 1 2 -2z", "M8 11V7a4 4 0 0 1 8 0v4"],
    "bolt": ["M13 2 4 14h7l-1 8 9-12h-7z"],
    "star": ["m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"],
    "sun": ["M8 12a4 4 0 1 0 8 0a4 4 0 1 0 -8 0z", "M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"],
    "compass": ["M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0z", "m15.5 8.5-2 5-5 2 2-5z"],
    "weight": ["M6 8h12l2 12H4z", "M10 5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0z"],
    "calendar": ["M5 5h14a2 2 0 0 1 2 2v12a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-12a2 2 0 0 1 2 -2z", "M3 10h18M8 3v4M16 3v4"],
    "target": ["M3 12a9 9 0 1 0 18 0a9 9 0 1 0 -18 0z", "M7 12a5 5 0 1 0 10 0a5 5 0 1 0 -10 0z", "M11 12a1 1 0 1 0 2 0a1 1 0 1 0 -2 0z"],
    "sparkle": ["M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6"],
    "user": ["M8 8a4 4 0 1 0 8 0a4 4 0 1 0 -8 0z", "M4.5 20.5a7.5 7.5 0 0 1 15 0"],
    "users": ["M5.5 8a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0z", "M2.5 20a6.5 6.5 0 0 1 13 0M16 4.5a3.5 3.5 0 0 1 0 7M21.5 20a6.5 6.5 0 0 0-4-6"],
    "chevron": ["m9 6 6 6-6 6"],
    "back": ["m15 6-6 6 6 6"],
    "swap": ["M7 4 3 8l4 4M3 8h14M17 20l4-4-4-4M21 16H7"],
    "pause": ["M9 5v14M15 5v14"],
    "play": ["M7 4.5v15l12-7.5z"],
    "edit": ["M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4"],
    "download": ["M12 4v11M7 10l5 5 5-5M5 20h14"],
    "trash": ["M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"],
    "clock": ["M3.5 12a8.5 8.5 0 1 0 17 0a8.5 8.5 0 1 0 -17 0z", "M12 7.5V12l3 2"],
    "list": ["M8 6h12M8 12h12M8 18h12M4 6h.01M4 12h.01M4 18h.01"],
    "body": ["M10 4.5a2 2 0 1 0 4 0a2 2 0 1 0 -4 0z", "M12 7v7M8 10l4-1 4 1M9.5 21l2.5-7 2.5 7"],
    "wand": ["m4 20 11-11M14 4v3M18.5 5.5l-2 2M20 10h-3M12.5 9.5l2 2"],
    "arrow": ["M5 12h14M13 6l6 6-6 6"],
    "bell": ["M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10 21a2 2 0 0 0 4 0"],
    "heart": ["M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z"],
    "chat": ["M4 5h16v11H9l-5 4z"],
    "cloud": ["M7 19h10.5a4.5 4.5 0 0 0 .5-8.97A6.5 6.5 0 0 0 5.6 10.6 4.25 4.25 0 0 0 7 19z"],
    "mic": ["M9 6v5a3 3 0 0 0 6 0V6a3 3 0 0 0-6 0z", "M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.5 21h7"],
    "link": ["M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1", "M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"],
    "google": ["M20.5 12.2c0-.6-.1-1.2-.2-1.7H12v3.3h4.8a4.1 4.1 0 0 1-1.8 2.7v2.2h2.9c1.7-1.6 2.6-3.9 2.6-6.5z", "M12 21c2.4 0 4.5-.8 5.9-2.2L15 16.6c-.8.5-1.8.9-3 .9a5.2 5.2 0 0 1-4.9-3.6H4.1v2.3A9 9 0 0 0 12 21z", "M7.1 13.9a5.4 5.4 0 0 1 0-3.5V8.1h-3a9 9 0 0 0 0 8.1z", "M12 6.6c1.3 0 2.5.5 3.4 1.3L18 5.4A9 9 0 0 0 4.1 8.1l3 2.3A5.2 5.2 0 0 1 12 6.6z"],
    # Food (nomnom's module), same grid and weight.
    "camera": ["M4 8h3.2l1.6-2.5h6.4L16.8 8H20a1 1 0 0 1 1 1v9.5a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9a1 1 0 0 1 1-1z", "M8.5 13.2a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0-7 0z"],
    "meal": ["M7 3v18M4 3v5a3 3 0 0 0 6 0V3", "M17 21v-7M17 14c-2 0-3-2.2-3-5.2C14 5.4 15.3 3 17 3z"],
    "scale": ["M5 4h14a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z", "M7.5 9.5a6.5 6.5 0 0 1 9 0M12 12l2-3"],
    "repeat": ["M4 11a7 7 0 0 1 12.5-3.5L19 10M19 5v5h-5M20 13a7 7 0 0 1-12.5 3.5L5 14M5 19v-5h5"],
    "gear": ["M4 7h9M17 7h3M4 17h3M11 17h9", "M13 7a2 2 0 1 0 4 0a2 2 0 1 0-4 0z", "M7 17a2 2 0 1 0 4 0a2 2 0 1 0-4 0z"],
    "more": ["M5 12h.01M12 12h.01M19 12h.01"],
}

# Icons that need a heavier line than the shared 1.75.
WIDTHS = {"more": 2.6}


def svg(paths: list[str], width: float, box: int = 24) -> str:
    body = "".join(f'<path d="{d}"/>' for d in paths)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{box}" height="{box}" viewBox="0 0 {box} {box}" fill="none" '
            f'stroke="#000" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round">{body}</svg>\n')


def write(name: str, text: str) -> None:
    folder = OUT / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / f"{name}.svg").write_text(text)
    contents = {
        "images": [{"filename": f"{name}.svg", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"},
    }
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    folder = {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": True}}
    (OUT / "Contents.json").write_text(json.dumps(folder, indent=2) + "\n")
    for name, paths in ICONS.items():
        write(name, svg(paths, WIDTHS.get(name, 1.75)))
    write("logo", svg(["M5 16h4l3-8 4 16 4-12 2 4h5"], 2.6, box=32))
    print(f"{len(ICONS) + 1} icons in {OUT}")


if __name__ == "__main__":
    main()
