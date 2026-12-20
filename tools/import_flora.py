"""Import M87's painted plant sheets (day versions) as in-game flora sprites.
Each cell: key out the dark background, crop, scale to game size, mute towards our palette,
add a dark outline. 3 frames per species (original, mirrored, mirrored + slight tint)."""
import colorsys
from collections import deque
import numpy as np
from PIL import Image, ImageFilter

SHEETS = {
    "flora25": ("art_src/flora_refs/flora25_tag.jpg", 7, 160,
                [(25, 200), (296, 424), (541, 648), (758, 871)]),
    "xeno30": ("art_src/flora_refs/xeno30_tag.jpg", 6, 224,
               [(11, 200), (231, 359), (387, 488), (520, 613), (643, 727)]),
}


def cell(sheet, idx):
    path, cols, cw, rows = SHEETS[sheet]
    im = np.asarray(Image.open(path).convert("RGB")).astype(np.int32)
    r, c = divmod(idx, cols)
    y0, y1 = rows[r]
    return im[max(0, y0 - 4):y1 + 3, c * cw:(c + 1) * cw]


def key_bg(px, tol=26):
    """Flood fill the background from the cell border -> alpha mask."""
    h, w, _ = px.shape
    bg = np.median(np.concatenate([px[0], px[-1], px[:, 0], px[:, -1]]), axis=0)
    near = np.abs(px - bg).sum(2) < tol
    seen = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if near[y, x]:
                seen[y, x] = True; q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if near[y, x] and not seen[y, x]:
                seen[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not seen[ny, nx] and near[ny, nx]:
                seen[ny, nx] = True; q.append((ny, nx))
    return ~seen


def mute(rgb, sat=0.78, val=0.9):
    out = np.empty_like(rgb)
    for i, (r, g, b) in enumerate(rgb.reshape(-1, 3) / 255.0):
        h, s, v = colorsys.rgb_to_hsv(r, g, b)
        out.reshape(-1, 3)[i] = np.array(colorsys.hsv_to_rgb(h, s * sat, v * val)) * 255
    return out


def to_sprite(px, height, width_max=None, sat=0.78, val=0.9):
    a = key_bg(px)
    ys, xs = np.nonzero(a)
    px, a = px[ys.min():ys.max() + 1, xs.min():xs.max() + 1], a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    # erode the anti-aliased fringe against the background
    am = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3))
    rgba = np.dstack([px.astype(np.uint8), np.asarray(am)])
    im = Image.fromarray(rgba, "RGBA")
    s = height / im.height
    if width_max and im.width * s > width_max:
        s = width_max / im.width
    w, h = max(4, round(im.width * s)), max(4, round(im.height * s))
    # premultiplied-ish downscale: average colour only from opaque pixels
    col = im.convert("RGB").resize((w, h), Image.BOX)
    al = np.asarray(im.split()[3].resize((w, h), Image.BOX)).astype(np.float32)
    rgb = np.asarray(col, np.float32)
    # sharpen a bit (pixel-art crispness)
    rgb = np.asarray(Image.fromarray(rgb.astype(np.uint8)).filter(ImageFilter.UnsharpMask(1.2, 60, 2)), np.float32)
    rgb = mute(rgb, sat, val)
    alpha = (al > 120).astype(np.uint8) * 255
    out = np.zeros((h + 2, w + 2, 4), np.uint8)
    out[1:-1, 1:-1, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
    out[1:-1, 1:-1, 3] = alpha
    m = out[..., 3] > 0
    edge = np.zeros_like(m)
    edge[1:] |= m[:-1] & ~m[1:]; edge[:-1] |= m[1:] & ~m[:-1]
    edge[:, 1:] |= m[:, :-1] & ~m[:, 1:]; edge[:, :-1] |= m[:, 1:] & ~m[:, :-1]
    out[edge] = (14, 12, 9, 255)
    return out


def strip3(spr, fw, fh, pad):
    """3 frames (orig, mirrored, mirrored+warmer), bottom-aligned with `pad` px below the base,
    plus a soft ground shadow."""
    h, w, _ = spr.shape
    out = np.zeros((fh, fw * 3, 4), np.uint8)
    for f in range(3):
        s = spr if f == 0 else spr[:, ::-1]
        if f == 2:
            s = s.copy()
            s[..., 0] = np.clip(s[..., 0] * 1.06, 0, 255)
            s[..., 2] = np.clip(s[..., 2] * 0.94, 0, 255)
        x0 = f * fw + (fw - w) // 2
        y0 = fh - pad - h
        # shadow
        yy, xx = np.mgrid[0:fh, 0:fw]
        sh = (((xx - fw / 2) / (w * 0.42)) ** 2 + ((yy - (fh - pad - 1)) / 3.2) ** 2) <= 1
        region = out[:, f * fw:(f + 1) * fw]
        region[sh & (region[..., 3] == 0)] = (8, 7, 5, 90)
        ys0, xs0 = max(0, y0), max(0, x0 - f * fw)
        sub = s[ys0 - y0:, :]
        hh = min(sub.shape[0], fh - ys0)
        ww = min(w, fw - xs0)
        tgt = out[ys0:ys0 + hh, f * fw + xs0:f * fw + xs0 + ww]
        src = sub[:hh, :ww]
        m = src[..., 3] > 0
        tgt[m] = src[m]
    return out


def import_all(art_dir, save):
    """Replace the procedural flora art with M87's sheets (if present) and add the Xeno species."""
    import os
    from flora import SPECIES, XENO
    if not os.path.exists(SHEETS["flora25"][0]):
        return False
    for i, (key, name, fn, (fw, fh), pad, col) in enumerate(SPECIES):
        spr = to_sprite(cell("flora25", i), fh - pad - 3, fw - 4)
        save(strip3(spr, fw, fh, pad), "flora_%s.png" % key)
    for (key, name, idx, (fw, fh), pad, col) in XENO:
        spr = to_sprite(cell("xeno30", idx), fh - pad - 3, fw - 4, sat=1.15, val=1.08)
        save(strip3(spr, fw, fh, pad), "flora_%s.png" % key)
    return True
