"""The one-colour pictures: masks split cleanly and the catalogue holds a full set."""

import json

import numpy as np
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
    assert manifest["total_bytes"] <= manifest["budget_bytes"]
