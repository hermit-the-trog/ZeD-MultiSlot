"""Writes a 1920 x 1080 animated GIF small enough for Steam's gallery (2 MB a picture): one 255-colour palette made
from frames across the loop, one base frame dithered once (so what holds still never shimmers), each frame storing
only the pixels that changed since the one before (the rest transparent, index 255, so it compresses to almost nothing), and frames
that repeat merged into one longer frame. Shared by the gallery animators."""
import numpy as np
from PIL import Image

TRANSPARENT = 255
MOVING_COLOURS = 96         # of the 255, kept for what moves
COLOURFUL = 56              # ... and for the colourful things that hold still (the bowls, the salad, the band's blues)


def _cut(px, k):
    """k colours (median cut) for a list of RGB pixels, as a flat palette list of exactly 3k values"""
    w = 1024
    px = np.concatenate([px, np.repeat(px[-1:], (-len(px)) % w, axis=0)], axis=0).reshape(-1, w, 3)
    c = Image.fromarray(np.ascontiguousarray(px)).quantize(colors=k, method=Image.Quantize.MEDIANCUT,
                                                            dither=Image.Dither.NONE).getpalette()[:3 * k]
    return c + c[:3] * ((3 * k - len(c)) // 3)


def _diverse(px, k):
    """k colours for a list of RGB pixels, each colour (in 32 steps a channel) counted by the square root of how
    often it appears rather than by its pixels: a few orange bowls get their colours beside a big blue band"""
    b = (px >> 3).astype(np.int32)
    code = (b[:, 0] << 10) | (b[:, 1] << 5) | b[:, 2]
    u, inv, cnt = np.unique(code, return_inverse=True, return_counts=True)
    mean = np.zeros((len(u), 3))
    np.add.at(mean, inv.ravel(), px.astype(np.float64))
    mean /= cnt[:, None]
    rep = np.maximum(1, np.round(np.sqrt(cnt))).astype(int)
    return _cut(np.repeat(mean.round().astype(np.uint8), rep, axis=0), k)


FOCUS_COLOURS = 40          # ... and, when given, for the character himself (focus)


def pack(get, n, durations, path, key=None, tol=0, exact=(), focus=None, dither=True):
    """get(i) -> (RGB uint8 array, bool mask of the pixels that must be re-coloured in every frame, or None); n
    frames; durations: ms each. The palette is made from frames across the whole loop (made from the first frame
    alone, everything the lights switch on later had no colours of its own: skin went yellow, food grey, the light
    pools blue). The base is frame `key` (default the last, when every light is on), dithered once; each frame
    re-colours, undithered, only the pixels that differ from it. tol: a pixel already showing a colour within tol
    (0-255, each channel) of what this frame wants keeps it, so tiny shifts cost nothing. exact: colours given their
    own palette entry (the caption's inks: median cut alone turned the pink note mauve). What moves gets
    MOVING_COLOURS of the palette to itself, colourful things that hold still COLOURFUL. Returns the number of frames
    written."""
    key = n - 1 if key is None else key
    cache = {}

    def frame(i):
        if i not in cache:
            cache[i] = get(i)
        return cache[i]

    picks = sorted(set([0, n // 4, n // 2, (3 * n) // 4, key]))
    keyf = frame(key)[0]
    # what moves (him, the balloon's notes, the lettering) is re-coloured undithered in every frame, so it gets
    # colours of its own; what holds still is dithered and gets the rest (one palette for both left his skin yellow)
    moving = np.zeros(keyf.shape[:2], bool)
    for i in picks:
        if i not in (0, key):
            moving |= np.abs(frame(i)[0].astype(np.int16) - keyf).max(axis=2) > max(tol, 2)
    exact = list(dict.fromkeys(tuple(int(v) for v in c) for c in exact))
    mov = np.concatenate([frame(i)[0][moving] for i in picks], axis=0)
    still = np.concatenate([keyf[~moving], frame(0)[0].reshape(-1, 3)], axis=0)
    # colourful things that hold still (the orange bowls, the salad) get colours of their own too: by pixel count,
    # median cut gives nearly all to the grey room, and the bowls went grey and speckled
    chroma = still.max(axis=1).astype(np.int16) - still.min(axis=1)
    bright = still[chroma > 30]
    k_mov = MOVING_COLOURS if len(mov) > 4000 else 0
    k_col = COLOURFUL if len(bright) > 4000 else 0
    # focus: the character's own pixels (an RGB list). In a picture where the room itself changes (03: the restroom is
    # drawn once he steps in) nearly the whole room counts as moving, the moving colours go to it, and his hair and
    # skin came out speckled pink and yellow
    k_foc = FOCUS_COLOURS if focus is not None and len(focus) > 1000 else 0
    k_still = 255 - len(exact) - k_mov - k_col - k_foc
    cols = (_cut(still, k_still) + (_diverse(bright, k_col) if k_col else []) + (_cut(mov, k_mov) if k_mov else [])
            + (_diverse(np.asarray(focus, np.uint8), k_foc) if k_foc else []) + [v for c in exact for v in c])
    pal = Image.new("P", (1, 1))
    pal.putpalette(cols + cols[-3:])       # entry 255 (the transparent one) repeats 254: on a tie the lower one wins
    for i in picks:
        if i != key: cache.pop(i, None)
    keyf, mk = frame(key)
    base = np.asarray(Image.fromarray(keyf).quantize(palette=pal, dither=Image.Dither.FLOYDSTEINBERG if dither else Image.Dither.NONE)).copy()
    rgb = np.asarray(pal.getpalette()[:765], dtype=np.int16).reshape(-1, 3)
    idx = []
    for i in range(n):
        fr, m = (keyf, mk) if i == key else get(i)
        if m is None:
            m = np.zeros(fr.shape[:2], bool)
        if mk is not None:
            m = m | mk
        # within tol of the base frame counts as the same: the raw game frames vary by a shade here and there
        m = m | (np.abs(fr.astype(np.int16) - keyf).max(axis=2) > tol)
        if not m.any():
            idx.append(base); continue
        q = np.asarray(Image.fromarray(fr).quantize(palette=pal, dither=Image.Dither.NONE))
        a = np.where(m, q, base)
        if tol and idx:
            prev = idx[-1]
            close = m & (np.abs(rgb[prev] - fr.astype(np.int16)).max(axis=2) <= tol)
            a = np.where(close, prev, a)
        idx.append(a)
    if any((a == TRANSPARENT).any() for a in idx):
        raise SystemExit("palette index 255 used by a pixel: it is the transparent one")
    # merge repeats
    keep, durs = [], []
    for i, a in enumerate(idx):
        if keep and np.array_equal(a, idx[keep[-1]]):
            durs[-1] += durations[i]
        else:
            keep.append(i); durs.append(durations[i])
    if len(keep) > 1 and np.array_equal(idx[keep[-1]], idx[keep[0]]):    # the loop's end is its start: fold it in
        durs[0] += durs.pop(); keep.pop()
    imgs, prev = [], None
    for i in keep:
        a = idx[i]
        out = a if prev is None else np.where(a == prev, TRANSPARENT, a).astype(np.uint8)
        im = Image.fromarray(out.astype(np.uint8), "P"); im.putpalette(pal.getpalette()[:765] + [0, 255, 0])
        imgs.append(im); prev = a
    imgs[0].save(path, save_all=True, append_images=imgs[1:], duration=durs, loop=0, optimize=False, disposal=1,
                 transparency=TRANSPARENT)
    return len(keep)


def check(path, frames_expected=None):
    """reads the GIF back and returns the composited frames (to confirm what a viewer shows)"""
    g = Image.open(path)
    out = []
    for k in range(g.n_frames):
        g.seek(k); out.append(np.asarray(g.convert("RGB")))
    return out
