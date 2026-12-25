"""The one-colour pictures: masks split cleanly and the catalogue holds a full set."""

import json

import ios_solid_pictures as solid
import numpy as np
import pytest
from ios_solid_pictures import MUSCLES, POSES, masks
from ios_thumbnails import THUMBS, load_moves
from PIL import Image, ImageDraw


def picture(kit: bool, muscle: tuple | None = None) -> Image.Image:
    image = Image.new("RGB", (1024, 1024), "#FDF1E1")
    draw = ImageDraw.Draw(image)
    draw.rectangle((400, 200, 600, 800), fill="#F4604C")
    if muscle:
        draw.rectangle(muscle, fill="#2456FF")
    if kit:
        draw.rectangle((300, 850, 700, 900), fill="#3A3F44")
    return image


def test_person_and_equipment_never_share_a_pixel():
    person, kit = (np.asarray(m).astype(int) for m in masks(picture(True))[:2])
    assert person.shape == kit.shape == (192, 192)
    assert person.max() == kit.max() == 255
    assert ((person > 200) & (kit > 30)).sum() == 0
    assert np.where(person > 200)[0].max() < np.where(kit > 200)[0].min()


def test_no_equipment_gives_no_second_mask():
    person, kit, muscle = masks(picture(False))
    assert kit is None and muscle is None and np.asarray(person).max() == 255


def test_the_muscle_lies_on_the_person_and_nowhere_else():
    # The blue runs past the body on purpose: only the part on the body counts.
    plain, painted = picture(True), picture(True, (560, 300, 620, 400))
    person, _, muscle = (np.asarray(m).astype(int) for m in masks(plain, painted))
    assert muscle.max() == 255 and (muscle - person).max() < 16  # resizing rings a little
    assert np.array_equal(person, np.asarray(masks(plain)[0]))
    ys, xs = np.where(muscle > 128)
    body = np.where(person > 128)[1]
    assert xs.min() > body.min() + 20 and xs.max() == body.max()
    assert ys.max() < 60


@pytest.mark.parametrize(
    ("painted", "why"),
    [
        (picture(True), "no blue"),
        (picture(True, (400, 200, 410, 210)), "only"),
        (picture(True, (400, 300, 600, 400)).rotate(20, fillcolor="#FDF1E1"), "different drawing"),
    ],
)
def test_a_bad_muscle_copy_is_refused(painted, why):
    with pytest.raises(ValueError, match=why):
        masks(picture(True), painted)


def test_every_staple_has_a_solid_picture_and_every_move_has_one_picture():
    manifest = json.loads((THUMBS / "manifest.json").read_text())
    poses = json.loads(POSES.read_text())
    assert (
        {m["slug"] for m in load_moves() if m["staple"]}
        == set(poses)
        == set(json.loads(MUSCLES.read_text()))
    )
    for move in load_moves():
        slug = move["slug"]
        assert (THUMBS / f"{slug}.muscle.png").exists(), slug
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
    monkeypatch.setattr(solid, "BLUE", tmp_path / "blue")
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


@pytest.fixture
def studio(tmp_path, monkeypatch):
    """Two moves and no real drawing: returns what would have been paid for."""
    slugs = [m["slug"] for m in load_moves()][:2]
    paid = []

    def draw(slug, prompt, folder, ref=None):
        paid.append((folder.name, slug))
        return f"{slug}: refused" if folder.name == "solid" and slug == slugs[0] else None

    for name in ("SOLID", "BLUE"):
        folder = tmp_path / name.lower()
        folder.mkdir()
        monkeypatch.setattr(solid, name, folder)
    for name in ("POSES", "MUSCLES"):
        file = tmp_path / f"{name}.json"
        file.write_text(json.dumps(dict.fromkeys(slugs, "x")))
        monkeypatch.setattr(solid, name, file)
    monkeypatch.setattr(solid, "draw", draw)

    def run(*args):
        monkeypatch.setattr("sys.argv", ["x", *args])
        return solid.main()

    return slugs, paid, run


def test_no_muscle_is_paid_for_when_its_person_failed(studio):
    slugs, paid, run = studio
    for slug in slugs:
        (solid.SOLID / f"{slug}.png").touch()
    assert run("--draw", "--muscles", "--redo", ",".join(slugs)) == 1
    assert sorted(paid) == sorted([("solid", slugs[0]), ("solid", slugs[1]), ("blue", slugs[1])])


def test_no_muscle_is_paid_for_without_a_person(studio):
    slugs, paid, run = studio
    (solid.SOLID / f"{slugs[1]}.png").touch()
    assert run("--muscles") == 1
    assert paid == [("blue", slugs[1])]


def test_a_move_without_a_named_muscle_stops_before_paying(studio):
    slugs, paid, run = studio
    solid.MUSCLES.write_text(json.dumps({slugs[0]: "x"}))
    with pytest.raises(SystemExit):
        run("--muscles")
    assert paid == []


def test_a_limit_caps_what_is_paid_for(studio):
    slugs, paid, run = studio
    for slug in slugs:
        (solid.SOLID / f"{slug}.png").touch()
    assert run("--muscles", "--limit", "1") == 0
    assert paid == [("blue", slugs[0])]


def test_a_move_is_installed_only_with_its_muscle(studio, monkeypatch):
    slugs, _, run = studio
    for folder, slug in ((solid.SOLID, slugs[0]), (solid.SOLID, slugs[1]), (solid.BLUE, slugs[1])):
        (folder / f"{slug}.png").touch()
    given = []
    monkeypatch.setattr(solid, "install", lambda ready: given.extend(ready) or 0)
    assert run("--install") == 0
    assert given == [slugs[1]]
