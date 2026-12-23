"""Generates the fourth map, Ireland and Scotland: high sea cliffs, green fields between stone walls, a glen with a loch, a hairpin pass and three lighthouses.

  python gen_isles.py ../assets/isles [--preview out.png]

Mask 3 here holds: g heather."""
import sys
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree
import mapkit as K
from mapkit import N, HALF, fbm, ss, spline, sample, raster, tint, log

LOCH = (1080.0, -92.0, 62.0)
CAPES = [((-1150, 1000), (-1690, 1120), 78), ((1000, -1500), (1130, -1880), 74), ((820, 1500), (960, 1890), 76)]      # each carries a lighthouse
BEACHES = [(-1405, -800, 230), (330, 1640, 260), (1650, 1560, 220), (150, -1700, 200)]
STACKS = [(-1575, 150, 17, 74), (-1530, 235, 10, 46), (-1480, -210, 14, 58), (-1430, 520, 12, 34), (1230, -1800, 11, 27)]
west = lambda Z: -1270 + 150 * np.sin(Z / 430 + .5) + 62 * np.sin(Z / 163 + 2) + 26 * np.sin(Z / 71)
south = lambda X: 1690 + 110 * np.sin(X / 390 + 1) + 45 * np.sin(X / 140)
north = lambda X: -1720 + 100 * np.sin(X / 420) + 40 * np.sin(X / 150 + 2)
glen = lambda X: -350 + 260 * np.sin((X - 200) / 560)


