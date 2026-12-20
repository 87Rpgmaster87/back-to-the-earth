"""Rendered frames (anim2.js / anim.js) -> pixel sprite sheets for Godot.
Each sheet: rows down, up, right, left; one 160 px cell per frame. Plus a glow mask."""
import os, sys
import numpy as np
from PIL import Image, ImageFilter

PX = 160
DIRS = ["down", "up", "right", "left"]
ANIMS = {"walk": ("fr", 8), "run": ("fr", 8), "idle": ("fr2", 8), "sniff": ("fr2", 8), "attack": ("fr2", 8),
         "scratch": ("fr2", 8), "roar": ("fr2", 8), "hit": ("fr2", 4), "death": ("fr2", 8)}


def pix(path):
    im = Image.open(path).convert("RGBA")
    sm = np.asarray(im.resize((PX, PX), Image.BOX)).copy()
    a = sm[..., 3]
    solid = a > 110
    rgb = sm[..., :3].astype(np.float32)
    rgb[solid] = np.clip(rgb[solid] * (255.0 / np.maximum(a[solid, None], 1)), 0, 255)
    rgb = np.round(rgb / 16) * 16
    out = np.zeros((PX, PX, 4), np.uint8)
    out[solid, :3] = np.clip(rgb[solid], 0, 255)
    out[solid, 3] = 255
    p = np.pad(solid, 1)
    nb = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    out[nb & ~solid] = (12, 11, 9, 255)
    return out


def glow(sheet):
    r, g, b, a = [sheet[..., i].astype(np.int16) for i in range(4)]
    violet = (a > 0) & (b > g + 20) & (r > g)
    teal = (a > 0) & (g > r + 30) & (b > r + 20)
    out = np.zeros(sheet.shape, np.uint8)
    out[violet] = (190, 90, 255, 255)
    out[teal] = (80, 255, 230, 255)
    img = Image.fromarray(out, "RGBA")
    return Image.alpha_composite(img.filter(ImageFilter.GaussianBlur(1.5)), img)


if __name__ == "__main__":
    src, dst = sys.argv[1], sys.argv[2]
    for name, (folder, n) in ANIMS.items():
        sheet = np.zeros((4 * PX, n * PX, 4), np.uint8)
        for r, d in enumerate(DIRS):
            for f in range(n):
                sheet[r * PX:(r + 1) * PX, f * PX:(f + 1) * PX] = pix(os.path.join(src, folder, f"{name}_{d}_{f}.png"))
        Image.fromarray(sheet, "RGBA").save(os.path.join(dst, f"{name}.png"))
        glow(sheet).save(os.path.join(dst, f"{name}_glow.png"))
        print(name, sheet.shape)
