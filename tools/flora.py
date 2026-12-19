"""Subtropical / alien jungle flora – 24 species, procedural pixel art.

Each generator: fn(seed) -> RGBA uint8 array. SPECIES lists
(key, German name, fn, (w, h), base_pad, collider) – collider: None | radius | (w, h).
"""
import math
import random

import numpy as np

from gen_art import Canvas, hx, _shadow, gen_tree, gen_palm, gen_bush, gen_leafy, gen_fern


def _noise_tint(img, lab, part, col, thresh, seed):
    n = np.random.default_rng(seed).random(lab.shape)
    img[(lab == part) & (n > thresh)] = hx(col)


def _leaf(c, pid, x0, y0, ang, ln, wd, droop=0.0):
    """Draw a lance/oval leaf along angle."""
    for t in range(int(ln)):
        f = t / max(ln - 1, 1)
        w = wd * math.sin(math.pi * min(f * 1.1, 1.0)) + 0.4
        x = x0 + math.cos(ang) * t
        y = y0 + math.sin(ang) * t + droop * f * f * ln
        nx, ny = -math.sin(ang), math.cos(ang)
        for k in np.arange(-w, w + 0.01, 0.5):
            xx, yy = int(round(x + nx * k)), int(round(y + ny * k))
            if 0 <= xx < c.w and 0 <= yy < c.h:
                c.lab[yy, xx] = pid


def _line(c, pid, x0, y0, x1, y1, th=0):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        y = y0 + (y1 - y0) * i / n
        c.rect(pid, int(x) - th, int(y), int(x) + th, int(y))


# ------------------------------------------------------------------ species
def tree_fern(seed):
    rng = random.Random(seed)
    W, H = 72, 88
    c = Canvas(W, H)
    c.part(1, "#2b2219", "#3f3123", "#54432f")
    c.part(2, "#1a2e1f", "#26422c", "#36583a")
    c.part(3, "#26422c", "#36583a", "#4a7048")
    for y in range(30, H - 5):
        c.rect(1, 34, y, 38, y)
    for i in range(10):
        ang = i / 10 * math.tau + rng.uniform(-0.2, 0.2)
        ln = rng.uniform(20, 28)
        for t in range(int(ln)):
            x = 36 + math.cos(ang) * t
            y = 30 + math.sin(ang) * t * 0.55 + (t / ln) ** 2 * 8
            c.rect(2, int(x), int(y), int(x), int(y))
            if t % 2 == 0 and 2 < t < ln - 2:
                nx, ny = -math.sin(ang), math.cos(ang) * 0.55
                for s in (1, 2, 3):
                    for sgn in (-1, 1):
                        xx, yy = int(x + nx * s * sgn), int(y + ny * s * sgn + s * 0.5)
                        if 0 <= xx < W and 0 <= yy < H:
                            c.lab[yy, xx] = 3 if sgn < 0 else 2
    img = c.render()
    for y in range(32, H - 6, 3):
        img[y, 35:38] = hx("#2b2219")
    return _shadow(img, 36, H - 5, 14, 4)


def stilt_tree(seed):
    rng = random.Random(seed)
    W, H = 88, 112
    c = Canvas(W, H)
    c.part(1, "#2a231c", "#3d3328", "#544636")
    c.part(2, "#152419", "#1f3424", "#2c4831")
    c.part(3, "#1f3424", "#2c4831", "#3e6040")
    for y in range(36, 76):
        c.rect(1, 41, y, 47, y)
    for i in range(7):
        ex = 44 + (i - 3) * 9 + rng.randint(-2, 2)
        for t in range(30):
            f = t / 29
            x = 44 + (ex - 44) * f
            y = 74 + f * 30 - math.sin(f * math.pi) * 10
            c.rect(1, int(x) - 1, int(y), int(x) + 1, int(y))
    blobs = [(44 + rng.uniform(-22, 22), 26 + rng.uniform(-10, 8), rng.uniform(10, 14)) for _ in range(9)]
    for bx, by, r in blobs:
        c.ellipse(2, bx, by + 3, r, r * 0.75)
    for bx, by, r in blobs:
        c.ellipse(3, bx - 2, by - 1, r * 0.65, r * 0.45)
    img = c.render()
    _noise_tint(img, c.lab, 3, "#264030", 0.8, seed)
    return _shadow(img, 44, H - 6, 30, 5)


