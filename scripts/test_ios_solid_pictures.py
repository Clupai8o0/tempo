"""The one-colour pictures: masks split cleanly and the catalogue holds a full set."""

import json

import ios_solid_pictures as solid
import numpy as np
import pytest
from ios_solid_pictures import POSES, masks
from ios_thumbnails import THUMBS, load_moves
from PIL import Image, ImageDraw


def picture(kit: bool) -> Image.Image:
    image = Image.new("RGB", (1024, 1024), "#FDF1E1")
    draw = ImageDraw.Draw(image)
    draw.rectangle((400, 200, 600, 800), fill="#F4604C")
    if kit:
        draw.rectangle((300, 850, 700, 900), fill="#3A3F44")
    return image


def test_person_and_equipment_never_share_a_pixel():
    person, kit = (np.asarray(m).astype(int) for m in masks(picture(True)))
    assert person.shape == kit.shape == (192, 192)
    assert person.max() == kit.max() == 255
    assert ((person > 200) & (kit > 30)).sum() == 0
    assert np.where(person > 200)[0].max() < np.where(kit > 200)[0].min()


def test_no_equipment_gives_no_second_mask():
    person, kit = masks(picture(False))
    assert kit is None and np.asarray(person).max() == 255


def test_every_staple_has_a_solid_picture_and_every_move_has_one_picture():
    manifest = json.loads((THUMBS / "manifest.json").read_text())
    poses = json.loads(POSES.read_text())
    assert {m["slug"] for m in load_moves() if m["staple"]} == set(poses)
    for move in load_moves():
        slug = move["slug"]
        assert (THUMBS / f"{slug}.solid.png").exists() == (slug in poses)
        assert (THUMBS / f"{slug}.png").exists() == (slug not in poses)
    assert {p.stem for p in THUMBS.glob("*.png")} == set(manifest["files"])
    assert manifest["count"] == len(manifest["files"])
    assert manifest["total_bytes"] <= manifest["budget_bytes"]


@pytest.mark.parametrize("fault", ["blank picture", "over budget"])
def test_a_failed_install_changes_nothing(tmp_path, monkeypatch, fault):
    thumbs, masters = tmp_path / "thumbs", tmp_path / "solid"
    thumbs.mkdir()
    masters.mkdir()
    monkeypatch.setattr(solid, "THUMBS", thumbs)
    monkeypatch.setattr(solid, "SOLID", masters)
    (thumbs / "a.png").write_bytes(b"old")
    budget = 10 if fault == "over budget" else 10**6
    manifest = {"files": {"a": {"bytes": 3}}, "count": 1, "total_bytes": 3, "budget_bytes": budget}
    (thumbs / "manifest.json").write_text(json.dumps(manifest))
    picture(True).save(masters / "a.png")
    Image.new("RGB", (1024, 1024), "#FDF1E1").save(masters / "b.png")
    if fault == "over budget":
        assert solid.install(["a"]) == 1
    else:
        with pytest.raises(ValueError):
            solid.install(["a", "b"])
    assert (thumbs / "a.png").read_bytes() == b"old"
    assert sorted(p.name for p in thumbs.iterdir()) == ["a.png", "manifest.json"]
    assert json.loads((thumbs / "manifest.json").read_text()) == manifest
