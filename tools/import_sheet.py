"""Import M87's painted character sheet (5x3 cells of 256px on black) as the 128px player sheet."""
import os
from collections import deque

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def key_black(cell, thresh=16):
    """Flood-fill near-black background from the cell border -> transparent."""
    h, w, _ = cell.shape
    lum = cell[:, :, :3].max(2)
    bg = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        q.append((0, x)); q.append((h - 1, x))
    for y in range(h):
        q.append((y, 0)); q.append((y, w - 1))
    while q:
        y, x = q.popleft()
        if bg[y, x] or lum[y, x] > thresh:
            continue
        bg[y, x] = True
        if y > 0: q.append((y - 1, x))
        if y < h - 1: q.append((y + 1, x))
        if x > 0: q.append((y, x - 1))
        if x < w - 1: q.append((y, x + 1))
    out = np.dstack([cell[:, :, :3], np.where(bg, 0, 255)]).astype(np.uint8)
    return out


def build(src, dst):
    im = np.asarray(Image.open(src).convert("RGB"))
    sheet = np.zeros((128 * 3, 128 * 5, 4), np.uint8)
    for r in range(3):
        for c in range(5):
            cell = key_black(im[r * 256:(r + 1) * 256, c * 256:(c + 1) * 256])
            small = np.asarray(Image.fromarray(cell, "RGBA").resize((128, 128), Image.LANCZOS)).copy()
            a = small[:, :, 3]
            small[:, :, 3] = np.where(a > 110, 255, 0)          # crisp edge
            # soft ground shadow under the feet
            yy, xx = np.mgrid[0:128, 0:128]
            m = (((xx - 63.5) / 22) ** 2 + ((yy - 120) / 4.5) ** 2 <= 1) & (small[:, :, 3] == 0)
            small[m] = (8, 7, 5, 90)
            sheet[r * 128:(r + 1) * 128, c * 128:(c + 1) * 128] = small
    Image.fromarray(sheet, "RGBA").save(dst)


if __name__ == "__main__":
    build(os.path.join(ROOT, "art_src", "jaeger_sheet_ref.jpg"), os.path.join(ROOT, "art", "player.png"))


def build_alien(src, dst, width=384):
    """M87's single Dornläufer pose (faces left, on black) -> transparent, facing right,
    scaled to `width` px (shown at 0.25 scale in game)."""
    im = np.asarray(Image.open(src).convert("RGB"))
    cut = key_black(im, thresh=18)
    ys, xs = np.nonzero(cut[:, :, 3])
    cut = cut[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h = int(cut.shape[0] * width / cut.shape[1])
    small = np.asarray(Image.fromarray(cut, "RGBA").resize((width, h), Image.LANCZOS)).copy()
    small[:, :, 3] = np.where(small[:, :, 3] > 110, 255, 0)
    small = small[:, ::-1]
    pad = 8
    out = np.zeros((h + pad, width, 4), np.uint8)
    out[:h] = small
    yy, xx = np.mgrid[0:h + pad, 0:width]
    m = (((xx - width * 0.55) / (width * 0.36)) ** 2 + ((yy - (h - 2)) / 6) ** 2 <= 1) & (out[:, :, 3] == 0)
    out[m] = (8, 7, 5, 90)
    Image.fromarray(out, "RGBA").save(dst)
