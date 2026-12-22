"""Textures for the shore: sea foam (r fine lace, g broad patches) and a coconut palm frond with alpha.
  python gen_shore.py ../assets"""
import sys, numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial import cKDTree
OUT = sys.argv[1]; g = np.random.default_rng(4); N = 1024


def cells(n, seed, warp):
    """tileable distance between the two nearest cell walls: thin bright lines, like foam left behind by a wave"""
    r = np.random.default_rng(seed); p = r.random((n, 2)); p = np.concatenate([p + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    y, x = np.mgrid[:N, :N] / N; w = 2 * np.pi
    x = x + warp * (np.sin(w * (3 * y + .2)) * .6 + np.sin(w * (5 * y + 2 * x)) * .4 + .5 * np.sin(w * (9 * x - 7 * y)))
    y = y + warp * (np.sin(w * (2 * x + .7)) * .6 + np.sin(w * (4 * x - 3 * y)) * .4 + .5 * np.sin(w * (8 * x + 6 * y)))
    d, _ = cKDTree(p).query(np.stack([x.ravel(), y.ravel()], 1), k=2); return ((d[:, 1] - d[:, 0]) * np.sqrt(n)).reshape(N, N)


big, mid, small = cells(70, 1, .012), cells(330, 2, .006), cells(1700, 3, .003)
lace = np.exp(-big * 6) * .55 + np.exp(-mid * 5) * .55 + np.exp(-small * 3.2) * .38
f = np.fft.rfft2(g.normal(size=(N, N))); k = np.hypot(np.fft.fftfreq(N)[:, None] * N, np.fft.rfftfreq(N)[None] * N)
low = np.fft.irfft2(f * np.where(k > 1, 1 / np.maximum(k, 1) ** 1.7, 0) * (k < 60)); low = np.argsort(np.argsort(low.ravel())).reshape(N, N) / N ** 2
lace = np.argsort(np.argsort((lace * (.75 + .5 * low)).ravel())).reshape(N, N) / N ** 2   # rank: a threshold t covers exactly 1 - t of the area
Image.fromarray((np.dstack([lace, low, lace * 0]) * 255).astype(np.uint8)).save(f'{OUT}/ground/foam.png')

W, H = 512, 1024; im = Image.new('RGB', (W * 2, H * 2)); al = Image.new('L', im.size); d, a = ImageDraw.Draw(im), ImageDraw.Draw(al)
im.paste((70, 96, 30), (0, 0, W * 2, H * 2))
for s in (-1, 1):
    for i in range(74):
        t = .05 + .94 * i / 73; y0 = H * 2 * (1 - t); L = W * .98 * (np.sin(np.pi * min(1, t * .80 + .2)) ** .6 * .9 + .06) * g.uniform(.88, 1.04); an = .35 + .75 * t
        x1, y1 = W + s * L * np.cos(an * .6), y0 - L * .62 * np.sin(an); w = 9 * (1.1 - .5 * t); c = g.uniform(.75, 1.15); col = tuple(int(v * c) for v in ((74, 104, 32) if g.random() > .06 else (120, 104, 48)))
        mx, my = (W + x1) / 2, (y0 + y1) / 2 - 10
        for q in (d, a): q.polygon([(W, y0 + w), (mx, my + w), (x1, y1), (mx, my - w), (W, y0 - w)], fill=col if q is d else 255)
        d.line([(W, y0), (mx, my), (x1, y1)], fill=tuple(int(v * 1.25) for v in col), width=2)
for q in (d, a): q.polygon([(W - 11, H * 2), (W + 11, H * 2), (W + 2, 0), (W - 2, 0)], fill=(128, 126, 62) if q is d else 255)
im.putalpha(al); im.resize((W, H), Image.LANCZOS).save(f'{OUT}/plants/leaf_palm.png')
