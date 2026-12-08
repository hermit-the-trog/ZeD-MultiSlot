"""Multi-Slot 1.0's Workshop gallery from the in-game frames (Dec 7 2026).

usage: python -I tools/gallery/build_gallery.py <raw folder> [<out folder>]

<raw folder> holds what tests/qa/zedqa_zms_gallery.lua shot (zgal_<move>_<nn>.png, zgal_full_screen.png,
zgal_setup.png) and zgal_log.txt, its "ZEDQA zgal" lines from console.txt. Kept outside the repo (the frames are large):
Zomboid/Screenshots/gallery_zms_1_0/raw.

Built in layers, never from a finished picture (Hermit, Dec 4 2026: "save all the parts as layers"):
  1. the raw game frame, cropped close on the Character window with a little of the world beside it (his pick, Dec 7)
  2. the pointer, drawn where the log says it was (the game's screenshot has none); none in the controller move
Each composed frame is saved beside the raw folder, in layers/<move>/frameNN.png, then the GIF is packed from those (gifpack.py, the
palette made across the loop) as the last step, under Steam's 2 MB a picture. The stills go out as JPGs under 2 MB.
"""
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gifpack  # noqa: E402

CAP = 2_000_000                      # Steam's gallery cap, counted as 2,000,000 bytes
MOVES = [("drag", "1_drag"), ("turn", "2_turn"), ("arrange", "3_arrange"), ("pad", "4_pad"), ("bag", "5_bag")]
STILLS = [("zgal_full_screen", "6_full_screen"), ("zgal_setup", "7_setup")]
MARGIN = 48                          # world shown beside the window in a close crop

# the pointer: the classic arrow, 1 = black edge, 2 = white fill
ARROW = [
    "1",
    "11",
    "121",
    "1221",
    "12221",
    "122221",
    "1222221",
    "12222221",
    "122222221",
    "1222222221",
    "12222211111",
    "1221221",
    "121 1221",
    "11  1221",
    "1    1221",
    "     1221",
    "      11",
]
SCALE = 2


def arrow_layer():
    w = max(len(r) for r in ARROW)
    im = Image.new("RGBA", (w * SCALE, len(ARROW) * SCALE), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for y, row in enumerate(ARROW):
        for x, ch in enumerate(row):
            if ch in "12":
                c = (0, 0, 0, 255) if ch == "1" else (255, 255, 255, 255)
                d.rectangle([x * SCALE, y * SCALE, x * SCALE + SCALE - 1, y * SCALE + SCALE - 1], fill=c)
    return im


def read_log(path):
    ptr, win, note = {}, {}, {}
    for line in open(path, encoding="utf8", errors="replace"):
        m = re.search(r"ZEDQA zgal ptr (zgal_\w+?_\d+) (-?\d+) (-?\d+) (up|down)", line)
        if m:
            ptr[m.group(1)] = (int(m.group(2)), int(m.group(3)), m.group(4))
        m = re.search(r"ZEDQA zgal win (zgal_\w+?_\d+) (-?\d+) (-?\d+) (\d+) (\d+)", line)
        if m:
            win[m.group(1)] = tuple(int(m.group(i)) for i in range(2, 6))
        m = re.search(r"ZEDQA zgal frame (zgal_\w+?_\d+) ?(.*)$", line)
        if m:
            note[m.group(1)] = m.group(2).strip()
    return ptr, win, note


def duration(i, n, text):
    if i == 0:
        return 1200
    if i == n - 1:
        return 1800
    if "held" in text or "put down" in text or "let go" in text or "turned by R" in text or "A turns" in text:
        return 900
    if "untidy" in text:
        return 900
    return 420


def build_move(raw, out, move, name, ptr, win, note, arrow):
    frames = sorted(f[:-4] for f in os.listdir(raw) if re.fullmatch(r"zgal_%s_\d+\.png" % move, f))
    if not frames:
        print("%s: no frames" % move)
        return None
    first = Image.open(os.path.join(raw, frames[0] + ".png"))
    W, H = first.size
    boxes = [win[f] for f in frames if f in win]
    if boxes:
        x0 = max(0, min(b[0] for b in boxes) - MARGIN)
        y0 = max(0, min(b[1] for b in boxes) - MARGIN)
        x1 = min(W, max(b[0] + b[2] for b in boxes) + MARGIN)
        y1 = min(H, max(b[1] + b[3] for b in boxes) + MARGIN)
    else:
        x0, y0, x1, y1 = 0, 0, W, H
    x1 -= (x1 - x0) % 2
    y1 -= (y1 - y0) % 2
    lay = os.path.join(os.path.dirname(os.path.abspath(raw)), "layers", move)   # beside raw/, outside the repo
    os.makedirs(lay, exist_ok=True)
    paths, durs = [], []
    for i, f in enumerate(frames):
        im = Image.open(os.path.join(raw, f + ".png")).convert("RGBA").crop((x0, y0, x1, y1))
        pt = ptr.get(f)
        if pt and move != "pad":
            im.alpha_composite(arrow, (pt[0] - x0, pt[1] - y0)) if 0 <= pt[0] - x0 < im.width and 0 <= pt[1] - y0 < im.height else None
        p = os.path.join(lay, "frame%02d.png" % (i + 1))
        im.convert("RGB").save(p)
        paths.append(p)
        durs.append(duration(i, len(frames), note.get(f, "")))
    gif = os.path.join(out, name + ".gif")
    tol = 0
    while True:
        n = gifpack.pack(lambda k: (np.asarray(Image.open(paths[k]).convert("RGB")), None), len(paths), durs, gif, tol=tol)
        size = os.path.getsize(gif)
        print("%s: %d frames -> %d kept, %dx%d, %.2f MB (tol %d)" % (name, len(paths), n, x1 - x0, y1 - y0, size / 1e6, tol))
        if size <= CAP or tol >= 24:
            break
        tol += 6
    if os.path.getsize(gif) > CAP:
        print("STOP: %s is over 2 MB" % name)
    return gif


def build_still(raw, out, src, name):
    p = os.path.join(raw, src + ".png")
    if not os.path.isfile(p):
        print("%s: no picture" % src)
        return None
    im = Image.open(p).convert("RGB")
    dst = os.path.join(out, name + ".jpg")
    for q in (95, 92, 90, 85):
        im.save(dst, "JPEG", quality=q, subsampling=0, optimize=True)
        if os.path.getsize(dst) <= CAP:
            break
    print("%s: %dx%d JPG, %.2f MB" % (name, im.width, im.height, os.path.getsize(dst) / 1e6))
    return dst


def main():
    raw = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.dirname(HERE)), "workshop", "gallery_1_0")
    os.makedirs(out, exist_ok=True)
    ptr, win, note = read_log(os.path.join(raw, "zgal_log.txt"))
    arrow = arrow_layer()
    for move, name in MOVES:
        build_move(raw, out, move, name, ptr, win, note, arrow)
    for src, name in STILLS:
        build_still(raw, out, src, name)


if __name__ == "__main__":
    main()