def bamboo(seed):
    rng = random.Random(seed)
    W, H = 56, 104
    c = Canvas(W, H)
    c.part(1, "#3a4428", "#52603a", "#6a7a4a")
    c.part(2, "#1f3322", "#2d4a30", "#3e6240")
    stalks = []
    for i in range(7):
        x = 10 + i * 6 + rng.randint(-2, 2)
        top = rng.randint(6, 30)
        stalks.append((x, top))
        c.rect(1, x, top, x + 1, H - 6)
    for x, top in stalks:
        for k in range(7):
            side = 1 if rng.random() < 0.5 else -1
            ang = math.pi / 2 - side * rng.uniform(0.9, 1.4)
            _leaf(c, 2, x, top + rng.randint(0, 34), ang, rng.uniform(7, 11), 1.2, 0.0)
    img = c.render()
    for x, top in stalks:
        for y in range(top + 6, H - 6, 9):
            img[y, x:x + 2] = hx("#2c3420")
    return _shadow(img, 28, H - 5, 22, 4)


def strangler_fig(seed):
    rng = random.Random(seed)
    W, H = 96, 112
    c = Canvas(W, H)
    c.part(1, "#3a3830", "#57544a", "#706c5f")   # pale grey root strands
    c.part(2, "#2a2119", "#3b2f23", "#4f3f2e")
    c.part(3, "#172719", "#223a25", "#30502f")
    c.part(4, "#223a25", "#30502f", "#42683f")
    for y in range(38, H - 6):
        c.rect(2, 42, y, 53, y)
    for s in range(6):
        ph = rng.uniform(0, math.tau)
        for y in range(38, H - 4):
            x = 47 + math.sin(y / 6.0 + ph) * 6 + (y - 90) * 0.4 * (s % 2 * 2 - 1) * (y > 90)
            c.rect(1, int(x), y, int(x) + 1, y)
    blobs = [(48 + rng.uniform(-24, 24), 28 + rng.uniform(-12, 8), rng.uniform(11, 16)) for _ in range(10)]
    for bx, by, r in blobs:
        c.ellipse(3, bx, by + 3, r, r * 0.75)
    for bx, by, r in blobs:
        c.ellipse(4, bx - 2, by - 1, r * 0.6, r * 0.42)
    img = c.render()
    _noise_tint(img, c.lab, 4, "#2a4630", 0.78, seed)
    return _shadow(img, 48, H - 5, 26, 5)


