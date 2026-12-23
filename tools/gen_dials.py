"""Faces of the instruments, the frame of the navigation screen and the grain of leather: python gen_dials.py <out dir>"""
import sys, math, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
OUT = sys.argv[1]; F = sys.argv[2]; N = 1024
font = lambda s: ImageFont.truetype(F, s)


def dial(name, top, step, minor, unit, red=None, label=str, old=False):
    im = Image.new("RGB", (N, N), (5, 6, 7) if not old else (9, 9, 8)); d = ImageDraw.Draw(im); c = N / 2; ink = (232, 236, 238) if not old else (236, 226, 190)
    for i in range(60): r = c * (1 - i / 60); v = int(6 + 12 * (1 - abs(r / c - .55) * 1.6)) if r / c > .2 else 7; d.ellipse([c - r, c - r, c + r, c + r], fill=(v, v, v + 1))
    ang = lambda v: math.radians(-120 + 240 * v / top - 90)
    if red is not None: d.arc([28, 28, N - 28, N - 28], math.degrees(ang(red)), math.degrees(ang(top)), fill=(214, 36, 18), width=26)
    n = int(round(top / minor))
    for i in range(n + 1):
        v = i * minor; a = ang(v); big = abs(v / step - round(v / step)) < 1e-6; r1, r0 = c - 30, c - (108 if big else 72); col = (225, 50, 28) if red is not None and v >= red else ink; d.line([c + math.cos(a) * r0, c + math.sin(a) * r0, c + math.cos(a) * r1, c + math.sin(a) * r1], fill=col, width=13 if big else 6)
        if big: t = label(int(round(v))); d.text((c + math.cos(a) * (c - 168), c + math.sin(a) * (c - 168)), t, font=font(88 if len(t) < 3 else 72), fill=ink, anchor="mm")
    for i, t in enumerate(unit): d.text((c, c + 230 + i * 62), t, font=font(50), fill=(150, 156, 160), anchor="mm")
    im = im.resize((512, 512), Image.LANCZOS); im.save(f"{OUT}/{name}.png")


dial("speed", 200, 20, 10, ["km/h"]); dial("speed_old", 200, 20, 10, ["km/h"], old=True); dial("speed_sport", 340, 40, 20, ["km/h"])
dial("rev", 7, 1, .5, ["x1000", "r/min"], 5.6); dial("rev_old", 7, 1, .5, ["x1000", "r/min"], 5.6, old=True); dial("rev_sport", 9, 1, .5, [], 7.8)
# frame of the navigation screen: a dark bar above and below with small signs
W, H = 1024, 600; im = Image.new("RGBA", (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.rectangle([0, 0, W, 62], fill=(10, 12, 14, 235)); d.rectangle([0, H - 84, W, H], fill=(10, 12, 14, 235))
for i in range(5):
    x = 102 + i * 205; y = H - 42; c = (90, 190, 255, 255) if i == 0 else (175, 182, 188, 255)
    if i == 0: d.polygon([(x, y - 24), (x + 20, y + 20), (x, y + 9), (x - 20, y + 20)], fill=c)
    if i == 1: d.ellipse([x - 20, y + 4, x - 2, y + 20], fill=c); d.line([x - 4, y + 12, x - 4, y - 22, x + 18, y - 26, x + 18, y + 4], fill=c, width=5); d.ellipse([x + 2, y - 2, x + 20, y + 14], fill=c)
    if i == 2: d.arc([x - 22, y - 22, x + 22, y + 22], 120, 60, fill=c, width=6); d.line([x, y, x + 10, y - 12], fill=c, width=5)
    if i == 3: [d.line([x - 20, y - 14 + k * 14, x + 20, y - 14 + k * 14], fill=c, width=5) for k in range(3)]
    if i == 4: d.ellipse([x - 21, y - 21, x + 21, y + 21], outline=c, width=6); d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=c)
for i in range(4): d.rectangle([W - 120 + i * 18, 44 - i * 9, W - 109 + i * 18, 46], fill=(200, 206, 210, 255))
im.save(f"{OUT}/screen.png")
# leather: cells of a voronoi pattern that closes at the edges, as a normal map
M = 512; r = np.random.default_rng(4); n = 1500; p = r.random((n, 2)); from scipy.spatial import cKDTree
q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)]); y, x = np.mgrid[0:M, 0:M] / M; dist, _ = cKDTree(q).query(np.stack([x.ravel(), y.ravel()], 1), k=2); h = np.clip((dist[:, 1] - dist[:, 0]).reshape(M, M) * 38, 0, 1) ** .5
f = np.fft.fft2(r.standard_normal((M, M))); k = np.hypot(np.fft.fftfreq(M)[:, None], np.fft.fftfreq(M)[None]); fine = np.fft.ifft2(f * np.exp(-(k / .12) ** 2)).real; h += fine / fine.std() * .05
g = np.fft.ifft2(np.fft.fft2(h) * np.exp(-(k / .16) ** 2)).real; dx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * 1.6; dy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * 1.6; v = np.stack([-dx, dy, np.ones_like(dx)], -1); v /= np.linalg.norm(v, axis=-1, keepdims=True); Image.fromarray(((v * .5 + .5) * 255).astype("u1")).save(f"{OUT}/leather_n.png")
