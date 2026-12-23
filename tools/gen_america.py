"""Generates the third map, the American West: a redwood coast, a pass, red canyon country and a desert of buttes.

  python gen_america.py ../assets/america [--preview out.png]

Mask 3 here holds: g how dry the land is (red rock and sagebrush), b deep sand. Mask 2: a asphalt."""
import sys
import numpy as np
from scipy import ndimage as nd
import mapkit as K
from mapkit import N, HALF, fbm, ss, spline, sample, raster, tint, log

LAKE = (330.0, -300.0, 62.0)
#          x, z, radius along x, along z, height over the plain, share of the height that is scree
BUTTES = [(620, 1420, 105, 70, 175, .45), (770, 1440, 16, 15, 118, .72), (1180, 700, 120, 85, 190, .45), (1052, 726, 15, 17, 130, .72), (1560, 1010, 88, 120, 165, .48), (300, 1700, 150, 95, 150, .42), (1010, 1790, 60, 60, 185, .5), (1790, 1560, 70, 110, 205, .45), (90, 1240, 48, 60, 120, .55), (1700, 330, 170, 90, 130, .4),
          (3000, 2500, 330, 210, 330, .42), (3650, 3300, 190, 260, 360, .45), (2600, 3500, 260, 180, 300, .45), (4300, 2100, 420, 260, 340, .4), (3300, 1300, 260, 330, 290, .42), (5200, 3300, 500, 300, 380, .4), (1500, 3600, 240, 170, 280, .45), (300, 3100, 330, 230, 270, .42), (4700, 700, 520, 330, 330, .4), (2200, 5200, 420, 260, 330, .4), (3000, 180, 420, 200, 230, .35)]
ROAD = np.array([(-60, 560), (1840, 1930)], float)       # the straight road, aimed at the great buttes beyond the map
RIM = lambda X, Z: Z + 900 + 150 * np.sin(X / 260 + .8) + 70 * np.sin(X / 97) + 60 * fbm(X, Z, 210, 3, 420, False)   # < 0 on the high plateau in the north
coast = lambda Z: -1650 + 95 * np.sin(Z / 430 + 1.1) + 45 * np.sin(Z / 171)
dry = lambda X, Z: ss(-470, -250, X + 90 * fbm(X, Z, 330, 3, 430, False))


def macro(X, Z):
    wob = 90 * fbm(X, Z, 420, 4, 401, False); u = X - coast(Z) + .5 * wob; a = dry(X, Z)
    hills = 26 + 34 * ss(0, 130, u) + 75 * ss(-.1, .5, fbm(X, Z, 520, 4, 403, False)) * ss(120, 420, u); valley = np.exp(-((X + 1190 + 70 * np.sin(Z / 340)) / 105) ** 2); hills = hills * (1 - valley) + (46 + .012 * (Z + 400)) * valley      # the valley of the giants
    ridge = np.exp(-(np.abs(X + 610 + 60 * np.sin(Z / 500) + 130 * fbm(X, Z, 640, 3, 409, False) * ss(150, 520, np.abs(Z - 60))) / (215 + 70 * np.sin(Z / 370 + 2))) ** 1.7) * (330 + 260 * fbm(X, Z, 520, 4, 404, False)) * (1 - .32 * np.exp(-((Z - 120) / 170) ** 2)); west = np.maximum(hills, 0) + ridge
    plain = 118 + 10 * fbm(X, Z, 700, 3, 405, False) + 5 * fbm(X, Z, 180, 3, 406, False) + 30 * ss(-250, -520, X); east = np.maximum(plain, 20 + ridge) + 4.5 * np.sin((X * .81 + Z * .58) / 62) * ss(300, 700, Z)      # dips the straight road runs through
    h = west * (1 - a) + east * a; h = np.where(u < 40, h * ss(-4, 34, u) + np.maximum(u * .12, -46) * (1 - ss(-4, 34, u)), h)
    far = ss(2300, 6000, X) * (260 * ss(-.2, .5, fbm(X, Z, 2400, 4, 407, False)) + 500 * np.exp(-((X - 7200) / 1500) ** 2) * (1 + fbm(X, Z, 900, 5, 408, True)))
    return (h + far * a).astype(np.float32)


