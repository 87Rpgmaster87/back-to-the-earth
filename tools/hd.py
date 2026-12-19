"""HD pixel rendering: volumetric shading per part (instead of 1px edge light),
contact lines between parts, dithered 5-step ramps, dark outline.

HDCanvas(w, h, scale) – drawing calls take *design* coordinates and are scaled by `scale`
(so an existing 64px design can be rendered at 128px with finer shading).
"""
import numpy as np

from gen_art import hx, BAYER4

OUTLINE = (13, 11, 9, 255)


def _lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def ramp5(dark, base, light):
    d, b, l = hx(dark), hx(base), hx(light)
    deep = _lerp(d, (8, 7, 6), 0.45)
    hi = _lerp(l, (235, 230, 215), 0.18)
    return [deep, d, b, l, hi]


class HDCanvas:
    def __init__(self, w, h, scale=1.0, xmap=None):
        self.s = scale
        self.w, self.h = int(w * scale), int(h * scale)
        self.lab = np.zeros((self.h, self.w), np.int32)
        self.parts = {}
        self.forced = {}
        self.xmap = xmap or (lambda x: x)

    # ---- coordinate helpers
    def X(self, x):
        return self.xmap(x) * self.s

    def Y(self, y):
        return y * self.s

    def part(self, pid, dark, base, light):
        self.parts[pid] = ramp5(dark, base, light)

    def rect(self, pid, x0, y0, x1, y1):
        X0, X1 = int(round(self.X(x0))), int(round(self.X(x1 + 1))) - 1
        Y0, Y1 = int(round(self.Y(y0))), int(round(self.Y(y1 + 1))) - 1
        X0, X1 = min(X0, X1), max(X0, X1)
        self.lab[max(0, Y0):min(self.h, Y1 + 1), max(0, X0):min(self.w, X1 + 1)] = pid

    def ellipse(self, pid, cx, cy, rx, ry):
        sx = self.s * abs(self.X(cx + 1) - self.X(cx)) / self.s
        CX, CY = self.X(cx + 0.5) - 0.5, self.Y(cy + 0.5) - 0.5
        RX, RY = rx * sx + 0.3, ry * self.s + 0.3
        y0, y1 = int(CY - RY - 1), int(CY + RY + 2)
        x0, x1 = int(CX - RX - 1), int(CX + RX + 2)
        yy, xx = np.mgrid[max(0, y0):min(self.h, y1), max(0, x0):min(self.w, x1)]
        m = ((xx - CX) / RX) ** 2 + ((yy - CY) / RY) ** 2 <= 1.0
        self.lab[yy[m], xx[m]] = pid

    def disc(self, pid, cx, cy, rx, ry=None):
        self.ellipse(pid, cx - 0.5, cy - 0.5, rx, rx if ry is None else ry)

    def seg(self, pid, x0, y0, x1, y1, r0, r1):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2 * self.s) + 1
        for i in range(n + 1):
            t = i / n
            r = max(r0 + (r1 - r0) * t, 0.5)
            self.disc(pid, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r)

    def px(self, x, y, color, w=1, h=1):
        X0, Y0 = int(round(self.X(x))), int(round(self.Y(y)))
        X1, Y1 = int(round(self.X(x + w))), int(round(self.Y(y + h)))
        for yy in range(Y0, max(Y1, Y0 + 1)):
            for xx in range(min(X0, X1), max(X0, X1, min(X0, X1) + 1)):
                if 0 <= xx < self.w and 0 <= yy < self.h:
                    self.forced[(xx, yy)] = hx(color)

    def hpx(self, X, Y, color):
        """raw HD pixel"""
        if 0 <= X < self.w and 0 <= Y < self.h:
            self.forced[(X, Y)] = hx(color)

    # ---- render
    def render(self, light=(-0.55, -0.8), radius=None, contact=True):
        L = self.lab
        H, W = L.shape
        R = radius or max(2.0, 3.0 * self.s)
        shade = np.zeros((H, W), np.float32)
        for pid in self.parts:
            m = L == pid
            if not m.any():
                continue
            d = np.zeros((H, W), np.float32)
            cur = m.copy()
            for _ in range(int(R) + 1):
                d += cur
                e = cur.copy()
                e[1:, :] &= cur[:-1, :]
                e[:-1, :] &= cur[1:, :]
                e[:, 1:] &= cur[:, :-1]
                e[:, :-1] &= cur[:, 1:]
                cur = e
                if not cur.any():
                    break
            hgt = np.sqrt(np.clip(d / R, 0, 1))
            gy, gx = np.gradient(hgt)
            lit = 0.55 + (-light[0] * gx - light[1] * gy) * 2.2 * R / 3 + (hgt - 0.6) * 0.35
            shade[m] = lit[m]
        th = np.tile(BAYER4, (H // 4 + 1, W // 4 + 1))[:H, :W]
        idx = np.clip((shade * 4 + (th - 0.5) * 0.55).round(), 0, 4).astype(int)
        img = np.zeros((H, W, 4), np.uint8)
        for pid, rmp in self.parts.items():
            m = L == pid
            img[m] = np.array(rmp, np.uint8)[idx[m]]
        if contact:   # thin dark line where two different parts meet (below / right side)
            dn = np.zeros_like(L)
            dn[:-1] = L[1:]
            rt = np.zeros_like(L)
            rt[:, :-1] = L[:, 1:]
            up = np.zeros_like(L)
            up[1:] = L[:-1]
            cm = (L > 0) & (((up > 0) & (up != L) & (up < L)) | ((rt > 0) & (rt != L) & (rt > L)))
            for pid, rmp in self.parts.items():
                mm = cm & (L == pid)
                img[mm] = rmp[0]
        for (x, y), col in self.forced.items():
            if L[y, x] != 0:
                img[y, x] = col
        a = img[:, :, 3] > 0
        o = np.zeros_like(a)
        o[1:, :] |= a[:-1, :]
        o[:-1, :] |= a[1:, :]
        o[:, 1:] |= a[:, :-1]
        o[:, :-1] |= a[:, 1:]
        o &= ~a
        img[o] = OUTLINE
        return img


def ground_shadow(img, cx, cy, rx, ry, alpha=90):
    H, W = img.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W]
    m = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1
    sh = np.zeros_like(img)
    sh[m] = (8, 7, 5, alpha)
    a = img[:, :, 3:4] > 0
    return np.where(a, img, sh)


def _poly_mask(w, h, pts):
    from PIL import Image, ImageDraw
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon(pts, fill=255)
    return np.asarray(im) > 0


def hd_poly(self, pid, pts):
    P = [(self.X(x), self.Y(y)) for x, y in pts]
    m = _poly_mask(self.w, self.h, P)
    self.lab[m] = pid


def hd_line(self, color, pts):
    """forced-colour polyline (design coords), 1 HD px wide"""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        n = int(max(abs(x1 - x0), abs(y1 - y0)) * self.s) + 1
        for i in range(n + 1):
            t = i / n
            self.hpx(int(round(self.X(x0 + (x1 - x0) * t))), int(round(self.Y(y0 + (y1 - y0) * t))), color)


HDCanvas.poly = hd_poly
HDCanvas.line = hd_line
