"""The Workshop gallery pictures for ZeD Multi-Slot (Nov 16 2026).

Crops of in-game captures in docs/shots, written to workshop/gallery/ in the order the page shows them. Steam takes
them through the item's "Add/edit images" page; SteamCMD cannot add gallery pictures.

usage: python -I tools/make_gallery.py
"""
import os

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
SHOTS = os.path.join(REPO, "docs", "shots")
OUT = os.path.join(REPO, "workshop", "gallery")

# (out name, capture, crop box or None for the whole picture)
PICS = [
    # 0.2 shaped items (QA's overnight 4K captures, Nov 17 2026): the whole game screen first, as the director asked
    # Steam takes 2 MB at most (the director, Nov 18 2026): the full screen goes 2560 wide as a JPG, 1.8 MB
    ("1_full_screen.jpg", "zms2_1_full_screen.png", None),
    ("2_packed_bag.png", "zms2_2_packed_bag.png", (1100, 0, 2720, 740)),
    ("3_drag_outline.png", "zms2_3_drag_green.png", (1100, 0, 2720, 780)),
    ("4_pad_place.png", "zms2_4_pad_place.png", (720, 0, 2720, 760)),
    ("5_zed_setup.png", "zms2_5_setup_group.png", (1030, 450, 2810, 1700)),
]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, src, box in PICS:
        im = Image.open(os.path.join(SHOTS, src)).convert("RGB")
        if box:
            im = im.crop(box)
        if name.endswith(".jpg"):
            im = im.resize((2560, round(im.size[1] * 2560 / im.size[0])), Image.LANCZOS)
            im.save(os.path.join(OUT, name), "JPEG", quality=95, subsampling=0, optimize=True)
        else:
            im.save(os.path.join(OUT, name))
        print(name, im.size)