def shore(X, Z):
    """metres inland, negative at sea"""
    u = np.minimum(np.minimum(X - west(Z), south(X) - Z), Z - north(X))
    for (ax, az), (bx, bz), r in CAPES: t = np.clip(((X - ax) * (bx - ax) + (Z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1); u = np.maximum(u, r * (1 - .25 * t) - np.hypot(X - ax - t * (bx - ax), Z - az - t * (bz - az)))
    return (u + 20 * fbm(X, Z, 120, 3, 601, False)).astype(np.float32)


def cliffy(X, Z):
    k = np.ones(np.broadcast(X, Z).shape, np.float32)
    for x, z, r in BEACHES: k *= ss(r * .8, r * 1.25, np.hypot(X - x, Z - z))
    return k


def base(X, Z, u):
    """the land without its cliffs"""
    low = 27 + 17 * fbm(X, Z, 430, 4, 603, False) + 7 * fbm(X, Z, 150, 3, 604, False); moher = 138 * ss(-1050, -150, Z) * ss(1080, 260, Z) * ss(1000, 60, u) * (X < 200)
    rough = 1 + .55 * fbm(X, Z, 520, 5, 605, True) - .15; gap = np.exp(-(np.abs(X - 330) / 330) ** 3); ridge = 560 * np.exp(-(np.abs(Z + 960 + 60 * np.sin(X / 300)) / (330 + 60 * gap)) ** (2.2 - .5 * gap)) * (1 - .52 * gap) + 470 * np.exp(-(np.abs(Z - 420 + .18 * (X - 900)) / 360) ** 2.2) * ss(330, 800, X); peaks = .72 + .55 * fbm(X, Z, 640, 3, 606, False) + .2 * np.sin(X / 210)
    hills = ridge * rough * peaks * ss(-560, 120, X + 90 * fbm(X, Z, 300, 3, 607, False)) * ss(60, 420, u); d = np.abs(Z - glen(X)); valley = ss(330 + 120 * gap, 95, d) * ss(-350, 50, X); hills = hills * (1 - valley) + 40 * valley * ss(-250, 300, X) * (1 + .15 * fbm(X, Z, 90, 3, 608, False))      # a trough planed by ice
    return low + moher + np.maximum(hills, 0)


def macro(X, Z): u = shore(X, Z); h = base(X, Z, u); return np.where(u > 0, 2 + (h - 2) * ss(0, 60, u), np.maximum(u * .13, -46)).astype(np.float32) + (np.maximum(np.abs(X), np.abs(Z)) > 3000) * np.float32(0)


def coast(h, X, Z):
    """sheer faces with ledges where the coast is not a beach, and the stacks that the sea has left standing"""
    u = shore(X, Z) + 9 * fbm(X, Z, 52, 3, 611, True) + 3.5 * fbm(X, Z, 15, 2, 612, True) - 5; k = cliffy(X, Z); b = base(X, Z, np.maximum(u, 0)); f = k * ss(175, 95, u) * (u > 0); h = h * (1 - f) + b * f
    prof = .62 * ss(0, 6, u) + .18 * ss(8, 12, u) + .20 * ss(14, 20, u); land = np.where(u > 0, h * (1 - k) + (h * prof + 1.0) * k, h); sea = np.maximum(np.minimum(h, -5 + u * .22), -46); h = np.where(u > 0, land, h * (1 - k) + sea * k)
    for x, z, r, H in STACKS: d = np.hypot(X - x, Z - z) / r + .35 * fbm(X, Z, 13, 3, 613, False); h = np.maximum(h, np.where(d < 1.6, (H - 3 * d) * ss(1.12, .74, d) - 4, -99))
    return h


def main(out, preview):
    far, h, flow, X, Z = K.land(macro, coast, 700_000); X1, Z1 = K.grid(); lx, lz, lev = LOCH
    h, lake = K.tarn(h, X1, Z1, lx, lz, lev, 385, 92, 16, .55); isl = np.hypot(X1 - 1240, Z1 + 78) + 5 * fbm(X1, Z1, 25, 3, 62, False); h = np.maximum(h, np.where(isl < 60, lev + 3.0 - np.maximum(isl - 24, 0) * .42, -99)).astype(np.float32); causeway = np.hypot(X1 - 1240, np.maximum(np.abs(Z1 + 145) - 60, 0)); h = np.maximum(h, np.where(causeway < 14, lev + 1.5 - np.maximum(causeway - 4.5, 0) * .8, -99)).astype(np.float32)
    rivers = [([(lx - 350, lz - 8), (520, -205), (330, -300), (90, -330), (-120, -190), (-240, 90), (-190, 380), (-40, 620), (60, 900), (40, 1180), (190, 1420), (300, 1660), (330, 1800)], lev, 0.0, [6, 7, 8, 10, 11, 16], 10), ([(1345, -470), (1290, -390), (1235, -290), (1190, -170)], None, lev, [2, 3, 4], 5), ([(862, 215), (872, 130), (866, 60), (850, 0)], None, lev, [2, 3, 3], 4)]
    h, river, q, rd, rlev = K.carve(h, X1, Z1, rivers, lake, lev, lambda rd, rw: .5 + np.clip(rd - rw, 0, 70) * .16 + np.clip(rd - rw - 22, 0, 70) * .32); log('loch, rivers')
    h = K.beaches(h, X1, Z1, cliffy(X1, Z1), 1.4); u1 = shore(X1, Z1)
    # ---- over the hills: hairpins on both sides of the saddle
    sz = -HALF + 700 + int(np.argmax(nd.gaussian_filter(h, 12)[700:1500, HALF + 330])); h, serp = K.over_the_pass(h, [((330., sz - 30.), -np.pi / 2, 58, (0, 640), (sz, -1540)), ((330., sz + 30.), np.pi / 2, 92, (-60, 760), (sz, -395))], seeds=26, most=16); log('saddle at', sz)
    # ---- the road along the edge of the ocean
    zs = np.arange(-1480, 1290, 6.0); xs = west(zs) + 92 + 34 * np.sin(zs / 88 + 1) + 20 * np.sin(zs / 41) + 40 * ss(-560, -760, zs) * ss(-1050, -900, zs); cl = spline(np.c_[nd.gaussian_filter1d(xs, 3), zs], 1.0, smooth=40.0)
    tip = lambda i, t: tuple(np.array(CAPES[i][0]) * (1 - t) + np.array(CAPES[i][1]) * t)
    P = dict(start=(-640.0, 1230.0), moher=tuple(cl[int(np.argmin(np.abs(cl[:, 1] - 70)))]), coastsouth=tuple(cl[-1]), coastnorth=tuple(cl[0]), light1=tip(0, .82), light2=tip(1, .78), light3=tip(2, .80), passnorth=tuple(serp[-1]) if serp[-1][1] < sz else tuple(serp[0]), passglen=tuple(serp[0]) if serp[-1][1] < sz else tuple(serp[-1]), saddle=(330.0, float(sz)),
             glenmouth=(-260.0, -330.0), lochwest=(640.0, -235.0), castle=(1240.0, -205.0), locheast=(1560.0, -150.0), glenend=(1930.0, -420.0), beach=(-1330.0, -800.0), southbeach=(380.0, 1560.0), eastbeach=(1640.0, 1490.0), northbeach=(150.0, -1610.0), stones=(-330.0, 760.0), village=(-120.0, 1330.0), farm=(-700.0, 560.0), bog=(-560.0, -120.0), heath=(1250.0, 900.0), ford=(-40.0, 640.0))
    slope0 = np.hypot(*np.gradient(nd.gaussian_filter(h, 2))); water = 60 * (h < 1.6) + 140 * (lake < 1.15) + 34 * (q < 2.0) + 60 * (u1 < 16); R = K.Roads(h, P, water, 30 * ss(.5, 1.1, slope0) + 2.5 * fbm(X1, Z1, 170, 3, 620, False).clip(0)); R.add('coastnorth', 'coastsouth', 'cliff', cl, True); R.add('passglen', 'passnorth', 'serp', serp, True)
    for a, b, kind in [('start', 'coastsouth', 'paved'), ('start', 'village', 'paved'), ('village', 'southbeach', 'paved'), ('southbeach', 'light3', 'paved'), ('coastsouth', 'light1', 'paved'), ('passnorth', 'northbeach', 'paved'), ('northbeach', 'coastnorth', 'paved'), ('passnorth', 'light2', 'paved'), ('passglen', 'glenmouth', 'paved'), ('passglen', 'lochwest', 'paved'), ('lochwest', 'castle', 'paved'), ('castle', 'locheast', 'paved'), ('locheast', 'glenend', 'paved'), ('start', 'farm', 'paved'), ('farm', 'glenmouth', 'paved'),
                       ('farm', 'moher', 'dirt'), ('farm', 'stones', 'dirt'), ('stones', 'ford', 'rocky'), ('ford', 'heath', 'dirt'), ('ford', 'village', 'dirt'), ('glenmouth', 'bog', 'mud'), ('bog', 'farm', 'mud'), ('heath', 'eastbeach', 'dirt'), ('light3', 'eastbeach', 'sand'), ('heath', 'southbeach', 'dirt'), ('beach', 'coastnorth', 'sand'), ('beach', 'bog', 'dirt'), ('stones', 'start', 'dirt')]: R.add(a, b, kind, paved=kind == 'paved', smooth=14.0)
    wet = np.clip(ss(.0, .4, fbm(X1, Z1, 240, 3, 55, False)) * .8 + ss(50, 8, rd) * .5 + .7 * ss(380, 120, np.hypot(X1 + 540, Z1 + 130)), 0, 1); h, T = K.beds(h, X1, Z1, R, q, rlev, lake, wet, dict(cliff=17, serp=9, paved=20), ('serp',)); td, trail, paved = T['td'], T['trail'], T['paved']

    gz, gx = np.gradient(nd.gaussian_filter(h, 1.2)); slope = np.hypot(gx, gz); sd = K.W.coastline(h, 5.0); under = h < np.maximum.reduce([np.where(q < 1.5, rlev, -99), np.where(lake < 1.25, lev, -99), np.zeros_like(h)]) + .06; clear = np.ones_like(h)
    for k_, r0 in (('start', 45), ('saddle', 30), ('light1', 60), ('light2', 60), ('light3', 60), ('castle', 60), ('village', 90), ('stones', 40), ('farm', 45), ('beach', 40), ('southbeach', 40)): clear *= ss(r0 * .55, r0, np.hypot(X1 - P[k_][0], Z1 - P[k_][1]))
    fn = fbm(X1, Z1, 330, 4, 51, False) + .35 * fbm(X1, Z1, 60, 3, 52, False); inglen = ss(420, 200, np.abs(Z1 - glen(X1))) * ss(-150, 200, X1); forest = np.maximum(ss(.05, .26, fn) * inglen, ss(.36, .5, fn)) * ss(1.1, .7, slope) * ss(8, 16, h) * ss(150, 300, u1) * ss(250, 170, h) * clear * ss(3.6, 6.2, td)
    heather = ss(70, 130, h + 50 * fbm(X1, Z1, 130, 3, 630, False)) * ss(.05, .32, fbm(X1, Z1, 210, 4, 631, False) + .12) * ss(-700, 0, X1) * (1 - forest); peb = np.clip(np.maximum(ss(2.1, 1.25, q) * ss(6, 1.5, h - rlev), T['rocky']) + .5 * ss(.62, .9, slope) * ss(130, 220, h), 0, 1)
    O = K.Out(out, h, under); O.mask('mask', trail * (1 - T['rocky'] * .6) * (1 - T['sandy'] * .8), wet, forest, peb); O.mask('mask2', None, None, None, paved); O.mask('mask3', None, heather, None, None)

    # ---- stone walls round the fields: a net of crooked lines
    fields = ss(75, 55, h) * ss(100, 170, u1) * ss(.30, .22, slope) * ss(260, 60, X1 - 330) * ss(-250, -80, Z1) * (rd > 26) * (1 - forest) * clear; g = np.random.default_rng(31); W = []
    for ax, n in ((0, 19), (1, 17)):
        for i in range(n):
            t = np.arange(-1500, 1700, 1.86); o = (-1500 if ax else -300) + i * 118 + 24 * np.sin(t / 137 + i * 1.7) + 9 * np.sin(t / 41 + i * 2.9); x, z = (o, t) if ax else (t, o); on = np.repeat(g.random(len(t) // 62 + 1) < .74, 62)[:len(t)]; ii, jj = np.clip((z + HALF).astype(int), 0, N - 1), np.clip((x + HALF).astype(int), 0, N - 1); on &= (fields[ii, jj] > .5) & (td[ii, jj] > 5.5); d = np.arctan2(np.gradient(z), np.gradient(x)); W.append(np.stack([x[on], z[on], -d[on]], 1))
    W = np.concatenate(W); g = np.random.default_rng(32); O.save('walls', W[:, 0], sample(h, W[:, 0], W[:, 1]) - .12, W[:, 1], g.uniform(.94, 1.06, len(W)), W[:, 2] + (g.random(len(W)) > .5) * np.pi, np.zeros(len(W), int), 1)
    wallnear = cKDTree(W[:, :2])

    turn = lambda g, m: g.uniform(0, 6.283, m); x, z, y, g = O.place(5.6, forest * .75, 1); u = g.random(len(x)); s = g.uniform(.6, 1.15, len(x)); kind = np.where(u < .5, g.integers(0, 3, len(x)), np.where(u < .78, g.integers(3, 5, len(x)), 5)); O.save('trees', x, y - .15, z, s, turn(g, len(x)), kind, 6)
    x2, z2, y2, g = O.place(26, .10 * (1 - forest) * ss(12, 20, h) * ss(150, 260, u1) * clear * ss(8, 11, td) * ss(.45, .25, slope) * ss(220, 120, h), 2); k2 = np.where(g.random(len(x2)) < .65, 5, 3); s2 = g.uniform(.5, .9, len(x2)); O.save('lone', x2, y2 - .1, z2, s2, turn(g, len(x2)), k2, 6); O.boards((x, y, z, s, kind), (x2, y2, z2, s2, k2))
    gorse = ss(.02, .28, fbm(X1, Z1, 95, 3, 640, False)) * ss(.75, .5, slope) * ss(6, 11, h) * ss(190, 120, h) * (1 - forest) * clear * ss(4.6, 7, td) * (rd > 12); x, z, y, g = O.place(4.4, gorse * .30 + forest * .12, 3); O.save('bushes', x, y - .05, z, g.uniform(.6, 1.5, len(x)), turn(g, len(x)), (forest[(z + HALF).astype(int), (x + HALF).astype(int)] > .4).astype(int), 2)
    x, z, y, g = O.place(2.4, (forest * .45 + .5 * ss(.12, .3, fbm(X1, Z1, 70, 3, 641, False)) * ss(.15, .3, slope) * ss(.8, .6, slope) * ss(20, 40, h) * ss(230, 170, h)) * ss(3.6, 5.2, td), 4); O.save('ferns', x, y, z, g.uniform(.8, 1.7, len(x)), turn(g, len(x)), g.integers(0, 4, len(x)), 4)
    rk = (.010 + .22 * ss(1.0, 1.4, q) * ss(2.6, 1.7, q) + .16 * ss(.55, .9, slope) * ss(1.5, 1.0, slope) + .10 * ss(130, 240, h) + .12 * ss(3.5, 1, h) * cliffy(X1, Z1)) * np.where(T['is_']('rocky'), ss(6.5, 9, td), ss(5.4, 7.4, td)) * ss(.5, 1, clear); x, z, y, g = O.place(8, rk, 5); s = np.clip(g.lognormal(-.35, .6, len(x)), .25, 3.0); xb, zb, yb, gb = O.place(2.2, np.where(paved > .1, 0, T['is_']('rocky') * ss(4.2, 2.5, td) * .30), 15); x, z, y, s = np.r_[x, xb], np.r_[z, zb], np.r_[y, yb], np.r_[s, gb.uniform(.10, .26, len(xb))]; O.save('rocks', x, y - .12 * s, z, s, turn(g, len(x)), g.integers(0, 8, len(x)), 8, .28)
    x, z, y, g = O.place(30, ss(1.1, 1.5, nd.gaussian_filter(slope, 4)) * ss(16, 26, td) * (h > 90) * (u1 > 120) * .3, 6); O.cliffs(x, z, g); x, z, y, g = O.place(22, forest * .3 * ss(7, 10, td), 7); O.save('logs', x, y + .06, z, g.uniform(.7, 1.3, len(x)), turn(g, len(x)), g.integers(0, 2, len(x)), 2)

    # ---- cottages beside the roads
    g = np.random.default_rng(8); homes = []; lines = [L for L, k_ in zip(R.lines, R.kinds) if k_ == 'paved']
    for _ in range(6000):
        L = lines[int(g.integers(len(lines)))]; i = int(g.integers(12, len(L) - 12)); f = L[i + 6] - L[i - 6]; f /= np.hypot(*f); sd_ = 1 if g.random() < .5 else -1; p = L[i] + np.array([-f[1], f[0]]) * sd_ * g.uniform(13, 21); a_, b_ = int(p[1] + HALF), int(p[0] + HALF); w = h[a_ - 7:a_ + 8, b_ - 7:b_ + 8]
        if w.size < 200 or w.max() - w.min() > 2.6 or td[a_, b_] < 11 or u1[a_, b_] < 60 or h[a_, b_] < 9 or h[a_, b_] > 120 or q[a_, b_] < 3 or lake[a_, b_] < 1.3 or forest[a_, b_] > .1 or wallnear.query(p)[0] < 8: continue
        vil = np.hypot(p[0] - P['village'][0], p[1] - P['village'][1]) < 230; gap = 19 if vil else 260
        if any(np.hypot(p[0] - o[0], p[1] - o[1]) < gap for o in homes): continue
        homes.append([round(float(p[0]), 2), round(float(p[1]), 2), round(float(np.arctan2(f[0], f[1]) + (np.pi if sd_ > 0 else 0)), 3), round(float(w.min()), 2), int(g.integers(0, 4))])
        if len(homes) >= 26: break
    log('cottages', len(homes)); light = []
    for i in range(3): p = np.array(tip(i, 1.0)); a = np.array(tip(i, .86)); light.append([float(a[0]), float(a[1])])
    col = np.zeros((N, N, 3), np.float32); col[:] = (.33, .50, .22); col = tint(col, ss(.0, .5, fbm(X1, Z1, 150, 3, 650, False)), (.42, .55, .25)); col = tint(col, heather * .7, (.45, .30, .38)); col = tint(col, forest * .85, (.10, .24, .12)); col = tint(col, ss(200, 330, h) * .6, (.45, .42, .30)); col = tint(col, ss(.8, 1.3, slope), (.40, .40, .38)); col = tint(col, ss(4, 2, h) * (1 - cliffy(X1, Z1)), (.86, .80, .62)); col = tint(col, trail * .9, (.62, .55, .42)); col = tint(col, paved, (.20, .20, .23))
    O.finish(far, X, Z, river, q, rlev, lake, dict(x=lx, z=lz, level=lev, w=1010, d=330), np.ones_like(h), R, P, lights=light, homes=homes, castle=[1240.0, -78.0]); O.picture(col, far, preview); log('saved')


if __name__ == '__main__':
    a = sys.argv[1:]; main(a[0], a[a.index('--preview') + 1] if '--preview' in a else None)
