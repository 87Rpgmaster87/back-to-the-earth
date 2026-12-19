"""Robot companion: flying, metal-scaled sphere (~handball size). HD sprite, 4x world res.
Frames: 4 (idle hover: eye scan left->right, scales ripple)."""
import math
import numpy as np

from gen_art import hx

R = 20            # sphere radius in HD px (= 10 world px diameter at 0.25 scale)
W, H = 48, 48
OUT = (13, 11, 9)

STEEL = [hx(c)[:3] for c in ("#1c1e1d", "#2f3331", "#4a4f4b", "#6b706a", "#8f948b", "#b4b6a8")]
BRONZE = [hx(c)[:3] for c in ("#2a2018", "#4a3826", "#6e5637", "#8f7249", "#b09464", "#cdb588")]
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def frame(eye_yaw=0.35, ripple=0.0):
    img = np.zeros((H, W, 4), np.uint8)
    cx, cy = W / 2 - 0.5, H / 2 - 0.5
    L = np.array([-0.5, -0.65, 0.58]); L /= np.linalg.norm(L)
    eye_dir = np.array([math.sin(eye_yaw), 0.18, math.cos(eye_yaw)]); eye_dir /= np.linalg.norm(eye_dir)
    for y in range(H):
        for x in range(W):
            dx, dy = (x - cx) / R, (y - cy) / R
            r2 = dx * dx + dy * dy
            if r2 > 1.0:
                continue
            nz = math.sqrt(1 - r2)
            n = np.array([dx, dy, nz])
            lat = math.asin(max(-1, min(1, dy)))            # -pi/2 top .. +pi/2 bottom
            lon = math.atan2(dx, nz)
            # --- eye lens
            e = float(np.dot(n, eye_dir))
            if e > 0.93:
                if e > 0.985:
                    col = np.array(hx("#e0b060")[:3]) if e > 0.995 else np.array(hx("#9a6a2a")[:3])
                else:
                    col = np.array(hx("#0f1112")[:3]) if e < 0.955 else np.array(hx("#24282a")[:3])
                spec = max(0, np.dot(n, L)) ** 18
                col = np.minimum(col + spec * 120, 255)
                img[y, x] = (*col.astype(int), 255)
                continue
            # --- overlapping fish scales: U-shaped lips, rows by latitude, staggered
            rows = 5
            v = (lat / math.pi + 0.5) * rows + ripple * 0.06
            row = int(math.floor(v)); fv = v - row
            cells = max(5, int(round(16 * math.cos(lat))))
            u = (lon / (2 * math.pi) + 0.5) * cells + (0.5 if row % 2 else 0.0)
            fu = u - math.floor(u)
            lipy = 0.25 + 0.6 * math.sqrt(max(0.0, 1 - (2 * fu - 1) ** 2))
            base = 0.34 + 0.66 * max(0.0, float(np.dot(n, L)))
            gap = 0.16 * rows / (R * math.pi / 8)               # ~1.3px dark seam
            if fv < lipy - gap:
                k = fv / lipy                                    # 0 top of scale .. 1 at lip
                lum = base * (0.70 + 0.45 * k)
                if k > 0.72:
                    lum = base * 1.3 + 0.1                       # bright rolled lip
                side = (fu - 0.5) * 2
                lum *= 1.0 - 0.25 * abs(side) ** 2               # curved scale sides
            elif fv < lipy + gap * 0.6:
                lum = 0.0                                        # seam
            else:
                lum = base * 0.42                                # shadow under the lip
            lum *= (1 - 0.2 * (1 - nz))
            bronze = (row == 2 and (int(math.floor(u)) % 4 == 0))
            pal = BRONZE if bronze else STEEL
            t = min(0.999, max(0.0, lum + (BAYER[y % 4, x % 4] - 0.5) * 0.08))
            col = np.array(pal[int(t * len(pal))])
            spec = max(0, float(np.dot(n, L))) ** 30
            col = np.minimum(col + spec * 70, 255)
            img[y, x] = (*col.astype(int), 255)
    # outline
    a = img[:, :, 3] > 0
    edge = np.zeros_like(a)
    edge[1:, :] |= a[:-1, :] & ~a[1:, :]
    edge[:-1, :] |= a[1:, :] & ~a[:-1, :]
    edge[:, 1:] |= a[:, :-1] & ~a[:, 1:]
    edge[:, :-1] |= a[:, 1:] & ~a[:, :-1]
    img[edge] = (*OUT, 255)
    # thruster glow under the sphere (soft, muted amber)
    for y in range(H):
        for x in range(W):
            d = math.hypot((x - cx) / 5.0, (y - (cy + R + 2.5)) / 2.0)
            if d < 1 and img[y, x, 3] == 0:
                img[y, x] = (*hx("#c79a52")[:3], int(150 * (1 - d)))
    return img


def gen_robot():
    yaws = [0.55, 0.25, -0.1, 0.25]
    strip = np.zeros((H, W * 4, 4), np.uint8)
    for i, yw in enumerate(yaws):
        strip[:, i * W:(i + 1) * W] = frame(yw, i)
    return strip
