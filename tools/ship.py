"""Ship exterior (roof) – top-down hull of the crashed scout, overgrown.

gen_roof() -> (RGBA array, (ox, oy)) – world offset of the image.
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw

from gen_art import hx, BAYER4

OX, OY = 832, 536
RW, RH = 384, 208

HULL = ["#15181a", "#1f2427", "#2a3034", "#353c40", "#41494d", "#4e575b", "#5c6569", "#6c7578"]
PAINT = ["#3a372e", "#4a463a", "#5a5546", "#6a6453"]       # faded hull paint
RUSTC = ["#2e2219", "#3e2d20", "#4e3a28"]
GLASS = ["#0f1517", "#16201f", "#1f2c2c", "#2c3d3c", "#46595a"]
VINE = ["#142218", "#1c3020", "#2a4630", "#3b5f40"]


def _dist(mask, n=40):
    d = np.zeros(mask.shape, np.float32)
    cur = mask.copy()
    for i in range(n):
        d += cur
        e = cur.copy()
        e[1:, :] &= cur[:-1, :]
        e[:-1, :] &= cur[1:, :]
        e[:, 1:] &= cur[:, :-1]
        e[:, :-1] &= cur[:, 1:]
        cur = e
        if not cur.any():
            break
    return d


def _poly(points):
    im = Image.new("L", (RW, RH), 0)
    ImageDraw.Draw(im).polygon([(x - OX, y - OY) for x, y in points], fill=255)
    return np.asarray(im) > 0


def gen_roof():
    rng = random.Random(77)
    # --- silhouette (world coords)
    yy0, xx0 = np.mgrid[0:RH, 0:RW].astype(np.float32)
    WX, WY = xx0 + OX, yy0 + OY

    def sup(cx, cy, rx, ry, e):
        return (np.abs((WX - cx) / rx) ** e + np.abs((WY - cy) / ry) ** e) <= 1.0

    # streamlined hull: half-height profile along the ship axis
    xr = WX
    prof = np.zeros_like(xr)
    r_rear = (xr >= 846) & (xr < 900)
    prof[r_rear] = 76 * np.sin((xr[r_rear] - 846) / 54 * np.pi / 2) ** 0.6
    mid = (xr >= 900) & (xr < 1080)
    prof[mid] = 76
    r_nose = (xr >= 1080) & (xr <= 1210)
    prof[r_nose] = 76 * np.clip(np.cos((xr[r_nose] - 1080) / 130 * np.pi / 2), 0, 1) ** 0.7
    hull = (np.abs(WY - 640) <= prof) & (prof > 0.5)
    body = hull
    nose = hull & False
    rear = hull & False
    # swept wing stubs (curved leading edge)
    wing_t = _poly([(984, 570), (1070, 570), (1040, 556), (1004, 548), (990, 552)])
    wing_b = _poly([(984, 710), (1070, 710), (1040, 724), (1004, 732), (990, 728)])
    noz1 = sup(846, 616, 14, 11, 2.4)
    noz2 = sup(846, 664, 14, 11, 2.4)
    mask = body | nose | rear | wing_t | wing_b
    # anti-jag: smooth the silhouette once
    m = mask.astype(np.float32)
    sm = (m + np.roll(m, 1, 0) + np.roll(m, -1, 0) + np.roll(m, 1, 1) + np.roll(m, -1, 1)) / 5
    mask = sm >= 0.5
    h_noz = noz1 | noz2

    d = _dist(mask)
    yy, xx = np.mgrid[0:RH, 0:RW].astype(np.float32)
    # rounded hull: brightness rises with distance to edge, light from top-left
    v = np.clip(d / 34.0, 0, 1) ** 0.55
    # light direction bias using gradient of distance
    gy, gx = np.gradient(d)
    lit = np.clip(0.5 + (-gx * 0.35 - gy * 0.45), 0, 1)
    v = np.clip(v * 0.8 + lit * 0.25 - 0.08, 0, 1)
    rs = np.random.default_rng(3)
    grain = rs.random((RH, RW)).astype(np.float32)
    th = np.tile(BAYER4, (RH // 4 + 1, RW // 4 + 1))[:RH, :RW]
    idx = np.clip((v * (len(HULL) - 1) + th - 0.5 + (grain - 0.5) * 0.25).round(), 0, len(HULL) - 1).astype(int)
    img = np.zeros((RH, RW, 4), np.uint8)
    img[mask] = np.array([hx(c) for c in HULL], np.uint8)[idx][mask]

    def wx(x):
        return int(x - OX)

    def wy(y):
        return int(y - OY)

    # --- livery: two faded dark-red stripes
    for sy in (wy(626), wy(654)):
        band = mask & (np.abs(yy - sy) < 2.5) & (xx > wx(880)) & (xx < wx(1118))
        pidx = np.clip((v * 2 + th - 0.5).round(), 0, 2).astype(int)
        img[band] = np.array([hx(c) for c in ["#3a2420", "#4a2e27", "#5a3a30"]], np.uint8)[pidx][band]
    # --- panel seams
    seam = np.zeros_like(mask)
    for x in range(wx(904), wx(1100), 32):
        seam[:, x] = True
    for i, x in enumerate(range(wx(904), wx(1100), 32)):
        for y in ((wy(604), wy(676)) if i % 2 else (wy(612), wy(668))):
            seam[y, x:x + 32] = True
    seam |= mask & (np.abs(d - 7) < 0.5)
    seam &= mask & (d > 2)
    img[seam] = hx(HULL[1])
    hl = np.roll(seam, 1, axis=1) & mask & ~seam
    img[hl & (v > 0.3)] = hx(HULL[6])
    # rivets
    for x in range(wx(904) + 4, wx(1100), 12):
        for y in (wy(596), wy(684)):
            if mask[y, x]:
                img[y, x] = hx(HULL[7])
    # dorsal spine
    sp = mask & (np.abs(yy - wy(640)) <= 3) & (xx > wx(880)) & (xx < wx(1120))
    img[sp] = hx(HULL[5])
    img[mask & (np.abs(yy - wy(637)) < 0.6) & (xx > wx(880)) & (xx < wx(1120))] = hx(HULL[7])
    img[mask & (np.abs(yy - wy(643)) < 0.6) & (xx > wx(880)) & (xx < wx(1120))] = hx(HULL[2])
    # stencil marking (faded ochre chevrons)
    for i in range(4):
        x0 = wx(1010) + i * 6
        for k in range(4):
            for yy0 in (wy(612) + k, wy(668) - k):
                img[yy0, x0 + k:x0 + k + 2] = hx("#6a5a35")
    # --- cockpit glass
    glass = sup(1158, 640, 30, 30, 2.2) & (WX >= 1132) & mask
    gm = glass.copy()
    for _ in range(4):   # keep a hull rim around the glass
        gm &= np.roll(mask, 1, 1) & np.roll(mask, -1, 1) & np.roll(mask, 1, 0) & np.roll(mask, -1, 0)
    glass = gm & ~(np.roll(~mask, -4, 1)) & ~(np.roll(~mask, -6, 1))
    gd = _dist(glass, 12)
    gidx = np.clip((gd / 5).round(), 0, 3).astype(int)
    img[glass] = np.array([hx(c) for c in GLASS], np.uint8)[gidx][glass]
    # glass glints + crack
    for (x, y) in [(1140, 622), (1141, 622), (1142, 623), (1152, 628)]:
        img[wy(y), wx(x)] = hx(GLASS[4])
    for t in range(18):
        x, y = 1150 - t * 0.8, 636 + t * 0.9 + math.sin(t) * 1.2
        if glass[wy(y), wx(x)]:
            img[wy(y), wx(x)] = hx("#5a6a68")
    # frame
    gedge = glass & ~np.roll(glass, 1, 0) | glass & ~np.roll(glass, -1, 0) | glass & ~np.roll(glass, 1, 1) | glass & ~np.roll(glass, -1, 1)
    img[gedge] = hx(HULL[1])
    # --- engine nozzles
    nd = _dist(h_noz, 10)
    img[h_noz] = np.array([hx(c) for c in ["#1a1c1d", "#2b2f31", "#3a3f42", "#2b2f31", "#15171a"]], np.uint8)[np.clip(nd.astype(int), 0, 4)][h_noz]
    for cy in (616, 664):
        for y in range(cy - 7, cy + 8):
            img[wy(y), wx(834):wx(838)] = hx("#0c0d0e")
    # scorch near engines
    scn = np.asarray(Image.fromarray((rs.random((RH // 6 + 2, RW // 6 + 2)) * 255).astype(np.uint8)).resize((RW // 6 * 6 + 12, RH // 6 * 6 + 12), Image.BICUBIC), np.float32)[:RH, :RW] / 255
    heat = np.clip((wx(912) - xx) / 50.0, 0, 1)
    sc = mask & ((scn * 0.6 + heat * 0.8 + (th - 0.5) * 0.15) > 0.9)
    img[sc] = hx("#1f1d1a")
    sc2 = mask & ((scn * 0.6 + heat * 0.8 + (th - 0.5) * 0.15) > 1.1)
    img[sc2] = hx("#151413")
    # sensor dome + vents + antenna
    dome = ((xx - wx(1062)) ** 2 + (yy - wy(640)) ** 2) < 81
    img[dome] = hx(GLASS[2])
    img[dome & (((xx - wx(1059)) ** 2 + (yy - wy(637)) ** 2) < 6)] = hx(GLASS[4])
    ring = dome ^ (((xx - wx(1062)) ** 2 + (yy - wy(640)) ** 2) < 49)
    img[ring] = hx(HULL[1])
    for (vx, vy) in [(930, 606), (930, 666)]:
        for k in range(5):
            img[wy(vy) + k * 2, wx(vx):wx(vx) + 14] = hx(HULL[0])
            img[wy(vy) + k * 2 + 1, wx(vx):wx(vx) + 14] = hx(HULL[5])
    for t in range(16):
        x, y = 1080 + t, 600 - t
        img[wy(y), wx(x)] = hx(HULL[6])
    img[wy(584) - 1:wy(584) + 1, wx(1096) - 1:wx(1096) + 1] = hx("#6a3a2a")
    # --- hatch outline (bottom) + breach (top)
    for x in range(wx(974), wx(1010)):
        img[wy(700), x] = hx(HULL[0])
        img[wy(706), x] = hx(HULL[0])
    for y in range(wy(700), wy(707)):
        img[y, wx(974)] = hx(HULL[0])
        img[y, wx(1009)] = hx(HULL[0])
    br = _poly([(942, 570), (970, 570), (966, 584), (958, 590), (948, 586)])
    img[br] = hx("#08090a")
    bre = br & ~np.roll(br, 1, 0) | br & ~np.roll(br, -1, 1) | br & ~np.roll(br, 1, 1)
    img[bre] = hx(HULL[6])
    # --- rust streaks
    for _ in range(22):
        x, y = rng.randint(wx(900), wx(1100)), rng.randint(wy(580), wy(700))
        ln = rng.randint(4, 14)
        for k in range(ln):
            if mask[y + k if y + k < RH else y, x]:
                img[min(RH - 1, y + k), x] = hx(rng.choice(RUSTC))
    # --- overgrowth: moss patches, vines, fallen leaves
    moss_n = np.asarray(Image.fromarray((rs.random((RH // 8 + 2, RW // 8 + 2)) * 255).astype(np.uint8)).resize((RW // 8 * 8 + 16, RH // 8 * 8 + 16), Image.BICUBIC), np.float32)[:RH, :RW] / 255
    edge_w = np.clip(1 - d / 14.0, 0, 1)
    moss = mask & ((moss_n * 0.8 + edge_w * 0.5 + (th - 0.5) * 0.2) > 0.95)
    img[moss] = np.array([hx(c) for c in VINE], np.uint8)[np.clip((moss_n * 4).astype(int), 0, 3)][moss]
    for _ in range(30):
        x, y = rng.randint(0, RW - 1), rng.randint(0, RH - 1)
        if not mask[y, x]:
            continue
        for step in range(rng.randint(15, 50)):
            x = min(RW - 2, max(1, x + rng.choice([-1, 0, 1, 1])))
            y = min(RH - 2, max(1, y + rng.choice([-1, 0, 1])))
            if mask[y, x]:
                img[y, x] = hx(VINE[2])
                if rng.random() < 0.3:
                    img[y, x + 1] = hx(VINE[3])
                    img[y + 1, x] = hx(VINE[0])
    for _ in range(90):
        x, y = rng.randint(1, RW - 4), rng.randint(1, RH - 3)
        if mask[y, x] and mask[y, x + 2]:
            col = hx(rng.choice(["#3d4a2c", "#4a4a2c", "#54482f", "#2f4430"]))
            img[y, x:x + 3] = col
            img[y + 1, x + 1] = col
    # --- outline
    a = img[:, :, 3] > 0
    o = np.zeros_like(a)
    o[1:, :] |= a[:-1, :]
    o[:-1, :] |= a[1:, :]
    o[:, 1:] |= a[:, :-1]
    o[:, :-1] |= a[:, 1:]
    o &= ~a
    img[o] = hx("#0d0f10")
    return img, (OX, OY)


# ---------------------------------------------------------------- shared hull geometry
WALL_T = 5


def hull_profile(xr):
    prof = np.zeros_like(xr, dtype=np.float32)
    r_rear = (xr >= 846) & (xr < 900)
    prof[r_rear] = 76 * np.sin((xr[r_rear] - 846) / 54 * np.pi / 2) ** 0.6
    mid = (xr >= 900) & (xr < 1080)
    prof[mid] = 76
    r_nose = (xr >= 1080) & (xr <= 1210)
    prof[r_nose] = 76 * np.clip(np.cos((xr[r_nose] - 1080) / 130 * np.pi / 2), 0, 1) ** 0.7
    return prof


def hull_layout(w, h):
    """World-size masks: hull, wall band, floor. Openings: hatch (bottom), breach (top),
    bulkheads with doors between rear room / main room / cockpit."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    prof = hull_profile(xx)
    hull = (np.abs(yy - 640) <= prof) & (prof > 0.5)
    inner = (np.abs(yy - 640) <= prof - WALL_T) & (prof > WALL_T + 0.5)
    # inner also needs horizontal inset at the rear/nose tips
    inner &= (xx >= 846 + WALL_T + 2) & (xx <= 1210 - WALL_T - 6)
    band = hull & ~inner
    # bulkheads
    for bx in (926, 1094):
        bh = (xx >= bx) & (xx < bx + 4) & inner & ~((yy >= 624) & (yy < 656))
        band |= bh
    # openings
    band &= ~((xx >= 976) & (xx < 1008) & (yy > 690))        # hatch
    band &= ~((xx >= 948) & (xx < 1012) & (yy < 590))        # breach (fallen tree)
    floor = hull & ~band
    return hull, band, floor


