"""Draws the tropical leaves (banana, taro, bamboo) as cut-out textures. No downloads: every pixel is computed.
  python gen_leaves.py ../assets/plants"""
import sys
import numpy as np
from PIL import Image, ImageFilter
OUT = sys.argv[1]; rng = np.random.default_rng(4)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(w, h, c, seed):
    g = np.random.default_rng(seed).random((max(2, h // c), max(2, w // c))).astype('f4'); return np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC))
def save(name, rgb, a):
    # colour bled past the cut edge, so that small mip levels do not get a dark rim
    im = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype('u1')); m = Image.fromarray(((a > .5) * 255).astype('u1')); base = im.copy()
    for r in (4, 12, 40):
        w = np.asarray(m.filter(ImageFilter.GaussianBlur(r)), 'f4')[..., None] / 255 + 1e-3; c = np.asarray(Image.composite(im, Image.new('RGB', im.size), m).filter(ImageFilter.GaussianBlur(r)), 'f4') / w; base = Image.composite(base, Image.fromarray(np.clip(c, 0, 255).astype('u1')), m) if r == 4 else base
    Image.merge('RGBA', (*base.split(), Image.fromarray((np.clip(a, 0, 1) * 255).astype('u1')))).save(f'{OUT}/{name}.png', optimize=True)

# banana: a long paddle split along its side veins by the wind; the stalk is at the bottom of the picture
W, H = 384, 1024; y, x = np.mgrid[0:H, 0:W]; t = 1 - y / H; u = (x / W - .5) * 2
half = .92 * ss(.02, .16, t) * ss(1.0, .72, t) ** .7 + .0; v = np.abs(u); along = t * 1.0 - v * .13                       # veins run out and slightly up
veins = .5 + .5 * np.sin(along * 420); cut = np.zeros_like(u)
for s in (-1, 1):
    for k in np.sort(rng.uniform(.10, .95, 15)): cut = np.maximum(cut, ((u * s) > 0) * ss(.010 * rng.uniform(.3, 1.0), .0, np.abs(along - k - .004 * np.sin(v * 9))) * ss(rng.uniform(.15, .75), 1.0, v))
a = ss(0, .03, half - v) * (1 - (cut > .25)); a = np.maximum(a, ss(.05, .03, v) * (t < .95))
g = np.array([.20, .37, .07]) * (.82 + .16 * veins[..., None] + .3 * noise(W, H, 60, 1)[..., None]); g = g * (1 - .25 * ss(.0, .5, .5 - v)[..., None]); rib = ss(.055, .02, v)[..., None]; g = g * (1 - rib) + np.array([.46, .55, .20]) * rib
brown = ss(.72, .98, v / np.maximum(half, .05) * .8 + .35 * noise(W, H, 24, 2))[..., None] * .75; g = g * (1 - brown) + np.array([.33, .24, .10]) * brown; save('leaf_banana', g, a)

# taro: one heart-shaped leaf, veins fanning out from where the stalk joins
W = H = 512; y, x = np.mgrid[0:H, 0:W]; u = (x / W - .5) * 2; t = 1 - y / H; cy = .30; dx, dy = u, (t - cy) * 2; an = np.arctan2(dx, dy); r = np.hypot(dx, dy); aa = np.abs(an) / np.pi
R = np.interp(aa, [0, .08, .2, .4, .6, .78, .9, .97, 1.0], [1.36, 1.12, .92, .84, .80, .72, .60, .36, .10]) * (1 + .02 * np.sin(an * 24)); a = ss(0, .025, R - r); vn = np.zeros_like(r)
for q in (0, .13, .27, .42, .58, .74, .88): vn = np.maximum(vn, ss(.030, .008, np.abs(aa - q) * np.pi * r) * ss(1.2, .2, r / np.maximum(R, .1)))
fine = .5 + .5 * np.sin(r * 60 - np.abs(np.sin(an * 7)) * 8); g = np.array([.13, .30, .07]) * (.80 + .12 * fine[..., None] + .4 * noise(W, H, 50, 3)[..., None]); g = g * (1 - vn[..., None] * .8) + np.array([.42, .55, .22]) * vn[..., None] * .8; save('leaf_taro', g, a)

# bamboo: a twig with narrow drooping blades
W = H = 768; rgb = np.zeros((H, W, 3), 'f4'); al = np.zeros((H, W), 'f4'); y, x = np.mgrid[0:H, 0:W]; px, py = x / W, 1 - y / H
def blade(bx, by, ang, L, w, c):
    d = np.array([np.sin(ang), np.cos(ang)]); qx, qy = px - bx, py - by; s = (qx * d[0] + qy * d[1]) / L; o = qx * d[1] - qy * d[0] + .05 * s * s * np.sign(ang); hw = w * np.clip(s, 0, 1) ** .45 * np.clip(1 - s, 0, 1) ** .85 * 1.9; m = (np.abs(o) < hw) & (s > 0) & (s < 1); k = (.75 + .25 * (np.abs(o) > .12 * hw) + .15 * np.sin(o * 900))[..., None]; rgb[m] = (np.array(c) * k)[m]; al[m] = 1
stemx = lambda t: .5 + .06 * np.sin(t * 3); m = np.abs(px - stemx(py)) < .006 * (1.2 - py); m &= py < .9; rgb[m] = (.35, .36, .12); al[m] = 1
for i in range(46):
    t = .04 + .88 * i / 46; s = -1 if i % 2 else 1; blade(stemx(t), t, s * rng.uniform(.5, 1.5), rng.uniform(.24, .40), .017, np.array([.24, .37, .09]) * rng.uniform(.75, 1.25))
save('leaf_bamboo', rgb, al)

# the green, ringed cane of the bamboo and the smooth fibrous stem of the banana
W, H = 128, 512; y, x = np.mgrid[0:H, 0:W]; n = noise(W, H, 16, 5); st = np.asarray(Image.fromarray(np.random.default_rng(6).random((4, W)).astype('f4')).resize((W, H), Image.BICUBIC)); ring = ss(.03, .0, np.abs(y / H - .5) ); c = np.array([.36, .44, .13]) * (.75 + .35 * st + .2 * n)[..., None]; c = c * (1 - ring[..., None]) + np.array([.55, .52, .33]) * ring[..., None]; Image.fromarray((np.clip(c, 0, 1) * 255).astype('u1')).save(f'{OUT}/bark_bamboo.jpg', quality=90)
