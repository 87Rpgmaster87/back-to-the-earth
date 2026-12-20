"""Heavy breathing loop for low oxygen (deterministic). Writes audio/breath.wav."""
import wave
import numpy as np

SR = 22050
rng = np.random.default_rng(7)


def band(noise, lo, hi):
    f = np.fft.rfft(noise)
    fr = np.fft.rfftfreq(noise.size, 1 / SR)
    f[(fr < lo) | (fr > hi)] = 0
    return np.fft.irfft(f, noise.size)


def breath(dur, lo, hi, peak, shape):
    n = int(dur * SR)
    x = band(rng.standard_normal(n), lo, hi)
    t = np.linspace(0, 1, n)
    env = np.sin(np.pi * t ** shape) ** 2
    return x / np.abs(x).max() * env * peak


inhale = breath(0.85, 900, 4200, 0.55, 0.7)    # sharp, through the mask
exhale = breath(1.05, 350, 2200, 0.75, 1.4)    # longer, lower, tired
gap = np.zeros(int(0.12 * SR))
loop = np.concatenate([inhale, gap, exhale, gap * 2])
loop *= 0.9 / np.abs(loop).max()
pcm = (loop * 32767).astype("<i2")
with wave.open("audio/breath.wav", "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print(len(loop) / SR, "s")
