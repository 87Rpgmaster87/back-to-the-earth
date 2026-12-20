"""Night glow mask for the Dornläufer: violet spikes + teal accents (drawn additive at night)."""
import numpy as np
from PIL import Image, ImageFilter


def build(src, dst):
    im = np.asarray(Image.open(src).convert("RGBA")).astype(np.int16)
    r, g, b, a = [im[:, :, i] for i in range(4)]
    violet = (a > 0) & (b > g + 25) & (r > g + 5)
    teal = (a > 0) & (g > r + 30) & (b > r + 20)
    out = np.zeros(im.shape, np.uint8)
    out[violet] = (190, 90, 255, 255)
    out[teal] = (80, 255, 230, 255)
    img = Image.fromarray(out, "RGBA")
    Image.alpha_composite(img.filter(ImageFilter.GaussianBlur(3)), img).save(dst)