def steps(e, H, ledges, wob):
    """a cliff in beds: e metres in from its foot. Hard beds stand upright, soft ones lie back in between."""
    t = np.clip(e / ledges, 0, 1); n = 4.0; k = t * n; f = k - np.floor(k); return H * np.clip((np.floor(k) + ss(0, .42, f)) / n, 0, 1)


def rocks(h, X, Z):
    """the red rock country: the plateau with its broken edge, and the buttes"""
    a = dry(X, Z); r = -RIM(X, Z); fl = 9 * fbm(X, Z, 26, 3, 421, True); up = steps(r + fl, 170, 105, 0) + 16 * ss(60, 500, r) + 8 * fbm(X, Z, 260, 3, 422, False) * ss(40, 160, r); apron = 34 * ss(-150, 0, r); h = h + (up + apron) * a * ss(-60, 90, X + 260 + 220 * fbm(X, Z, 380, 3, 423, False))
    for x, z, rx, rz, H, scree in BUTTES:
        m = max(rx, rz); T = H * scree / .60; box = np.abs(X - x) < m * 1.6 + T + 20; box &= np.abs(Z - z) < m * 1.6 + T + 20
        if not box.any(): continue
        i, j = np.where(box.any(1))[0], np.where(box.any(0))[0]; w = np.s_[i[0]:i[-1] + 1, j[0]:j[-1] + 1]; Xc, Zc = X[w], Z[w]; dx, dz = (Xc - x) / rx, (Zc - z) / rz; d = (np.abs(dx) ** 2.7 + np.abs(dz) ** 2.7) ** (1 / 2.7); g = fbm(Xc, Zc, m * .55, 4, int(x) % 97 + 500, False) * m * .30 + (fbm(Xc, Zc, 21, 3, 501, True) - .5) * min(9, m * .12); e = (1 - d) * np.hypot(Xc - x, Zc - z) / np.maximum(d, .05) + g      # metres in from the wall
        gully = fbm(np.arctan2(Zc - z, Xc - x).astype(np.float32) * 260, (d * 20).astype(np.float32), 46, 3, 502, True); low = H * scree * np.clip(1 + e / T, 0, 1) ** 1.35 * (1 - .07 * gully * ss(0, -T * .5, e)); wall = (H * (1 - scree)) * (.80 * ss(0, 6.5, e) + .20 * ss(9, 14, e)) + 3.0 * fbm(Xc, Zc, 40, 3, 503, False) * ss(8, 20, e); h[w] = h[w] + np.where(e > 0, H * scree + wall, low)
    return h


