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
    ("1_two_bags.png", "hand_2_ground_to_bag_square.png", None),
    ("2_drag_outline.png", "hand_1_mouse_drag_turn.png", (0, 0, 1660, 575)),
    ("3_narrow_keeps_spots.png", "hand_4_narrow_keeps_spots.png", None),
    ("4_zed_setup.png", "hand_3_zed_setup_group.png", None),
]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, src, box in PICS:
        im = Image.open(os.path.join(SHOTS, src)).convert("RGB")
        if box:
            im = im.crop(box)
        im.save(os.path.join(OUT, name))
        print(name, im.size)
