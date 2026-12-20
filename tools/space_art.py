"""Space-part art (preview): intact ship interior, clean hull shell, starfield, planet, engine plume.

Run:  python3 tools/space_art.py
Writes art/space/*.png. The intact interior is derived from M87's wreck paint-over
(art/ship_interior.png): furniture that survives is kept, damage/plants are replaced
by clean floor tiles, new props are drawn on top. Same hull, same size.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "art", "space")
os.makedirs(OUT, exist_ok=True)


def hx(c, a=255):
    c = c.lstrip("#")
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


# ------------------------------------------------------------------ helpers
def erode_dist(mask, n):
    """Chebyshev-ish distance to the outside, capped at n (no scipy here)."""
    d = np.zeros(mask.shape, np.int32)
    cur = mask.copy()
    for _ in range(n):
        d += cur
        e = cur.copy()
        e[1:, :] &= cur[:-1, :]
        e[:-1, :] &= cur[1:, :]
        e[:, 1:] &= cur[:, :-1]
        e[:, :-1] &= cur[:, 1:]
        cur = e
    return d


class Px:
    """Draws chunky pixel art at 1/2 resolution, pasted back nearest-upscaled (art px = 2 image px)."""

    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w // 2, h // 2), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def rect(self, x0, y0, x1, y1, fill, outline=None):
        self.d.rectangle([x0 // 2, y0 // 2, x1 // 2 - 1, y1 // 2 - 1], fill=fill, outline=outline)

    def ell(self, x0, y0, x1, y1, fill, outline=None):
        self.d.ellipse([x0 // 2, y0 // 2, x1 // 2 - 1, y1 // 2 - 1], fill=fill, outline=outline)

    def line(self, pts, fill, w=1):
        self.d.line([(x // 2, y // 2) for x, y in pts], fill=fill, width=w)

    def box(self, x0, y0, x1, y1, top, face=16, shadow=True):
        """3/4 top-down box: drop shadow, lit top, darker front face, rim light."""
        if shadow:
            self.rect(x0 + 6, y0 + 8, x1 + 6, y1 + 8, (0, 0, 0, 90))
        dark = tuple(int(c * 0.62) for c in top[:3]) + (255,)
        hi = tuple(min(255, int(c * 1.28) + 8) for c in top[:3]) + (255,)
        self.rect(x0, y0, x1, y1, OUTL)
        self.rect(x0 + 2, y0 + 2, x1 - 2, y1 - face, top)
        self.rect(x0 + 2, y1 - face, x1 - 2, y1 - 2, dark)
        self.rect(x0 + 2, y0 + 2, x1 - 2, y0 + 4, hi)
        self.rect(x0 + 2, y0 + 2, x0 + 4, y1 - face, hi)

    def up(self):
        return self.im.resize((self.im.width * 2, self.im.height * 2), Image.NEAREST)


# palette (sampled from the paint-over so new props sit in the same light)
OUTL = hx("#16181b")
M0, M1, M2, M3, M4 = hx("#2b2f35"), hx("#3a3f46"), hx("#4a5058"), hx("#5d646c"), hx("#767d84")
SCR = hx("#1d3a3c")
SCR_HI = hx("#5fb3a8")
WARM = hx("#8a5a3a")
CLOTH = hx("#3b4a5e")
CLOTH_HI = hx("#52647c")
WHITE = hx("#9aa3a6")
HAZ_Y = hx("#9a7a2a")


def gen_interior():
    src = Image.open(os.path.join(ROOT, "art", "ship_interior.png")).convert("RGBA")
    a = np.asarray(src).copy()
    H, W = a.shape[:2]
    hull = a[:, :, 3] > 0

    # --- clean floor: pick the least-damaged 64px tiles of the grid (origin 25,27)
    GX, GY, T = 25, 27, 64
    cells = []
    for cy in range(GY + 4 * T, GY + 7 * T, T):
        for cx in range(GX + 9 * T, GX + 15 * T, T):
            c = a[cy:cy + T, cx:cx + T, :3].astype(np.float32)
            if c.shape[:2] != (T, T):
                continue
            cells.append((c.std(axis=(0, 1)).sum(), cx, cy))
    cells.sort()
    tiles = [a[cy:cy + T, cx:cx + T].copy() for _, cx, cy in cells[:4]]
    rng = random.Random(4)
    floor = np.zeros_like(a)
    for ty in range(-1, H // T + 2):
        for tx in range(-1, W // T + 2):
            t = tiles[rng.randrange(len(tiles))]
            x0, y0 = GX + tx * T, GY + ty * T
            xs0, ys0 = max(x0, 0), max(y0, 0)
            xs1, ys1 = min(x0 + T, W), min(y0 + T, H)
            if xs1 <= xs0 or ys1 <= ys0:
                continue
            floor[ys0:ys1, xs0:xs1] = t[ys0 - y0:ys1 - y0, xs0 - x0:xs1 - x0]

    keep = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in [
        (90, 40, 340, 300),      # lockers + cabinets (rear room)
        (325, 30, 372, 470),     # rear bulkhead pipe
        (1005, 30, 1046, 640),   # cockpit bulkhead
        (1046, 56, 1480, 352),   # cockpit console bank + side panels
        (1046, 352, 1200, 398),  # pilot console
    ]:
        keep[y0:y1, x0:x1] = True
    out = np.where(keep[:, :, None], a, floor)
    # bulkhead pipe continues down to the hull (the wreck's was buried in plants)
    seg = a[300:420, 325:372]
    for y in range(470, H, 120):
        h = min(120, H - y)
        out[y:y + h, 325:372] = seg[:h]
    out[:, :, 3] = 255
    img = Image.fromarray(out)

    # --- new props
    p = Px(W, H)
    # mess table (Hauptraum) + 4 stools
    for sx in (600, 744):
        p.box(sx, 240, sx + 40, 276, M1, face=10)
    p.box(564, 280, 816, 392, M2, face=18)
    p.rect(576, 296, 804, 360, hx("#545b63"))
    for cx, cy in ((616, 312), (708, 326), (764, 306)):
        p.rect(cx, cy, cx + 14, cy + 14, OUTL)
        p.rect(cx + 2, cy + 2, cx + 12, cy + 12, WARM)
    p.rect(648, 334, 692, 354, OUTL)
    p.rect(650, 336, 690, 352, SCR)
    p.rect(654, 340, 672, 344, SCR_HI)
    for sx in (600, 744):
        p.box(sx, 404, sx + 40, 436, M1, face=10)
    # wall storage (top of Hauptraum)
    for i, x in enumerate(range(404, 700, 74)):
        p.box(x, 40, x + 66, 116, M2 if i % 2 else M1, face=22, shadow=False)
        p.rect(x + 8, 52, x + 58, 56, M3)
        p.rect(x + 28, 98, x + 38, 106, HAZ_Y if i == 1 else SCR_HI if i == 3 else M4)
    # wall screen: sector map
    p.rect(724, 40, 900, 116, OUTL)
    p.rect(730, 46, 894, 108, M1)
    p.rect(734, 50, 890, 104, SCR)
    for (dx, dy) in ((20, 20), (54, 36), (90, 16), (120, 40), (140, 24)):
        p.rect(734 + dx, 50 + dy, 734 + dx + 6, 50 + dy + 6, SCR_HI)
    p.line([(757, 73), (791, 89), (827, 69), (857, 93)], hx("#3f8f88"))
    # med bay (bottom right of Hauptraum)
    p.box(816, 470, 976, 556, M1, face=14)
    p.rect(826, 478, 966, 540, WHITE)
    p.rect(826, 478, 862, 540, hx("#b7bfc0"))
    p.rect(826, 532, 966, 540, hx("#7b8386"))
    p.box(892, 548, 964, 600, M2, face=12)
    p.rect(900, 556, 956, 584, SCR)
    p.line([(902, 572), (916, 572), (922, 562), (930, 582), (936, 572), (954, 572)], hx("#7fd08a"))
    # airlock (bottom hull, Hauptraum)
    p.rect(548, 566, 700, 622, OUTL)
    p.rect(552, 570, 696, 618, M1)
    for i in range(0, 144, 16):
        p.rect(552 + i, 570, 552 + i + 8, 578, HAZ_Y)
    p.box(572, 584, 676, 616, M3, face=6, shadow=False)
    p.rect(620, 586, 628, 614, OUTL)
    p.rect(586, 596, 600, 602, hx("#7fd08a"))
    # rear room: reactor core + bunks
    p.box(56, 296, 176, 440, M1, face=18)
    p.ell(76, 312, 156, 408, OUTL)
    p.ell(80, 316, 152, 404, hx("#173033"))
    p.ell(92, 330, 140, 392, hx("#2e6f6c"))
    p.ell(104, 344, 128, 378, hx("#8fe3d0"))
    for y in (308, 410):
        p.rect(62, y, 170, y + 6, M3)
    for bx, by in ((116, 452), (216, 452)):
        p.box(bx, by, bx + 92, by + 150, M1, face=12)
        p.rect(bx + 8, by + 8, bx + 84, by + 134, CLOTH)
        p.rect(bx + 14, by + 12, bx + 78, by + 36, hx("#8a9197"))
        p.rect(bx + 8, by + 84, bx + 84, by + 134, CLOTH_HI)
        p.rect(bx + 8, by + 84, bx + 84, by + 88, hx("#6a7c96"))
    # cockpit: holo nav table + rear console + panel cover
    p.box(1300, 340, 1446, 404, M2, face=16)
    p.rect(1310, 350, 1436, 380, SCR)
    for i in range(6):
        p.rect(1318 + i * 20, 360, 1330 + i * 20, 368, (SCR_HI, WARM, M4)[i % 3])
    p.ell(1212, 432, 1372, 528, (0, 0, 0, 90))
    p.ell(1206, 420, 1366, 516, OUTL)
    p.ell(1210, 424, 1362, 512, M1)
    p.ell(1224, 432, 1348, 500, hx("#183235"))
    p.ell(1264, 448, 1308, 484, hx("#3f8f88"))
    p.ell(1278, 458, 1294, 474, hx("#a8f0e0"))
    p.box(1060, 556, 1196, 626, M2, face=16)
    p.rect(1070, 566, 1186, 594, SCR)
    p.line([(1076, 586), (1100, 574), (1130, 582), (1170, 570)], SCR_HI)
    props = p.up()
    img.alpha_composite(props)
    out = np.asarray(img).copy()

    # --- hull rim (sampled profile from a clean stretch, 24 px)
    prof = np.asarray(src)[30:56, 880, :].copy()
    prof[:4] = (24, 26, 30, 255)
    d = erode_dist(hull, 26)
    for k in range(1, 25):
        sel = hull & (d == k)
        out[sel] = prof[min(k - 1, len(prof) - 1)]
    out[~hull] = 0
    Image.fromarray(out).save(os.path.join(OUT, "ship_interior_intact.png"))
    return out


def gen_shell():
    """Clean exterior shell (wings, nozzles) from the wreck roof: vines/rust → hull grey."""
    r = np.asarray(Image.open(os.path.join(ROOT, "art", "ship_roof.png")).convert("RGBA")).astype(np.int32)
    rgb = r[:, :, :3]
    green = (rgb[:, :, 1] > rgb[:, :, 0] + 6) & (rgb[:, :, 1] >= rgb[:, :, 2])
    rust = (rgb[:, :, 0] > rgb[:, :, 2] + 18)
    bad = (green | rust) & (r[:, :, 3] > 0)
    lum = rgb.mean(axis=2)
    grey = np.stack([lum * 0.95, lum * 1.0, lum * 1.05], -1)
    # fill bad pixels from a blurred clean hull
    clean = np.where(bad[:, :, None], 0, rgb).astype(np.uint8)
    blur = np.asarray(Image.fromarray(clean).filter(ImageFilter.BoxBlur(3))).astype(np.int32)
    cnt = np.asarray(Image.fromarray((~bad * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(3))).astype(np.float32) / 255
    fill = blur / np.maximum(cnt[:, :, None], 0.05)
    out = r.copy()
    out[:, :, :3] = np.where(bad[:, :, None], fill, grey * 0.35 + rgb * 0.65)
    out = np.clip(out, 0, 255).astype(np.uint8)
    Image.fromarray(out).save(os.path.join(OUT, "ship_shell.png"))


def gen_stars(size=512, seed=11):
    """Tileable starfield with a faint, muted nebula."""
    rng = np.random.default_rng(seed)
    base = np.zeros((size, size, 3), np.float32)
    base[:] = (6, 7, 12)
    # nebula: sum of wrapped low-frequency sines (tileable)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size * 2 * np.pi
    n = np.zeros((size, size), np.float32)
    for _ in range(7):
        fx, fy = rng.integers(1, 4, 2)
        ph = rng.uniform(0, 2 * np.pi)
        n += np.sin(fx * xx + fy * yy + ph) * rng.uniform(0.4, 1.0)
    n2 = np.zeros_like(n)
    for _ in range(5):
        fx, fy = rng.integers(1, 5, 2)
        n2 += np.sin(fx * xx - fy * yy + rng.uniform(0, 6.3))
    n = np.clip((n - 1.2) / 3.0, 0, 1) ** 1.6
    n2 = np.clip((n2 - 0.8) / 3.0, 0, 1) ** 1.8
    base += n[:, :, None] * np.array([38, 22, 46]) + n2[:, :, None] * np.array([10, 30, 34])
    # 4x4 ordered dither into a few bands → pixel look
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16 - 0.5
    bt = np.tile(bayer, (size // 4, size // 4))[:, :, None]
    base = np.floor(base / 6 + bt) * 6
    img = np.clip(base, 0, 255).astype(np.uint8)
    # stars
    for _ in range(900):
        x, y = rng.integers(0, size, 2)
        b = rng.uniform(0.25, 1.0) ** 2
        c = np.array(rng.choice([(200, 205, 220), (220, 210, 180), (170, 190, 230)])) * (0.3 + 0.7 * b)
        img[y, x] = np.clip(c, 0, 255)
        if b > 0.75:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                img[(y + dy) % size, (x + dx) % size] = np.clip(c * 0.45, 0, 255)
    Image.fromarray(img).save(os.path.join(OUT, "stars.png"))
    # far layer: sparse dim stars, transparent
    far = np.zeros((size, size, 4), np.uint8)
    for _ in range(260):
        x, y = rng.integers(0, size, 2)
        far[y, x] = (150, 160, 190, int(rng.uniform(80, 200)))
    Image.fromarray(far).save(os.path.join(OUT, "stars_far.png"))


def gen_planet(r=150, seed=5):
    """Jungle planet, muted (day palette), lit from the upper left, dithered terminator."""
    rng = np.random.default_rng(seed)
    S = r * 2 + 8
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) - S / 2
    d = np.sqrt(xx ** 2 + yy ** 2) / r
    inside = d <= 1.0
    z = np.sqrt(np.clip(1 - d ** 2, 0, 1))
    nx, ny = xx / r, yy / r
    L = np.array([-0.6, -0.5, 0.62])
    L /= np.linalg.norm(L)
    lit = np.clip(nx * L[0] + ny * L[1] + z * L[2], 0, 1)
    # continents: wrapped noise on sphere coords
    lon = np.arctan2(nx, z) * 2.2
    lat = ny * 3.0
    n = np.zeros_like(lon)
    for _ in range(9):
        f = rng.uniform(1, 4)
        n += np.sin(f * lon + rng.uniform(0, 6)) * np.cos(f * 0.8 * lat + rng.uniform(0, 6)) / f
    land = n > 0.05
    col = np.zeros((S, S, 3), np.float32)
    col[:] = (34, 58, 64)                                   # sea
    col[land] = (52, 74, 44)                                # jungle
    col[land & (n > 0.45)] = (72, 84, 52)
    clouds = np.zeros_like(n)
    for _ in range(8):
        f = rng.uniform(3, 9)
        clouds += np.sin(f * lon + rng.uniform(0, 6)) * np.sin(f * 1.3 * lat + rng.uniform(0, 6)) / f ** 0.7
    col[clouds > 0.55] = (112, 120, 114)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16
    bt = np.tile(bayer, (S // 4 + 1, S // 4 + 1))[:S, :S]
    shade = np.floor(lit * 5 + bt) / 5
    shade = 0.08 + 0.92 * shade
    col *= shade[:, :, None]
    # atmosphere rim
    rim = inside & (d > 0.94)
    col[rim] = col[rim] * 0.5 + np.array([70, 110, 110]) * lit[rim, None] * 0.8
    out = np.zeros((S, S, 4), np.uint8)
    out[:, :, :3] = np.clip(col, 0, 255)
    out[:, :, 3] = inside * 255
    Image.fromarray(out).save(os.path.join(OUT, "planet_jungle.png"))


def gen_plume():
    """Engine plume (additive): soft teal-white cone, 64x24, pointing left."""
    W, H = 64, 24
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    t = 1 - xx / W                                         # 1 at nozzle (right side)
    t = t[:, ::-1]
    width = 3 + 8 * (1 - t)
    core = np.exp(-((yy - H / 2) ** 2) / (2 * (width * 0.5) ** 2)) * t ** 1.4
    out = np.zeros((H, W, 4), np.float32)
    out[:, :, 0] = 120 + 135 * core
    out[:, :, 1] = 200 + 55 * core
    out[:, :, 2] = 230
    out[:, :, 3] = np.clip(core * 255, 0, 255)
    Image.fromarray(out.astype(np.uint8)).save(os.path.join(OUT, "plume.png"))




# ------------------------------------------------------------------ Khar (enemy race, preview)
KH_D = ["#140c0a", "#22140f", "#331d14", "#4a2a1a", "#623a22", "#7c4e2e", "#97653d"]
KH_GLOW = "#e0463a"


def gen_khar_ship(seed=9):
    """Khar raider, top-down, nose pointing left (towards the Lumen). 300x170 px (1 px = 1 world px)."""
    W, H = 300, 170
    rng = random.Random(seed)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    cy = H / 2
    u = xx / W
    m = Image.new("L", (W, H), 0)
    md = ImageDraw.Draw(m)
    # core hull: long arrowhead
    md.polygon([(30, cy), (90, cy - 30), (230, cy - 26), (285, cy - 14), (285, cy + 14), (230, cy + 26), (90, cy + 30)], fill=255)
    for sgn in (-1, 1):
        # forward claws (curve towards the nose)
        md.polygon([(110, cy + sgn * 24), (70, cy + sgn * 52), (20, cy + sgn * 60), (4, cy + sgn * 50),
                    (40, cy + sgn * 46), (80, cy + sgn * 34)], fill=255)
        # swept rear blades
        md.polygon([(170, cy + sgn * 24), (220, cy + sgn * 70), (262, cy + sgn * 82), (246, cy + sgn * 58),
                    (236, cy + sgn * 24)], fill=255)
        # small spikes along the claws
        for x in (40, 60):
            md.polygon([(x, cy + sgn * 48), (x + 6, cy + sgn * 64), (x + 10, cy + sgn * 46)], fill=255)
    body = np.asarray(m) > 0
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    a = np.zeros((H, W, 4), np.uint8)
    d = erode_dist(body, 12)
    lit = np.clip(1.0 - (yy - cy) / 90 - (xx - W / 2) / 600, 0, 2)
    lvl = np.clip((d / 12) * 3 + lit * 1.6, 0, len(KH_D) - 1)
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32) / 16
    bt = np.tile(bayer, (H // 4 + 1, W // 4 + 1))[:H, :W]
    idx = np.clip(np.floor(lvl + bt - 0.5), 0, len(KH_D) - 1).astype(int)
    pal = np.array([hx(c) for c in KH_D], np.uint8)
    a[body] = pal[idx[body]]
    a[body & (d <= 1)] = hx(KH_D[0])
    # plating seams
    for x in range(100, 280, 22):
        col = body & (np.abs(xx - x) < 1) & (d > 3) & (np.abs(yy - cy) < 28)
        a[col] = hx(KH_D[1])
    # spine + glowing slits
    spine = body & (np.abs(yy - cy) < 3) & (u > 0.3) & (u < 0.9)
    a[spine] = hx(KH_D[5])
    im = Image.fromarray(a)
    dr = ImageDraw.Draw(im)
    for x in range(100, 240, 26):
        for sgn in (-1, 1):
            y = cy + sgn * 16
            dr.line([(x, y), (x + 10, y + sgn * 3)], fill=hx(KH_GLOW), width=2)
    # engines (stern)
    for y in (cy - 12, cy + 12):
        dr.ellipse([W - 24, y - 7, W - 10, y + 7], fill=hx(KH_D[0]), outline=hx(KH_D[3]))
        dr.ellipse([W - 20, y - 3, W - 14, y + 3], fill=hx("#ff7a3a"))
    # bridge eye
    dr.ellipse([70, cy - 8, 90, cy + 8], fill=hx(KH_D[0]))
    dr.ellipse([74, cy - 4, 86, cy + 4], fill=hx(KH_GLOW))
    im.save(os.path.join(OUT, "khar_ship.png"))


def gen_khar_soldier():
    """Khar boarder: tall, hunched, bronze carapace, red visor slit. 3/4 top-down, 64x80 (scaled 0.5 in game)."""
    W, H = 64, 80
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    O = hx(KH_D[0])
    d.ellipse([16, 70, 48, 78], fill=(0, 0, 0, 90))                     # shadow
    # legs (digitigrade)
    for x0, s in ((22, -1), (36, 1)):
        d.polygon([(x0, 48), (x0 + 6, 48), (x0 + 6 + s * 3, 60), (x0 + 4, 74), (x0 - 1, 74), (x0 + 1 + s * 2, 60)], fill=hx(KH_D[3]), outline=O)
    # torso
    d.polygon([(18, 24), (46, 24), (50, 36), (42, 52), (22, 52), (14, 36)], fill=hx(KH_D[4]), outline=O)
    d.polygon([(22, 28), (42, 28), (44, 36), (38, 46), (26, 46), (20, 36)], fill=hx(KH_D[5]))
    d.line([(32, 28), (32, 46)], fill=hx(KH_D[3]))
    # shoulder plates with spikes
    for cx, s in ((14, -1), (50, 1)):
        d.polygon([(cx - 8, 26), (cx + 8, 22), (cx + 10, 32), (cx - 6, 36)], fill=hx(KH_D[5]), outline=O)
        d.polygon([(cx + s * 2, 22), (cx + s * 8, 12), (cx + s * 6, 24)], fill=hx(KH_D[6]), outline=O)
    # arms + blade weapon
    d.line([(10, 34), (8, 50)], fill=hx(KH_D[3]), width=5)
    d.line([(54, 34), (56, 48)], fill=hx(KH_D[3]), width=5)
    d.polygon([(55, 46), (60, 46), (62, 66), (57, 70)], fill=hx("#5d646c"), outline=O)
    d.line([(58, 50), (60, 64)], fill=hx(KH_GLOW))
    # head: elongated helmet, visor slit
    d.polygon([(25, 8), (39, 8), (42, 18), (36, 26), (28, 26), (22, 18)], fill=hx(KH_D[4]), outline=O)
    d.polygon([(27, 4), (37, 4), (39, 9), (25, 9)], fill=hx(KH_D[5]), outline=O)
    d.line([(26, 16), (38, 16)], fill=hx(KH_GLOW), width=2)
    d.point([(27, 15), (37, 15)], fill=hx("#ffb0a0"))
    im.save(os.path.join(OUT, "khar_soldier.png"))


if __name__ == "__main__":
    gen_interior()
    gen_shell()
    gen_stars()
    gen_planet()
    gen_plume()
    gen_khar_ship()
    gen_khar_soldier()
    print("ok")