def main(out, preview):
    far, h, flow, X, Z = K.land(macro, rocks, 700_000); X1, Z1 = K.grid(); a = dry(X1, Z1); lx, lz, lev = LAKE
    # ---- the river has sawn itself into the rock: a lake between walls, then a horseshoe
    h, lake = K.tarn(h, X1, Z1, lx, lz, lev, 190, 120, 14, .9); wall = lambda rd, rw: .5 + np.clip(rd - rw, 0, 9) * .16 + steps(rd - rw - 9, 100, 27, 0)
    rivers = [([(lx + 160, lz - 20), (620, -350), (780, -430), (905, -380), (900, -210), (925, -30), (1040, 95), (1205, 100), (1320, -20), (1350, -190), (1390, -350), (1530, -430), (1740, -390), (2044, -420)], lev, lev - 14, [13, 16, 17, 17, 17, 18], 5)]
    h, river, q, rd, rlev = K.carve(h, X1, Z1, rivers, lake, lev, wall); r_ = lake; k = ss(1.02, 1.12, r_) * ss(1.9, 1.35, r_) * (rd > 26); h = (h * (1 - k) + np.maximum(h, lev + 1 + steps((r_ - 1.12) * 130, 58, 34, 0)) * k).astype(np.float32); log('lake, canyon')
    # ---- the scenic road climbs through the pillars, from the foot of the red wall up to its rim
    t = np.linspace(0, 1, 90); rx = -40 + 1290 * t + 34 * np.sin(t * 31); rw_ = -150 + 262 * ss(.10, .97, t) + 30 * np.sin(t * 44) + 15 * np.sin(t * 71 + 1); f0 = lambda x, w: next(z for z in np.arange(-450.0, -1500, -1) if -RIM(np.array([[x]], np.float32), np.array([[z]], np.float32))[0, 0] > w)
    red = spline(np.c_[rx, [f0(x, w) for x, w in zip(rx, rw_)]], 1.0, smooth=60.0); s_ = np.linspace(0, 1, len(red)); ends = sample(nd.gaussian_filter(h, 8), red[[0, -1], 0], red[[0, -1], 1]); ry = ends[0] + (ends[1] - ends[0]) * (.12 * s_ + .88 * ss(.03, .97, s_)); h = K.cut(h, red, ry, 6.0, 2.6, 1.3, 40); log('red road', len(red), 'm, climbs', ends.round())
    # ---- the red amphitheatre: thousands of years of frost have cut the edge of the plateau into fins and pillars
    r = -RIM(X1, Z1); g = np.random.default_rng(4); base = h.copy(); n = 0; zone = (ss(-95, -60, r) * ss(66, 40, r) * ss(-150, -60, X1) * ss(1500, 1400, X1)); gz, gx = np.gradient(nd.gaussian_filter(r, 14))
    rfree, _v = raster(red, [np.zeros(len(red))], 20)
    for _ in range(7000):
        x, z = g.uniform(-160, 1500), g.uniform(-1240, -640); i, j = int(z + HALF), int(x + HALF)
        if g.random() > zone[i, j]: continue
        dx, dz = gx[i, j], gz[i, j]; l = max(np.hypot(dx, dz), 1e-3); dx, dz = dx / l, dz / l
        for t in range(int(g.integers(1, 5))):            # a row of pillars, the rest of a fin that ran out from the wall
            px, pz = x - dx * t * 8.5 + g.uniform(-1, 1), z - dz * t * 8.5 + g.uniform(-1, 1); i, j = int(pz + HALF), int(px + HALF); s = g.uniform(3.4, 6.4)
            if rfree[i, j] < s + 7: continue
            H = g.uniform(9, 27) * (1 - .12 * t) * zone[i, j] ** .5; b = int(s + 3); v = np.s_[i - b:i + b + 1, j - b:j + b + 1]; d = np.hypot(X1[v] - px, Z1[v] - pz) / s
            top = base[i, j] + H; h[v] = np.maximum(h[v], base[v] + (top - base[v]) * np.where(d < .55, 1 - .10 * d, ss(1.05, .50, d) * .945)); n += 1
    log('pillars', n)
    # ---- the dunes
    d_ = np.hypot((X1 - 1640) / 300, (Z1 - 610) / 190) + .3 * fbm(X1, Z1, 160, 3, 440, False); dune = ss(1.0, .55, d_); s_ = (X1 * .92 + Z1 * .38 + 26 * fbm(X1, Z1, 150, 2, 441, False)) / 58; f = s_ - np.floor(s_); h += (dune * (6 + 13 * (.5 + .5 * fbm(X1, Z1, 210, 2, 442, False))) * np.where(f < .72, ss(0, .72, f), ss(1.0, .72, f))).astype(np.float32)
    # ---- beach and sea cliffs
    cliffy = ss(560, 700, Z1) * 0 + 1 - ss(900, 1100, Z1); h = K.beaches(h, X1, Z1, cliffy); sd = K.W.coastline(h, 6.0)
    # ---- the coast road on its shelf over the surf, turning with every bay
    zs = np.arange(-1650, 760, 6.0); ys = 44 + 9 * np.sin(zs / 230) + 5 * np.sin(zs / 91); sf = nd.gaussian_filter(h, 7); xs = []
    for z, y in zip(zs, ys): row = sf[int(z) + HALF, :1100]; i = np.flatnonzero(row > min(y, 40)); xs.append(-HALF + (i[0] if len(i) else 380))
    xs = np.maximum(nd.gaussian_filter1d(nd.median_filter(np.array(xs, float), 7), 5.5), coast(zs) + 30); cl = spline(np.c_[xs, zs], 1.0); cy = nd.gaussian_filter1d(np.interp(cl[:, 1], zs, np.minimum(ys, nd.gaussian_filter1d(sample(sf, xs + 6, zs), 12) + 6)), 16); h = K.cut(h, cl, cy, 7.0, 2.0, 1.5, 58); log('coast road', len(cl), 'm')
    # ---- over the range: x and z change places, because this road runs from west to east
    sx = -HALF + 900 + int(np.argmax(nd.gaussian_filter(h, 12)[HALF + 120, 900:1800])); h, serp = K.over_the_pass(h, [((120., sx - 14.), -np.pi / 2, 78, (-420, 520), (sx, -1090)), ((120., sx + 14.), np.pi / 2, 150, (-330, 560), (sx, -225))], True); log('saddle at', sx)
    # ---- roads
    t = np.linspace(0, 1, 40)[:, None]; line = spline(ROAD[0] + (ROAD[1] - ROAD[0]) * t);
    P = dict(start=tuple(line[60]), highway=tuple(line[900]), valleyend=tuple(line[-50]), mittens=(905.0, 1395.0), thumb=(955.0, 905.0), dunes=(1450.0, 720.0), horseshoe=(1125.0, 205.0), lakeview=(60.0, -210.0), canyon=tuple(red[0]), arch=tuple(red[len(red) * 45 // 100]), rim=tuple(red[-1]), plateau=(1230.0, -1560.0), mesa=(420.0, -1420.0), overlook=(1760.0, -760.0), passeast=tuple(serp[0]), saddle=(float(sx), 120.0), passwest=tuple(serp[-1]),
             giants=(-1190 - 70 * np.sin(-420 / 340), -420.0), grove=(-1190 - 70 * np.sin(-1150 / 340), -1150.0), creek=(-1190 - 70 * np.sin(620 / 340), 620.0), coastnorth=tuple(cl[0]), bigsur=tuple(cl[len(cl) // 2]), coastsouth=tuple(cl[-1]), beach=(float(coast(1400.0)) + 60, 1400.0), wash=(330.0, 330.0), slickrock=(700.0, 420.0))
    water = 60 * (h < 1.6) + 120 * (lake < 1.2) + 160 * (q < 2.2); up = np.hypot(*np.gradient(nd.gaussian_filter(h, 2))); R = K.Roads(h, P, water, 40 * ss(.5, 1.1, up) + 1.5 * dune)
    zz = np.linspace(-1150, 620, 60); giants = spline(np.c_[-1190 - 70 * np.sin(zz / 340) + 34 * np.sin(zz / 83) + 17 * np.sin(zz / 37 + 1), zz]); P['grove'], P['creek'] = tuple(giants[0]), tuple(giants[-1]); P['giants'] = tuple(giants[len(giants) * 4 // 10])
    R.add('start', 'valleyend', 'straight', line, True); R.add('grove', 'creek', 'giants', giants, True); R.add('coastnorth', 'coastsouth', 'cliff', cl, True); R.add('passeast', 'passwest', 'serp', serp, True); R.add('canyon', 'rim', 'red', red, True)
    for a_, b_, kind in [('start', 'passeast', 'paved'), ('passwest', 'giants', 'paved'), ('coastnorth', 'grove', 'paved'), ('coastsouth', 'creek', 'paved'), ('start', 'lakeview', 'paved'), ('lakeview', 'canyon', 'paved'), ('overlook', 'canyon', 'paved'), ('rim', 'mesa', 'dirt'), ('mesa', 'plateau', 'dirt'), ('plateau', 'rim', 'dirt'),
                       ('rim', 'plateau', 'dirt'), ('highway', 'mittens', 'dirt'), ('mittens', 'valleyend', 'dirt'), ('highway', 'thumb', 'dirt'), ('thumb', 'dunes', 'sand'), ('thumb', 'horseshoe', 'sand'), ('horseshoe', 'slickrock', 'rocky'), ('slickrock', 'wash', 'rocky'), ('wash', 'start', 'sand'), ('dunes', 'valleyend', 'dirt'), ('creek', 'beach', 'dirt'), ('beach', 'coastsouth', 'dirt'), ('bigsur', 'giants', 'dirt'), ('creek', 'passwest', 'dirt')]: R.add(a_, b_, kind, paved=kind == 'paved')
    wet = np.clip(ss(50, 8, rd) * .5 + ss(.1, .5, fbm(X1, Z1, 240, 3, 55, False)) * .7 * (1 - a), 0, 1); wet *= 1 - .8 * a
    h, T = K.beds(h, X1, Z1, R, q, rlev, lake, wet, dict(straight=16, giants=26, paved=26, cliff=16, serp=9, red=10), ('serp', 'cliff', 'red')); td, trail, paved = T['td'], T['trail'], T['paved']

    # ---- masks
    gz, gx = np.gradient(nd.gaussian_filter(h, 1.2)); slope = np.hypot(gx, gz); sd = K.W.coastline(h, 5.0); under = h < np.maximum.reduce([np.where(q < 1.5, rlev, -99), np.where(lake < 1.25, lev, -99), np.zeros_like(h)]) + .06; clear = np.ones_like(h)
    for k_, r0 in (('start', 40), ('saddle', 26), ('bigsur', 30), ('beach', 40), ('coastnorth', 26), ('giants', 12)): clear *= ss(r0 * .55, r0, np.hypot(X1 - P[k_][0], Z1 - P[k_][1]))
    valley = np.exp(-((X1 + 1190 + 70 * np.sin(Z1 / 340)) / 210) ** 2); fn = fbm(X1, Z1, 420, 4, 51, False) + .35 * fbm(X1, Z1, 60, 3, 52, False); forest = np.maximum(ss(-.34, .0, fn), valley) * ss(1.2, .7, slope) * ss(6, 14, h) * ss(60, 150, sd) * (1 - a) * ss(330, 230, h) * clear * ss(3.4, 5.4, td)
    sand = np.clip(dune + T['sandy'] * a + .8 * ss(.25, .5, fbm(X1, Z1, 210, 3, 450, False)) * a * ss(.25, .10, slope) * ss(5, 16, td), 0, 1); peb = np.clip(np.maximum(ss(2.1, 1.25, q) * ss(6, 1.5, h - rlev), T['rocky']) + .6 * a * ss(.30, .5, slope) * ss(.95, .6, slope) * (1 - dune), 0, 1)
    O = K.Out(out, h, under); O.mask('mask', trail * (1 - T['rocky'] * .6) * (1 - T['sandy'] * .8), wet, forest, peb); O.mask('mask2', None, None, None, paved); O.mask('mask3', None, a, sand, None)

    # ---- plants: 0 giant redwood, 1 redwood, 2 young redwood, 3 juniper, 4 Joshua tree, 5 saguaro
    ij = lambda x, z: ((z + HALF).astype(int).clip(0, N - 1), (x + HALF).astype(int).clip(0, N - 1)); turn = lambda g, m: g.uniform(0, 6.283, m)
    x, z, y, g = O.place(8.6, forest * .72 * ss(5.5, 7.5, td), 1); u = g.random(len(x)); big = valley[ij(x, z)]; kind = np.where(u < .10 + .30 * big, 0, np.where(u < .62, 1, 2)); s = g.uniform(.78, 1.2, len(x))
    keep = np.ones(len(x), bool); L = giants[::13]; tn = np.gradient(L, axis=0); tn /= np.hypot(*tn.T)[:, None]; g2 = np.random.default_rng(12)      # the giants stand right beside the road
    gx_, gz_ = [], []
    for sgn in (-1, 1): o = g2.uniform(6.6, 9.5, len(L)) * sgn; e = g2.uniform(-4, 4, len(L)); gx_.append(L[:, 0] - tn[:, 1] * o + tn[:, 0] * e); gz_.append(L[:, 1] + tn[:, 0] * o + tn[:, 1] * e)
    gx_, gz_ = np.concatenate(gx_), np.concatenate(gz_); ok = sample(td, gx_, gz_) > 6.2; gx_, gz_ = gx_[ok], gz_[ok]; from scipy.spatial import cKDTree; keep = cKDTree(np.c_[gx_, gz_]).query(np.c_[x, z])[0] > 6.0
    x, z, y, s, kind = np.r_[x[keep], gx_], np.r_[z[keep], gz_], np.r_[y[keep], sample(h, gx_, gz_)], np.r_[s[keep], g2.uniform(.9, 1.22, len(gx_))], np.r_[kind[keep], (g2.random(len(gx_)) > .72).astype(int)]; O.save('trees', x, y - .3, z, s, turn(g, len(x)), kind, 6)
    desert = a * clear * ss(.42, .22, slope) * ss(7, 11, td) * (1 - dune) * (rd > 24) * ss(1.6, 2.0, lake); high = ss(190, 260, h); m1 = ss(.0, .3, fbm(X1, Z1, 300, 3, 460, False)); x2, z2, y2, g = O.place(17, desert * (.10 + .42 * m1 + .4 * high) + .10 * (1 - a) * (1 - forest) * ss(12, 20, h) * ss(60, 110, sd) * clear * ss(7, 9, td) * ss(.6, .4, slope), 2)
    i, j = ij(x2, z2); u = g.random(len(x2)); k2 = np.where(a[i, j] < .5, 2, np.where(h[i, j] > 215, 3, np.where(u < .30, 3, np.where((Z1[i, j] > 700) & (u < .62), 5, 4)))); s2 = g.uniform(.7, 1.25, len(x2)); O.save('lone', x2, y2 - .1, z2, s2, turn(g, len(x2)), k2, 6); O.boards((x, y, z, s, kind), (x2, y2, z2, s2, k2)); O.save('palms', *[np.zeros(0)] * 5, np.zeros(0, int), 3)
    pb = forest * .16 * ss(3.8, 6, td) + a * clear * (.34 + .35 * ss(-.2, .3, fbm(X1, Z1, 70, 3, 461, False))) * ss(.55, .3, slope) * ss(4.2, 6.5, td) * (1 - dune) * (rd > 20) * ss(1.3, 1.6, lake); x, z, y, g = O.place(5.4, pb, 3); O.save('bushes', x, y - .05, z, np.where(a[ij(x, z)] > .5, g.uniform(.45, 1.05, len(x)), g.uniform(.7, 1.5, len(x))), turn(g, len(x)), (a[ij(x, z)] < .5).astype(int), 2)
    x, z, y, g = O.place(2.1, forest * .72 * ss(3.4, 5.0, td), 4); O.save('ferns', x, y, z, g.uniform(.9, 2.3, len(x)), turn(g, len(x)), g.integers(0, 4, len(x)), 4)
    rk = (.012 + .16 * a * ss(.42, .60, slope) * ss(1.3, .8, slope) + .10 * a * ss(.2, .5, fbm(X1, Z1, 90, 3, 137, False)) + .22 * ss(1.0, 1.4, q) * ss(2.6, 1.7, q) + .10 * (1 - a) * ss(3, 1, h)) * np.where(T['is_']('rocky'), ss(6.5, 9, td), ss(5.0, 7.0, td)) * (1 - dune); x, z, y, g = O.place(8, rk, 5); s = np.clip(g.lognormal(-.35, .6, len(x)), .25, 3.4)
    xb, zb, yb, gb = O.place(2.2, np.where(paved > .1, 0, T['is_']('rocky') * ss(4.2, 2.5, td) * .30), 15); x, z, y, s = np.r_[x, xb], np.r_[z, zb], np.r_[y, yb], np.r_[s, gb.uniform(.10, .26, len(xb))]; O.save('rocks', x, y - .12 * s, z, s, turn(g, len(x)), g.integers(0, 8, len(x)), 8, .28)
    x, z, y, g = O.place(34, (1 - a) * ss(1.1, 1.5, nd.gaussian_filter(slope, 4)) * ss(16, 26, td) * .25, 6); O.cliffs(x, z, g); x, z, y, g = O.place(19, forest * .5 * ss(7, 10, td), 7); O.save('logs', x, y + .1, z, g.uniform(1.2, 2.6, len(x)), turn(g, len(x)), g.integers(0, 2, len(x)), 2)
    col = np.zeros((N, N, 3), np.float32); col[:] = (.42, .46, .24); col = tint(col, a, (.78, .47, .28)); col = tint(col, forest * .85, (.08, .22, .11)); col = tint(col, a * ss(.8, 1.4, slope), (.58, .24, .13)); col = tint(col, sand * .7, (.92, .62, .36)); col = tint(col, (1 - a) * ss(1.1, 1.6, slope), (.36, .35, .30)); col = tint(col, ss(4, 2, h), (.80, .74, .58)); col = tint(col, trail * .9, (.90, .72, .50)); col = tint(col, paved, (.22, .22, .25))
    C = red; at = len(red) * 45 // 100; f = C[at + 10] - C[at - 10]; f /= np.hypot(*f)
    O.finish(far, X, Z, river, q, rlev, lake, dict(x=lx, z=lz, level=lev, w=560, d=400), np.ones_like(h), R, P, arch=[float(C[at][0]), float(C[at][1]), float(f[0]), float(f[1])], poles=[[float(u), float(v)] for u, v in line[30:-30:45]]); O.picture(col, far, preview); log('saved')


if __name__ == '__main__':
    a = sys.argv[1:]; main(a[0], a[a.index('--preview') + 1] if '--preview' in a else None)
