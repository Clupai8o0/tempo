"""The muscle of an older pictogram is found from its grey fill."""

import hashlib
import json

import ios_pictogram_muscles as muscles
import numpy as np
import pytest
from ios_pictogram_muscles import muscle_mask
from ios_thumbnails import THUMBS, encode_thumb
from PIL import Image, ImageDraw


def pictogram(fill: tuple | None) -> Image.Image:
    """A body with soft edges and a thin grey cable, drawn large and shrunk like the real ones."""
    image = Image.new("L", (768, 768), 0)
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((300, 100, 460, 700), 60, fill=255)
    draw.line((40, 40, 300, 300), fill=120, width=8)
    if fill:
        draw.rectangle(fill, fill=107)
    return image.resize((192, 192), Image.Resampling.LANCZOS)


def test_the_grey_fill_becomes_a_full_strength_mask():
    mask = np.asarray(muscle_mask(pictogram((330, 300, 430, 420))))
    ys, xs = np.where(mask > 128)
    assert mask.max() >= 250
    assert abs(xs.min() - 82) <= 2 and abs(xs.max() - 107) <= 2
    assert abs(ys.min() - 75) <= 2 and abs(ys.max() - 105) <= 2


def test_soft_edges_and_thin_lines_are_not_a_muscle():
    assert muscle_mask(pictogram(None)) is None


def test_a_slim_muscle_is_still_found():
    assert muscle_mask(pictogram((370, 300, 388, 420))) is not None


def test_a_slim_muscle_beside_a_wide_one_is_found_too():
    image = pictogram((330, 300, 430, 420)).resize((768, 768))
    ImageDraw.Draw(image).rectangle((370, 500, 388, 620), fill=107)
    mask = np.asarray(muscle_mask(image.resize((192, 192), Image.Resampling.LANCZOS)))
    assert mask[90, 95] > 200 and mask[140, 95] > 200


def test_grey_equipment_in_a_box_is_left_out():
    image = pictogram((330, 300, 430, 420))
    assert muscle_mask(image, [(80, 70, 110, 110)]) is None
    with pytest.raises(ValueError, match="nothing grey"):
        muscle_mask(image, [(150, 150, 160, 160)])


def test_a_muscle_that_is_gone_takes_its_file_along(tmp_path, monkeypatch):
    (tmp_path / "a.png").write_bytes(encode_thumb(pictogram(None)))
    (tmp_path / "a.muscle.png").write_bytes(b"old")
    files = {"a": {"bytes": 3}, "a.muscle": {"bytes": 3}}
    (tmp_path / "manifest.json").write_text(json.dumps({"files": files, "budget_bytes": 10**6}))
    monkeypatch.setattr(muscles, "THUMBS", tmp_path)
    assert muscles.main() == 0
    assert not (tmp_path / "a.muscle.png").exists()
    assert set(json.loads((tmp_path / "manifest.json").read_text())["files"]) == {"a"}


def test_the_bundled_files_are_the_ones_in_the_manifest():
    for name, entry in json.loads((THUMBS / "manifest.json").read_text())["files"].items():
        data = (THUMBS / f"{name}.png").read_bytes()
        assert entry["bytes"] == len(data), name
        assert entry["sha256"] == hashlib.sha256(data).hexdigest(), name