def elephant_ear(seed):
    rng = random.Random(seed)
    W, H = 64, 56
    c = Canvas(W, H)
    c.part(1, "#14261a", "#1f3a26", "#2e5236")
    c.part(2, "#2a3a22", "#3c5030", "#526a40")   # stems
    leaves = []
    for i in range(5):
        ang = -math.pi / 2 + (i - 2) * 0.55 + rng.uniform(-0.15, 0.15)
        ln = rng.uniform(16, 22)
        ex, ey = 32 + math.cos(ang) * ln, 50 + math.sin(ang) * ln * 0.8
        _line(c, 2, 32, 50, ex, ey)
        leaves.append((ex, ey, ang))
    for ex, ey, ang in leaves:
        # heart: two lobes + tip
        c.ellipse(1, ex - 4, ey - 2, 7, 6)
        c.ellipse(1, ex + 4, ey - 2, 7, 6)
        c.ellipse(1, ex, ey - 7, 4, 5)
    img = c.render()
    for ex, ey, ang in leaves:  # light veins
        for t in range(9):
            y = int(ey - t)
            if 0 <= y < H:
                img[y, int(ex)] = hx("#4f7048")
        for k in range(1, 6):
            for sgn in (-1, 1):
                x, y = int(ex + sgn * k), int(ey - 2 - k // 2)
                if 0 <= x < W and 0 <= y < H and c.lab[y, x] == 1:
                    img[y, x] = hx("#3d5c3c")
    return _shadow(img, 32, H - 4, 20, 4)


def heliconia(seed):
    rng = random.Random(seed)
    W, H = 48, 64
    c = Canvas(W, H)
    c.part(1, "#1c3020", "#2a4630", "#3b5f40")
    c.part(2, "#4e2c22", "#6a3a2a", "#80503a")   # muted rust bracts
    c.part(3, "#6a5a2e", "#86733c", "#9c884c")   # ochre tips
    for i in range(5):
        ang = -math.pi / 2 + (i - 2) * 0.35 + rng.uniform(-0.1, 0.1)
        _leaf(c, 1, 24, 60, ang, rng.uniform(30, 44), 3.2)
    for b in range(2):
        x0 = 18 + b * 12
        for k in range(6):
            y = 14 + k * 4
            sgn = 1 if k % 2 else -1
            _leaf(c, 2, x0, y, math.pi / 2 - sgn * 1.1, 6, 1.3)
            c.px(x0 + sgn * 5, y + 3, "#86733c")
        c.rect(2, x0, 12, x0, 38)
    img = c.render()
    return _shadow(img, 24, H - 4, 14, 3)


def bromeliad(seed):
    rng = random.Random(seed)
    W, H = 40, 32
    c = Canvas(W, H)
    c.part(1, "#2a3a24", "#3e5234", "#566e44")
    c.part(2, "#4a2a28", "#663a34", "#7e4c42")
    for i in range(12):
        ang = i / 12 * math.tau
        _leaf(c, 1, 20, 18, ang, rng.uniform(10, 15), 1.6)
    c.ellipse(2, 20, 17, 3, 2.5)
    img = c.render()
    return _shadow(img, 20, H - 5, 14, 3)


def pitcher(seed):
    rng = random.Random(seed)
    W, H = 44, 40
    c = Canvas(W, H)
    c.part(1, "#1f3022", "#2e4630", "#405e40")
    c.part(2, "#3a2a30", "#523a42", "#6a4e56")    # muted mauve pitchers
    c.part(3, "#14100e", "#1c1614", "#241c18")    # pitcher mouth
    for i in range(4):
        _leaf(c, 1, 22, 34, -math.pi / 2 + (i - 1.5) * 0.9, 14, 2.2, 0.2)
    for i in range(4):
        px = 8 + i * 9 + rng.randint(-1, 1)
        py = 22 + rng.randint(-4, 4)
        c.ellipse(2, px, py, 3.5, 6)
        c.ellipse(3, px, py - 4, 2, 1.2)
    img = c.render()
    return _shadow(img, 22, H - 4, 16, 3)


def giant_fungus(seed):
    rng = random.Random(seed)
    W, H = 48, 48
    c = Canvas(W, H)
    c.part(1, "#5e584a", "#7a7362", "#948c78")    # stems
    c.part(2, "#5a4e3e", "#786852", "#928168")    # caps
    c.part(3, "#3a3228", "#4a4034", "#5a4e40")    # underside
    for i in range(4):
        x = 12 + i * 8 + rng.randint(-2, 2)
        top = rng.randint(10, 26)
        c.rect(1, x - 1, top, x + 1, H - 6)
        r = rng.uniform(5, 9)
        c.ellipse(3, x, top + 1, r, 2.2)
        c.ellipse(2, x, top - 1, r, 3.2)
    img = c.render()
    n = np.random.default_rng(seed).random((H, W))
    img[(c.lab == 2) & (n > 0.85)] = hx("#a09478")
    return _shadow(img, 24, H - 5, 16, 3)


def horsetail(seed):
    rng = random.Random(seed)
    W, H = 36, 60
    c = Canvas(W, H)
    c.part(1, "#2a3e24", "#3c5632", "#527044")
    for i in range(6):
        x = 6 + i * 5 + rng.randint(-1, 1)
        top = rng.randint(4, 20)
        c.rect(1, x, top, x, H - 5)
        for y in range(top + 4, H - 8, 6):
            c.rect(1, x - 2, y, x + 2, y)
            c.px(x - 3, y + 1, "#2a3e24")
            c.px(x + 3, y + 1, "#2a3e24")
    img = c.render(outline=True)
    return _shadow(img, 18, H - 4, 14, 3)


def orchid_bush(seed):
    rng = random.Random(seed)
    W, H = 52, 40
    c = Canvas(W, H)
    c.part(1, "#16251a", "#213626", "#2e4a33")
    c.part(2, "#5c4a56", "#76606e", "#8e7886")    # muted mauve petals
    c.part(3, "#6e6448", "#8a7e58", "#a09468")
    blobs = [(26 + rng.uniform(-15, 15), 26 + rng.uniform(-6, 5), rng.uniform(6, 9)) for _ in range(7)]
    for bx, by, r in blobs:
        c.ellipse(1, bx, by, r, r * 0.8)
    for _ in range(9):
        bx, by, r = rng.choice(blobs)
        fx, fy = bx + rng.uniform(-r, r) * 0.7, by - r * 0.5 + rng.uniform(-2, 2)
        c.ellipse(2, fx, fy, 1.8, 1.4)
        c.px(int(fx), int(fy), "#8a7e58")
    img = c.render()
    return _shadow(img, 26, H - 4, 22, 4)


def moss_boulder(seed):
    rng = random.Random(seed)
    W, H = 48, 36
    c = Canvas(W, H)
    c.part(1, "#2a2824", "#403c35", "#57524a")
    c.part(2, "#1c3020", "#2a4630", "#3b5f40")
    c.ellipse(1, 24, 22, 18 + rng.uniform(-2, 2), 11)
    c.ellipse(1, 18, 18, 10, 8)
    c.ellipse(2, 22, 15, 14, 6)
    img = c.render()
    n = np.random.default_rng(seed).random((H, W))
    img[(c.lab == 2) & (n > 0.75)] = hx("#4a6e48")
    img[(c.lab == 1) & (n > 0.9)] = hx("#2a4630")
    return _shadow(img, 24, H - 4, 20, 3)


def fallen_log(seed):
    rng = random.Random(seed)
    W, H = 88, 36
    c = Canvas(W, H)
    c.part(1, "#2a2119", "#3b2f23", "#4f3f2e")
    c.part(2, "#4a3a28", "#5e4a34", "#725a40")   # cut face
    c.part(3, "#1c3020", "#2a4630", "#3b5f40")
    c.part(4, "#6a6250", "#857c66", "#9c927a")   # shelf fungus
    c.rect(1, 8, 14, 78, 26)
    c.ellipse(2, 80, 20, 5, 7)
    c.ellipse(3, 30, 14, 14, 3)
    c.ellipse(3, 58, 15, 10, 2.5)
    c.ellipse(4, 46, 26, 3, 1.5)
    c.ellipse(4, 52, 27, 2.5, 1.2)
    img = c.render()
    for x in range(12, 76, 7):
        img[18 + (x % 3), x:x + 4] = hx("#2a2119")
    return _shadow(img, 44, H - 6, 40, 4)


def tall_grass(seed):
    rng = random.Random(seed)
    W, H = 44, 40
    c = Canvas(W, H)
    c.part(1, "#2a3a22", "#3e5432", "#566e44")
    c.part(2, "#3a4428", "#525e38", "#6a7848")
    for i in range(22):
        x0 = 22 + rng.uniform(-12, 12)
        ang = -math.pi / 2 + rng.uniform(-0.6, 0.6)
        ln = rng.uniform(14, 30)
        pid = 1 if rng.random() < 0.7 else 2
        for t in range(int(ln)):
            x = x0 + math.cos(ang) * t + (t / ln) ** 2 * 6 * (1 if ang > -math.pi / 2 else -1)
            y = 36 + math.sin(ang) * t
            if 0 <= int(y) < H and 0 <= int(x) < W:
                c.lab[int(y), int(x)] = pid
    return _shadow(c.render(), 22, H - 4, 16, 3, 70)


def pod_shrub(seed):
    rng = random.Random(seed)
    W, H = 48, 48
    c = Canvas(W, H)
    c.part(1, "#2a3424", "#3c4a32", "#4e6040")
    c.part(2, "#5a5038", "#766a4a", "#8e805a")    # bulbous pods
    for i in range(7):
        ex = 24 + rng.uniform(-18, 18)
        ey = rng.uniform(8, 26)
        _line(c, 1, 24, 43, ex, ey)
        c.ellipse(2, ex, ey, rng.uniform(2.5, 4.5), rng.uniform(3, 5))
    img = c.render()
    return _shadow(img, 24, H - 4, 14, 3)


def spore_stalks(seed):
    rng = random.Random(seed)
    W, H = 36, 64
    c = Canvas(W, H)
    c.part(1, "#3a3a30", "#525246", "#6a6a5a")
    c.part(2, "#4a4048", "#62565e", "#7a6e76")
    for i in range(5):
        x0 = 18 + rng.uniform(-8, 8)
        ln = rng.uniform(28, 52)
        bend = rng.uniform(-8, 8)
        for t in range(int(ln)):
            f = t / ln
            x = x0 + bend * f * f
            y = 60 - t
            c.lab[int(y), int(x)] = 1
        c.ellipse(2, x0 + bend, 60 - ln, 3, 3)
    img = c.render()
    return _shadow(img, 18, H - 4, 10, 2)


def split_leaf(seed):
    rng = random.Random(seed)
    W, H = 60, 52
    c = Canvas(W, H)
    c.part(1, "#16291b", "#223f28", "#315838")
    c.part(2, "#2a3a22", "#3c5030", "#526a40")
    holes = []
    for i in range(5):
        ang = -math.pi / 2 + (i - 2) * 0.6 + rng.uniform(-0.1, 0.1)
        ln = rng.uniform(14, 20)
        ex, ey = 30 + math.cos(ang) * ln, 48 + math.sin(ang) * ln * 0.8
        _line(c, 2, 30, 48, ex, ey)
        c.ellipse(1, ex, ey - 4, 9, 7)
        for k in range(3):
            holes.append((ex - 6 + k * 5, ey - 4 + (k % 2) * 2))
    for hxp, hyp in holes:
        for dy in range(-2, 3):
            x, y = int(hxp), int(hyp + dy)
            if 0 <= x < W and 0 <= y < H and c.lab[y, x] == 1:
                c.lab[y, x] = 0
    img = c.render()
    return _shadow(img, 30, H - 4, 20, 4)


def tree_stump(seed):
    rng = random.Random(seed)
    W, H = 44, 40
    c = Canvas(W, H)
    c.part(1, "#2a2119", "#3b2f23", "#4f3f2e")
    c.part(2, "#5a4630", "#705a3e", "#86704e")
    c.part(3, "#1c3020", "#2a4630", "#3b5f40")
    c.rect(1, 14, 14, 30, 32)
    for i in range(4):
        ex = 22 + (i - 1.5) * 12
        _line(c, 1, 22, 28, ex, 35, 1)
    c.ellipse(2, 22, 14, 8, 3.5)
    c.ellipse(3, 16, 24, 3, 3)
    img = c.render()
    img[14, 18:27] = hx("#5a4630")
    return _shadow(img, 22, H - 4, 18, 3)


def creeper_mat(seed):
    rng = random.Random(seed)
    W, H = 64, 32
    c = Canvas(W, H)
    c.part(1, "#1a2c1e", "#264028", "#365836")
    c.part(2, "#2a3a22", "#3c5030", "#526a40")
    for v in range(4):
        x, y = rng.uniform(6, 20), rng.uniform(8, 24)
        for step in range(40):
            x += rng.uniform(0.6, 1.4)
            y += rng.uniform(-0.8, 0.8)
            if 0 <= int(y) < H and 0 <= int(x) < W:
                c.lab[int(y), int(x)] = 2
                if step % 4 == 0:
                    c.ellipse(1, x, y - 1.5, 2.5, 1.6)
    return c.render(outline=False)


def liana_curtain(seed):
    """Hanging vines from an unseen canopy above – frames the screen."""
    rng = random.Random(seed)
    W, H = 56, 72
    c = Canvas(W, H)
    c.part(1, "#1a2a1d", "#24392a", "#304a34")
    c.part(2, "#1f3424", "#2d4a33", "#416445")
    for i in range(9):
        x = 4 + i * 6 + rng.randint(-2, 2)
        ln = rng.randint(30, 66)
        for y in range(0, ln):
            xx = x + int(math.sin(y / 5.0 + i) * 1.2)
            c.lab[y, xx] = 1
            if y % 7 == 0:
                c.ellipse(2, xx + (1 if i % 2 else -1) * 2, y, 2, 1.2)
    return c.render()


def banana(seed):
    rng = random.Random(seed)
    W, H = 64, 72
    c = Canvas(W, H)
    c.part(1, "#1c3020", "#2a4630", "#3b5f40")
    c.part(2, "#2a4630", "#3b5f40", "#4f7650")
    c.part(3, "#3a3a26", "#504e32", "#66643f")   # pseudo-stem
    c.rect(3, 29, 40, 34, H - 6)
    for i in range(7):
        ang = -math.pi / 2 + (i - 3) * 0.38 + rng.uniform(-0.1, 0.1)
        ln = rng.uniform(26, 36)
        _leaf(c, 1, 31.5, 42, ang, ln, 4.5, 0.55)
    for i in range(3):
        ang = -math.pi / 2 + (i - 1) * 0.5
        _leaf(c, 2, 31.5, 34, ang, 16, 2.2, 0.2)
    img = c.render()
    n = np.random.default_rng(seed).random((H, W))
    img[(c.lab == 1) & (n > 0.86)] = hx("#46302a")   # torn brown edges
    return _shadow(img, 32, H - 5, 14, 3)


def big_fern(seed):
    rng = random.Random(seed)
    W, H = 56, 44
    c = Canvas(W, H)
    c.part(1, "#1f3424", "#2d4a33", "#416445")
    c.part(2, "#2d4a33", "#416445", "#557a52")
    for i in range(11):
        ang = -math.pi / 2 + rng.uniform(-1.5, 1.5)
        ln = rng.uniform(14, 22)
        pid = 2 if i % 3 == 0 else 1
        for t in range(int(ln)):
            sx = 1 if math.cos(ang) > 0 else -1
            x = 28 + math.cos(ang) * t + (t * t * 0.03) * sx
            y = 38 + math.sin(ang) * t * 0.9 + t * t * 0.025
            if 0 <= int(y) < H - 1 and 1 <= int(x) < W - 1:
                c.lab[int(y), int(x)] = pid
                if t % 2 == 1 and t > 2:
                    c.lab[int(y) + 1, int(x) + sx] = pid
                    c.lab[int(y) - 1, int(x) - sx] = pid
    return _shadow(c.render(), 28, H - 4, 18, 3, 80)


# key, name, fn, size, base_pad, collider
SPECIES = [
    ("tree", "Urwaldriese", gen_tree, (96, 112), 6, 9.0),
    ("palm", "Fächerpalme", gen_palm, (96, 112), 6, 5.0),
    ("treefern", "Baumfarn", tree_fern, (72, 88), 5, 4.0),
    ("stilt", "Stelzwurzelbaum", stilt_tree, (88, 112), 6, 10.0),
    ("bamboo", "Bambushain", bamboo, (56, 104), 5, (40.0, 10.0)),
    ("fig", "Würgefeige", strangler_fig, (96, 112), 5, 10.0),
    ("bush", "Dickicht", gen_bush, (56, 40), 4, None),
    ("leafy", "Bananenstaude", banana, (64, 72), 4, None),
    ("fern", "Farn", big_fern, (56, 44), 4, None),
    ("elephant", "Elefantenohr", elephant_ear, (64, 56), 4, None),
    ("heliconia", "Helikonie", heliconia, (48, 64), 4, None),
    ("bromeliad", "Bromelie", bromeliad, (40, 32), 5, None),
    ("pitcher", "Kannenpflanze", pitcher, (44, 40), 4, None),
    ("fungus", "Riesenpilze", giant_fungus, (48, 48), 5, None),
    ("horsetail", "Schachtelhalm", horsetail, (36, 60), 4, None),
    ("orchid", "Orchideenbusch", orchid_bush, (52, 40), 4, None),
    ("boulder", "Moosfels", moss_boulder, (48, 36), 4, (34.0, 12.0)),
    ("log", "Totholz", fallen_log, (88, 36), 6, (70.0, 12.0)),
    ("grass", "Riesengras", tall_grass, (44, 40), 4, None),
    ("pods", "Kapselstrauch", pod_shrub, (48, 48), 4, None),
    ("spores", "Sporenstängel", spore_stalks, (36, 64), 4, None),
    ("splitleaf", "Fensterblatt", split_leaf, (60, 52), 4, None),
    ("stump", "Baumstumpf", tree_stump, (44, 40), 4, (24.0, 10.0)),
    ("creeper", "Kriechranke", creeper_mat, (64, 32), 0, None),
    ("liana", "Lianenvorhang", liana_curtain, (56, 72), 0, None),
]


## Extra alien species from M87's "Xeno" sheet (picked to fit the palette).
## (key, name, sheet index, frame size, base pad, collider)
XENO = [
    ("x_titan", "Titanen-Urbaum", 0, (104, 120), 6, 10.0),
    ("x_heliconia", "Xeno-Helikonie", 9, (48, 64), 4, None),
    ("x_bromelie", "Alien-Bromelie", 10, (44, 36), 4, None),
    ("x_busch", "Xenobusch", 14, (56, 44), 4, None),
    ("x_kapsel", "Kapsel-Dornenstrauch", 18, (52, 48), 4, None),
    ("x_schlund", "Schlund-Raubpflanze", 24, (48, 40), 4, None),
    ("x_nebel", "Sporen-Nebelstrauch", 26, (56, 40), 4, None),
    ("x_knolle", "Bio-Knollenpflanze", 27, (44, 40), 4, None),
    ("x_tentakel", "Tentakel-Rankenbusch", 28, (56, 44), 4, None),
    ("x_koralle", "Xeno-Korallenflora", 29, (48, 48), 4, None),
]
