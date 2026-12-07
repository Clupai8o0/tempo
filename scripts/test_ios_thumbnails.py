"""Offline tests for ios_thumbnails.py. No network, no OpenAI."""

import hashlib
import io
import json
import sys
from pathlib import Path

import pytest
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
import ios_thumbnails as t  # noqa: E402

SLUGS = ["pullups", "plank", "pushups"]


def test_mask_from_server():
    img = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    img.paste((240, 240, 236, 255), (0, 7, 20, 14))
    img.paste((242, 160, 61, 255), (0, 14, 20, 20))
    mask = t.mask_from_server(img)
    assert mask.getpixel((5, 2)) == 0
    assert mask.getpixel((5, 10)) >= 250
    assert abs(mask.getpixel((5, 17)) - round(255 * t.MUSCLE_ALPHA)) <= 3


def test_mask_from_gpt():
    img = Image.new("L", (4, 1))
    img.putdata([255, 0, 245, 150])
    mask = t.mask_from_gpt(img)
    assert mask.getpixel((0, 0)) == 0
    assert mask.getpixel((1, 0)) == 255
    assert mask.getpixel((2, 0)) == 0
    assert 60 < mask.getpixel((3, 0)) < 200


def _bbox_centre(img):
    x0, y0, x1, y1 = img.point(lambda v: 255 if v > 8 else 0).getbbox()
    return (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0


def test_thumbnail_shape_and_centering():
    mask = Image.new("L", (1024, 1024), 0)
    mask.paste(255, (100, 200, 300, 700))
    thumb = t.thumbnail(mask)
    assert thumb.mode == "L"
    assert thumb.size == (t.THUMB_PX, t.THUMB_PX)
    cx, cy, w, h = _bbox_centre(thumb)
    assert abs(cx - t.THUMB_PX / 2) <= 3
    assert abs(cy - t.THUMB_PX / 2) <= 3
    # The margin is added around the figure, so it fills 1 / (1 + 2 * MARGIN) of the side.
    assert max(w, h) <= t.THUMB_PX / (1 + 2 * t.MARGIN) + 2


def test_thumbnail_empty_mask():
    thumb = t.thumbnail(Image.new("L", (1024, 1024), 0))
    assert thumb.size == (t.THUMB_PX, t.THUMB_PX)


def test_encode_thumb():
    alpha = Image.linear_gradient("L").resize((32, 32))
    out = Image.open(io.BytesIO(t.encode_thumb(alpha)))
    assert out.format == "PNG"
    assert out.mode == "LA"
    assert out.size == alpha.size
    grey, a = out.split()
    assert grey.getextrema() == (0, 0)
    assert a.tobytes() == t.quantize_alpha(alpha).tobytes()
    assert len(set(a.tobytes())) <= t.ALPHA_LEVELS
    assert a.getextrema() == (0, 255)


MOVE = {
    "slug": "pullups",
    "name": "Pullups",
    "equipment": "Bodyweight",
    "primary": ["lats"],
    "pattern": "pull",
    "cues": ["Hang from the bar", "Pull chest to bar"],
}


def test_build_prompt_named():
    p = t.build_prompt(MOVE)
    assert '"Pullups"' in p
    assert "Hang from the bar" in p and "Pull chest to bar" in p
    assert "lats" in p
    assert "Using a" not in p
    assert "Bodyweight only" in p


def test_build_prompt_equipment():
    assert "Using a barbell" in t.build_prompt({**MOVE, "equipment": "Barbell"})


def test_build_prompt_anonymous():
    p = t.build_prompt(MOVE, anonymous=True)
    assert "Pullups" not in p
    assert "Hang from the bar" not in p and "Pull chest to bar" not in p
    assert "lats" in p


def test_build_prompt_fix_note(tmp_path, monkeypatch):
    fixes = tmp_path / "fixes.json"
    fixes.write_text('{"pullups": "Both hands grip the bar."}')
    monkeypatch.setattr(t, "FIXES", fixes)
    assert "Get this right: Both hands grip the bar. " in t.build_prompt(MOVE)
    assert "Both hands" not in t.build_prompt(MOVE, anonymous=True)
    assert "Get this right" not in t.build_prompt({**MOVE, "slug": "other"})


@pytest.fixture
def tree(tmp_path, monkeypatch):
    catalog = tmp_path / "catalog"
    masters = catalog / "art" / "masters"
    thumbs = catalog / "v1" / "thumbs"
    moves = catalog / "v1" / "moves.json"
    (masters / "server").mkdir(parents=True)
    moves.parent.mkdir(parents=True, exist_ok=True)
    thumbs.mkdir()
    data = [
        {"slug": s, "name": s, "equipment": "Bodyweight", "primary": ["lats"],
         "pattern": "pull", "cues": ["Cue"]}
        for s in SLUGS
    ]
    moves.write_text(json.dumps({"moves": data}))
    for s in SLUGS:
        img = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
        img.paste((240, 240, 236, 255), (10, 10, 30, 30))
        img.save(masters / "server" / f"{s}.png")
    for name, val in (("CATALOG", catalog), ("MASTERS", masters), ("THUMBS", thumbs),
                      ("MOVES", moves)):
        monkeypatch.setattr(t, name, val)
    return catalog


def test_main_thumbs_only(tree):
    thumbs = tree / "v1" / "thumbs"
    (thumbs / "old.png").write_bytes(b"stale")
    assert t.main(["--source", "server", "--thumbs-only"]) == 0
    assert not (thumbs / "old.png").exists()
    pngs = sorted(thumbs.glob("*.png"))
    assert [p.stem for p in pngs] == sorted(SLUGS)
    manifest = json.loads((thumbs / "manifest.json").read_text())
    assert manifest["count"] == 3
    assert manifest["source"] == "server"
    assert manifest["total_bytes"] == sum(p.stat().st_size for p in pngs)
    for p in pngs:
        entry = manifest["files"][p.stem]
        assert entry["bytes"] == p.stat().st_size
        assert entry["sha256"] == hashlib.sha256(p.read_bytes()).hexdigest()


def test_main_missing_master(tree):
    (tree / "art" / "masters" / "server" / "plank.png").unlink()
    thumbs = tree / "v1" / "thumbs"
    (thumbs / "kept.png").write_bytes(b"old set")
    assert t.main(["--source", "server", "--thumbs-only"]) == 1
    assert [p.name for p in thumbs.iterdir()] == ["kept.png"]  # bundled set untouched
    (staging,) = (tree / "art").glob("staging-*")
    manifest = json.loads((staging / "manifest.json").read_text())
    assert manifest["count"] == 2


def test_main_only_missing_master_fails(tree):
    (tree / "art" / "masters" / "server" / "plank.png").unlink()
    assert t.main(["--source", "server", "--thumbs-only", "--only", "plank"]) == 1


def test_main_only_goes_to_samples(tree):
    assert t.main(["--source", "server", "--thumbs-only", "--only", "plank"]) == 0
    out = tree / "art" / "samples" / "server"
    assert [p.name for p in out.glob("*.png")] == ["plank.png"]
    assert not (tree / "v1" / "thumbs" / "manifest.json").exists()


def test_main_over_budget(tree, monkeypatch):
    monkeypatch.setattr(t, "BUDGET_BYTES", 1)
    assert t.main(["--source", "server", "--thumbs-only"]) == 1
    assert not (tree / "v1" / "thumbs" / "manifest.json").exists()