def band_rects(band, cell=4):
    """Approximate the wall band with merged rectangles (for collision / occluders)."""
    h, w = band.shape
    rects = []
    ys, xs = np.nonzero(band)
    if len(xs) == 0:
        return rects
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    for y in range(y0 - y0 % cell, y1, cell):
        run = None
        for x in range(x0 - x0 % cell, x1 + cell, cell):
            blk = band[y:y + cell, x:x + cell]
            full = blk.size > 0 and blk.mean() >= 0.5
            if full and run is None:
                run = x
            elif not full and run is not None:
                rects.append((run, y, x, y + cell))
                run = None
    return rects


# ---------------------------------------------------------------- interior (M87's paint-over)
INT_X0, INT_Y0, INT_X1, INT_Y1 = 840, 556, 1216, 724     # world box
INT_Z = 4                                                # px per world px


def gen_interior(src_path):
    """Map M87's interior paint-over (a 427x240-world-px screenshot centred on (1025, 640))
    onto the hull: crop, resample to 4x world, mask with the hull outline, tame JPEG noise."""
    src = Image.open(src_path).convert("RGB")
    sx, sy = src.width / 427.0, src.height / 240.0
    ox, oy = 1025 - 213, 640 - 120
    box = ((INT_X0 - ox) * sx, (INT_Y0 - oy) * sy, (INT_X1 - ox) * sx, (INT_Y1 - oy) * sy)
    W, H = (INT_X1 - INT_X0) * INT_Z, (INT_Y1 - INT_Y0) * INT_Z
    img = src.resize((W, H), Image.LANCZOS, box=box)
    img = img.quantize(colors=96, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGBA")
    arr = np.asarray(img).copy()
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    wx = INT_X0 + (xx + 0.5) / INT_Z
    wy = INT_Y0 + (yy + 0.5) / INT_Z
    prof = hull_profile(wx)
    hull = (np.abs(wy - 640) <= prof + 0.5) & (prof > 0.5)
    arr[~hull] = 0
    return arr, (INT_X0, INT_Y0)


# Furniture in the paint-over that blocks movement: world rects (x0, y0, x1, y1)
INTERIOR_SOLIDS = [
    (887, 592, 923, 611),    # lockers top-left
    (866, 604, 884, 628),    # rear machine
    (934, 598, 959, 621),    # crate
    (1027, 594, 1049, 610),  # orange crate
    (1059, 594, 1085, 619),  # generator
    (1102, 584, 1164, 606),  # cockpit console bank
    (1111, 634, 1139, 653),  # pilot console
    (1167, 620, 1186, 652),  # side panels
    (935, 660, 959, 680),    # crate bottom
    (1056, 664, 1083, 688),  # machine bottom
    (900, 672, 910, 702),    # cabinets bottom-left
]
