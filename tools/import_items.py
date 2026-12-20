"""Import M87's item sheet (5x5, labels under each item) -> art/items.png atlas (48px icons)."""
import numpy as np
from PIL import Image

from import_flora import to_sprite

ITEMS = ["messer", "notaxt", "plasmaschneider", "brechstange", "schweissgeraet",
         "multitool", "taschenlampe", "leuchtstab", "signalfackel", "verband",
         "medikit", "schmerzmittel", "schiene", "notration", "wasserflasche",
         "wasserfilter", "alienfrucht", "tierfleisch", "schrott", "metallplatte",
         "kabel", "lianenseil", "energiezelle", "sauerstoff", "tierblut"]
ROWS = [(37, 178), (239, 378), (436, 577), (640, 774), (836, 972)]
ICON = 48


def build(src, dst):
    im = np.asarray(Image.open(src).convert("RGB")).astype(np.int32)
    cw = im.shape[1] / 5
    atlas = np.zeros((ICON * 5, ICON * 5, 4), np.uint8)
    for i in range(25):
        r, c = divmod(i, 5)
        y0, y1 = ROWS[r]
        px = im[y0 - 4:y1 + 4, int(c * cw):int((c + 1) * cw)]
        spr = to_sprite(px, ICON - 4, ICON - 4, sat=0.9, val=0.97)
        h, w, _ = spr.shape
        oy, ox = r * ICON + (ICON - h) // 2, c * ICON + (ICON - w) // 2
        atlas[oy:oy + h, ox:ox + w] = spr
    Image.fromarray(atlas, "RGBA").save(dst)
