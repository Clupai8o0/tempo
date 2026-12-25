"""The muscle of an older pictogram is found from its grey fill."""

import numpy as np
from ios_pictogram_muscles import muscle_mask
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
