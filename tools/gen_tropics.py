"""Generates the second map, a tropical island (Hawaii and Bali), in the same file formats as gen_world.py.

  python gen_tropics.py ../assets/tropics [--preview out.png]

Every kind of road is here: asphalt under palms, a shelf in a sea cliff, a stream bed, broken lava, red jungle earth, rice terraces and sand.
The sea is the border of the map. Mask 3 holds: r black lava ground, a rice paddies. Mask 2: b molten lava, a asphalt."""
import json, os, sys
import numpy as np
from scipy import ndimage as nd
import gen_world as W
from gen_world import N, HALF, FAR_N, FAR_CELL, VOLCANO, RIM_R, LOOKOUT, fbm, ss, erode, relax, spline, unknot, sample, raster, _astar, march, log

LAKE = (-250.0, 270.0, 92.0)
RIDGE = np.array([(-1560, -1000, 0), (-1330, -1010, 260), (-1100, -1040, 480), (-760, -1080, 560), (-400, -980, 420), (-120, -1000, 610), (160, -900, 520), (445, -880, 285), (760, -990, 450), (1080, -880, 230), (1400, -760, 0)], float)
TERR = (640.0, 640.0, 330.0)     # the rice terraces: centre and radius
AVENUE = (320.0, 1130.0, 1480.0) # the palm avenue: x from, x to, z


def macro(X, Z):
    wob = 300 * fbm(X, Z, 1000, 4, 301, False) + 60 * fbm(X, Z, 210, 3, 302, False)
    u = 1800 + wob - (np.abs(X) ** 2.6 + np.abs(Z) ** 2.6) ** (1 / 2.6)
    u = np.minimum(u, Z + 1445 + .35 * wob + 900 * ss(-560, 60, X) ** 2 + 600 * ss(-200, 200, X))               # sea cliffs in the north-west
    u = np.minimum(u, np.hypot(X - 1720, Z - 1330) - 360 + .4 * wob)                 # a round lagoon in the south-east
    h = .045 * u + 62 * ss(230, 1000, u) + 70 * fbm(X, Z, 520, 4, 303, False) * ss(150, 600, u)
    zr = np.interp(X, RIDGE[:, 0], RIDGE[:, 1]) + 45 * fbm(X, Z * 0, 260, 3, 304, False); H = np.interp(X, RIDGE[:, 0], RIDGE[:, 2]) * (1 + .25 * fbm(X, Z * 0, 170, 3, 305, False)); s = Z - zr
    north = np.clip(1 + s / 440, 0, 1) ** 1.25; south = np.clip(1 - s / 1050, 0, 1) ** 2.1; p = np.where(s < 0, north, south)
    WX = X + 90 * fbm(X, Z, 420, 3, 307, False); pleat = .7 * fbm(WX, Z * .22, 120, 4, 306, True) + .3 * fbm(WX, Z * .3, 330, 3, 308, True) - .5; r = H * p - 105 * pleat * p * (1 - p) * 4 * np.where(s < 0, 1.0, .75) * ss(60, 220, H)
    h = np.where(u > -60, 14 * np.logaddexp(np.clip(h / 14, -50, 50), np.clip(r / 14, -50, 50)) - 14 * np.log(2) * np.exp(-np.maximum(h, r) / 60), h)
    h = np.where(u < 40, h * ss(-6, 40, u) + np.maximum(u * .13, -46) * (1 - ss(-6, 40, u)), h)
    # the neighbours on the horizon
    for x, z, R, top, sd in ((5600, -3900, 3300, 1750, 320), (-6300, 900, 2300, 1050, 330), (3300, 6500, 2100, 760, 340), (-3900, -6300, 1900, 620, 350)):
        d = np.hypot(X - x + 500 * fbm(X, Z, 2600, 3, sd + 2, False), (Z - z) * 1.25 + 500 * fbm(X, Z, 2600, 3, sd + 3, False)) * (1 + .22 * fbm(X, Z, 1700, 4, sd, False)); a = np.arctan2(Z - z, X - x); t = np.clip(1 - d / R, 0, 1)
        g = fbm((a * 1500).astype(np.float32), (d * .25).astype(np.float32), 190, 4, sd + 1, True); h = np.maximum(h, np.where(d < R * 1.15, top * t ** 2.1 - 260 * (g - .4) * t * (1 - t) * 2.2 * top / 1700 + 40 * t - 46 * ss(1.0, 1.15, d / R), -46))
    return h.astype(np.float32)


def mountain_road(h, start, head, y_end, seed, xr, z_end, grade=.10):
    """follows a slope downhill at a steady grade: round the spurs and into the gullies, turning back after legs of very different length.
    When it comes too close to an earlier leg it goes back a few hairpins and tries another way."""
    g = np.random.default_rng(seed); z0, x0 = -1800, -300; f = nd.gaussian_filter(h[z0 + HALF:-300 + HALF, x0 + HALF:1300 + HALF], 11); gz, gx = np.gradient(f); s2 = 2.0
    def S(a, p): return float(a[min(max(int(p[1] - z0), 0), 1499), min(max(int(p[0] - x0), 0), 1599)])
    p = np.array(start, float); y = S(f, p) - 4; P, Y, hair = [p.copy()], [y], []; a, side, leg, run, turn, n0, rad = head, 1 if g.random() < .5 else -1, g.uniform(60, 160), 0., False, 0, 15.; low = -8.0; back = []; tries = 0; best = None
    while len(P) < 2600:
        dx, dz = S(gx, p), S(gz, p); sl = max(np.hypot(dx, dz), .08); down = np.arctan2(-dz, -dx); yn = S(f, p); off = np.arccos(np.clip((grade + .005 * (yn - y)) / sl, -.8, .95)); e = (down + side * off - a + np.pi) % (2 * np.pi) - np.pi; gr = grade
        if turn:                                          # a hairpin through the downhill side, each with its own radius
            a += side * s2 / rad; gr = grade * .6; n0 += 1
            if abs(e) < .12 or n0 > rad * 1.9: turn = False; run = 0; leg = float(np.clip(g.lognormal(4.35, .75), 30, 430))
        else:
            a += np.clip(e, -s2 / 18, s2 / 18); run += s2; ahead = np.cos(a) * 55
            # it turns only when back near the ground, as every hairpin lifts it off again
            if (run > leg and yn - y > low) or (run > 36 and not xr[0] < p[0] + ahead < xr[1] and ahead * (p[0] - sum(xr) / 2) > 0): back.append((len(P), p.copy(), y, a, side, len(hair))); turn = True; n0 = 0; rad = max(g.uniform(13, 23) * min(.6 / sl, 1.0), 10.5); low = g.uniform(-26, 2); side = -side; hair.append(len(P))
        p = p + np.array([np.cos(a), np.sin(a)]) * s2; y -= gr * s2; P.append(p.copy()); Y.append(y); old = np.array(P[:-32]) if len(P) > 40 else None
        if (old is not None and (np.hypot(*(old - p).T) < 12 + .6 * np.abs(np.array(Y[:-32]) - y)).any()) or abs(yn - y) > 42 or not xr[0] - 45 < p[0] < xr[1] + 45:
            tries += 1
            if tries > 900 or not back: break
            for _ in range(min(int(g.integers(1, 4)), len(back))): n, p, y, a, side, k = back.pop()
            p = p.copy(); P, Y, hair = P[:n], Y[:n], hair[:k]; turn = False; run = 0; leg = float(g.uniform(8, 200)); continue
        if y <= y_end or (p[1] < z_end if head < 0 else p[1] > z_end): best = 1; break
    return np.array(P), np.array(Y), hair, tries, best


def main(out, preview):
    os.makedirs(out, exist_ok=True); ax = ((np.arange(FAR_N) - FAR_N / 2) * FAR_CELL).astype(np.float32); X, Z = np.meshgrid(ax, ax)
    far = macro(X, Z); dry = np.where(far > 2.5, np.minimum(far, 2.5), -99).astype(np.float32); erode(far, 500_000, 5, FAR_CELL); far = np.maximum(far, dry); far = nd.gaussian_filter(relax(far, FAR_CELL, 1.45, 40), .5).astype(np.float32); log('macro', far.min(), far.max())
    ax2 = np.arange(N // 2) * 2.0 - HALF; X2, Z2 = np.meshgrid(ax2, ax2); at8 = lambda o: nd.map_coordinates(far, [(Z2 + 8192) / 8, (X2 + 8192) / 8], order=o).astype(np.float32)
    h2 = at8(3); steep = ss(.3, .9, np.hypot(*np.gradient(nd.gaussian_filter(h2, 3), 2.0))); land = ss(1, 12, h2)
    h2 += (fbm(X2, Z2, 90, 5, 41, False) * (2.0 + 7 * steep) + fbm(X2, Z2 * .35, 34, 4, 47, True) * 15 * steep) * land
    dry = np.where(h2 > 2.4, 2.2, -99).astype(np.float32); flow = erode(h2, 1_300_000, 2, 2.0); np.maximum(h2, dry, out=h2); edge = ss(0, 120, HALF - np.maximum(np.abs(X2), np.abs(Z2))); h2 = nd.gaussian_filter(at8(1) * (1 - edge) + h2 * edge, .7)
    ax1 = (np.arange(N) - float(HALF)).astype(np.float32); X1, Z1 = np.meshgrid(ax1, ax1); h = nd.gaussian_filter(nd.zoom(h2, 2, order=1, mode='nearest', grid_mode=True).astype(np.float32), 1.0); del X2, Z2, h2, steep, land; log('fine', h.min(), h.max())
    lx, lz, lev = LAKE
    # ---- a wall of rock with the waterfall, north of the lake
    FX = lx - 130; f0 = lz - 330; face = f0 + 9 * np.sin(X1 / 29) + 5 * np.sin(X1 / 11 + 1) + 80 * np.clip((X1 - FX) / 300, -1, 1) ** 2; de = face - Z1; side = ss(300, 170, np.abs(X1 - FX))
    k = ss(-150, -20, de) * ss(60, 0, de) * side * .8; h = h * (1 - k) + (lev + 6 + 4 * fbm(X1, Z1, 60, 3, 73, False)) * k
    k = ss(0, 6.5, de) * ss(420, 200, de) * side; h = (h * (1 - k) + np.maximum(lev + 58 + np.clip(de, 0, 600) * .06 + 6 * fbm(X1, Z1, 110, 4, 71, False), h) * k).astype(np.float32)
    # ---- lake with a temple islet
    r = (np.hypot((X1 - lx) / 235, (Z1 - lz) / 175) + .20 * fbm(X1, Z1, 150, 3, 60, False)).astype(np.float32); k = ss(1.7, 1.0, r); h = h * (1 - k) + (lev + 1.2 + np.clip(h - lev, 0, 40) * .25) * k
    h = np.where(r < 1.08, np.minimum(h, lev - 11 * ss(1.0, .35, r) + (r > 1) * (r - 1) * 14), h).astype(np.float32); lake = r
    j = np.flatnonzero(lake[HALF + int(lz):, HALF + int(lx) + 60] > 1.0)[0]; shore = (lx + 60, lz + float(j)); temple = (shore[0] + 14, shore[1] - 34); d = np.hypot(X1 - temple[0], Z1 - temple[1]); k = ss(15, 10, d); h = (h * (1 - k) + (lev + .75) * k).astype(np.float32)
    # ---- beaches, except under the cliffs
    sd = W.coastline(h, 22.0); cliffy = ss(-380, -620, X1) * ss(-1050, -1200, Z1)
    beach = np.where(sd > 0, .05 * sd + 1.2 * ss(26, 52, sd) + .4 * fbm(X1, Z1, 38, 3, 105, False) * ss(28, 60, sd), np.maximum(.045 * sd, -2.6) + np.minimum((sd + 80) * .22, 0) + .25 * fbm(X1, Z1, 45, 2, 106, False) * ss(-8, -40, sd))
    k = ss(88, 50, sd) * (1 - cliffy) * ss(-330, -230, sd); h = (h * (1 - k) + beach * k).astype(np.float32); log('wall, lake, beaches')
    # ---- the volcano pours into the sea
    h, hot, ash = W.volcano(h, X1, Z1); h = np.where(h > -40, h, -40); lavaf = ss(.0, .3, fbm(X1, Z1, 420, 3, 77, False) + .35 + .2 * fbm(X1, Z1, 80, 3, 78, False)) * ss(560, 380, np.hypot(X1 + 1230, (Z1 - 640) * .8)) * ss(2, 8, h)
    ash = np.maximum(ash, lavaf); h += lavaf * (2.4 * (1 - np.abs(fbm(X1, Z1, 17, 3, 79, False)) * 2.6) + .7 * fbm(X1, Z1, 4.5, 2, 80, False) - 1.0)
    # ---- rivers: lake to the sea; a wide shallow stream that is a road; the waterfall
    face1 = float(face[HALF + int(f0), HALF + int(FX)]); river = []
    dn = [(lx + 200, lz + 60), (180, 420), (380, 470), (620, 430), (860, 520), (1090, 480), (1330, 560), (1560, 520), (1840, 560)]; stream = [(560, -560), (700, -470), (820, -330), (980, -260), (1130, -150), (1290, -170), (1450, -60), (1620, -90), (1860, -40)]
    top = [(FX - 60, f0 - 300), (FX - 25, f0 - 190), (FX - 6, f0 - 90), (FX, face1 - 1)]; low = [(FX, face1 + 9), (FX + 10, f0 + 60), (FX + 25, f0 + 110), (FX + 40, lz - 130)]
    for name, pts, start, end in (('main', dn, lev, -.4), ('stream', stream, None, -.4), ('top', top, None, None), ('low', low, None, lev)):
        L = spline(pts); t = np.linspace(0, 1, len(L)); s = t * len(L); amp = 14 if name in ('main', 'stream') else 5; L = spline((L + np.stack([amp * np.sin(s / 43), amp * np.sin(s / 57 + 1)], 1) * (np.sin(np.pi * t) ** .5)[:, None])[::12])
        g = nd.minimum_filter1d(sample(nd.gaussian_filter(h, 6), L[:, 0], L[:, 1]), 60) - 1.4; g = g if start is None else np.r_[start, g[1:]]
        lv = np.minimum.accumulate(g); e = float(g.min()) if end is None else end; lv = nd.gaussian_filter1d(np.maximum(lv, e), 14, mode='nearest'); a = np.linspace(0, 1, len(lv)); f = ss(.93, 1, a); lv = lv * (1 - f) + e * f
        if start is not None: f = ss(.06, 0, a); lv = lv * (1 - f) + start * f
        lv = np.minimum.accumulate(lv); w = dict(main=np.interp(a, [0, .85, 1], [6, 9, 20]), stream=np.interp(a, [0, .1, .9, 1], [3.5, 5.5, 7, 16])).get(name, np.full(len(a), 3.2)); river.append((L, lv, w))
    rd = np.full((N, N), 1e9, np.float32); rlev = np.zeros((N, N), np.float32); rw = np.ones((N, N), np.float32); shallow = np.zeros((N, N), np.float32)
    for i, (L, lv, w) in enumerate(river): D, V = raster(L, [lv, w], 75); m = D < rd; rd[m] = D[m]; rlev[m] = V[0][m]; rw[m] = V[1][m]; shallow[m] = i == 1
    q = rd / np.maximum(rw, 1); bank = rlev + .5 + np.clip(rd - rw, 0, 80) * .20 + np.clip(rd - rw - 10, 0, 80) ** 1.5 * .09; f = ss(75, 45, rd); h = h * (1 - f) + np.minimum(h, bank) * f
    cob = np.maximum(0, fbm(X1, Z1, 2.6, 2, 81, False)) * .55; bed = rlev - np.where(shallow > 0, .42 - cob * .6, 1.15 * (1 - np.clip(q, 0, 1.3) ** 2 * .9)) + .12 * fbm(X1, Z1, 5, 3, 82, False); f = ss(1.45, .95, q); h = (h * (1 - f) + np.where(lake < .95, h, bed) * f).astype(np.float32); log('volcano, rivers')
    # ---- rice terraces: level steps along the contours, each with a low rim
    tx, tz, tr = TERR; d = np.hypot(X1 - tx, (Z1 - tz) * 1.15) + 60 * fbm(X1, Z1, 130, 3, 201, False); k = ss(tr, tr - 70, d) * ss(1.8, 4.2, q) * ss(6, 14, h); sm = nd.gaussian_filter(h, 16) + 12 * fbm(X1, Z1, 210, 2, 202, False); st = 1.55; b = sm / st; fr = b - np.floor(b)
    rice = k * ss(.03, .10, fr) * ss(.80, .72, fr); h = (h * (1 - k) + (np.floor(b) * st + st * ss(.80, .97, fr) + .16 * np.exp(-((fr - .76) / .035) ** 2)) * k).astype(np.float32); terr = k; del sm, b, fr, bank, bed, cob
    # ---- level ground for the avenue and the temple shore
    k = ss(70, 14, np.abs(Z1 - AVENUE[2])) * ss(-90, 0, np.minimum(X1 - AVENUE[0] + 60, AVENUE[1] + 60 - X1)); h = (h * (1 - k) + (np.clip(nd.gaussian_filter(h, 70), 7, 16)) * k).astype(np.float32)
    # ---- the cliff road follows the contour above the surf
    soft = nd.gaussian_filter(h, 7); xs = np.arange(-1500, -330, 6.0); ys = 58 + 16 * np.sin(xs / 210) + 8 * np.sin(xs / 83); zs = []
    for x, y in zip(xs, ys): col = soft[HALF - 1500:HALF - 900, int(x) + HALF]; i = np.flatnonzero(col > y); zs.append(-1500 + (i[0] if len(i) else 300))
    zs = nd.gaussian_filter1d(nd.median_filter(np.array(zs, float), 5), 4.5); cl = spline(np.c_[xs, zs], 1.0); cy = nd.gaussian_filter1d(np.interp(cl[:, 0], xs, ys), 12); D, V = raster(cl, [cy], 60); near = D < 59
    shelf = np.where(h > V[0], np.minimum(h, V[0] + np.maximum(D - 7.5, 0) * 2.1), np.maximum(h, V[0] - np.maximum(D - 7.5, 0) * 1.7)); h = np.where(near, shelf, h).astype(np.float32); log('cliff road', len(cl), 'm')
    # ---- the pass: hairpins on stone walls up the south face and down the north face of the ridge
    legs = []
    for start, head, y_end, xr, z_end in (((445, -896), -np.pi / 2, 38, (210, 760), -1480), ((445, -864), np.pi / 2, 180, (180, 520), -600)):
        P_, Y_, hair, tries, ok = max((mountain_road(h, start, head, y_end, seed, xr, z_end) for seed in range(60)), key=lambda q: (len(q[2]) if len(q[2]) < 14 else 0) if q[4] else -1); assert ok, 'no way over the pass'
        legs.append((P_, Y_)); log('  pass', len(P_) * 2, 'm', len(hair), 'hairpins')
    serp = spline(np.concatenate([legs[1][0][::-1], legs[0][0]])[::3], 1.0, smooth=300.0); q_ = np.r_[0, np.cumsum(np.hypot(*np.diff(np.concatenate([legs[1][0][::-1], legs[0][0]]), axis=0).T))]; y_ = np.r_[legs[1][1][::-1], legs[0][1]]
    s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(serp, axis=0).T))]; sy = nd.gaussian_filter1d(np.interp(s_ * q_[-1] / s_[-1], q_, y_), 14, mode='nearest'); y0, py, y1 = sy[0], sy.max(), sy[-1]; D, V = raster(serp, [sy], 44); near = D < 43; d_ = np.maximum(D - 5.6, 0)
    # the wall itself is a mesh (scripts/island.gd); the ground drops behind its face
    fill = V[0] - np.minimum(np.maximum(D - 4.8, 0) * 7, 6.5 + d_ * .95); cut = V[0] + d_ * 1.9 + np.maximum(D - 8, 0) * .4; ed = ss(43, 30, D); h = np.where(near, h * (1 - ed) + np.clip(h, np.minimum(fill, cut), cut) * ed, h).astype(np.float32); log('pass', len(serp), 'm, from', round(y0), 'over', round(py), 'to', round(y1), 'steepest', round(float(np.abs(np.diff(sy)).max()), 2))

    # ---- roads
    foot = (VOLCANO[0] + 455, VOLCANO[1] - 165); soft = nd.gaussian_filter(h, 9); c_ = np.radians(LOOKOUT['angle'] - 3); up = None
    top = (VOLCANO[0] + 81 * np.cos(c_), VOLCANO[1] + 81 * np.sin(c_)); rim = float(sample(soft, [top[0]], [top[1]])[0]); best = 9.0
    for grade in np.arange(.140, .222, .003):            # of many spirals take the one that arrives beside the lookout with the least left to climb
        L = march(soft, foot, grade, lambda p, y: np.hypot(*(p - VOLCANO)) < RIM_R + 7, left=1); a_ = np.degrees(np.arctan2(L[:, 1] - VOLCANO[1], L[:, 0] - VOLCANO[0])); dv = np.hypot(*(L - VOLCANO).T); e_ = np.flatnonzero((dv < 170) & (a_ < LOOKOUT['angle'] + LOOKOUT['half'] + 25) & (a_ > 60)); e_ = e_[e_ > 60]
        if not len(e_): continue
        k = np.abs(rim - sample(soft, L[e_ - 25, 0], L[e_ - 25, 1])) / np.hypot(L[e_ - 25, 0] - top[0], L[e_ - 25, 1] - top[1]).clip(20); i = int(np.argmin(k))
        if k[i] < best: best = k[i]; e = e_[i]; up = np.concatenate([L[:e - 25], spline(np.array([L[e - 25], L[e - 13], [VOLCANO[0] + 87 * np.cos(c_ + .16), VOLCANO[1] + 87 * np.sin(c_ + .16)], top]))]); how = (round(float(grade), 3), round(float(best), 2))
    log('  spiral: grade, last climb', how, len(up), 'm')
    C = 8; cs = np.s_[C // 2::C, C // 2::C]; hc = nd.uniform_filter(h, C)[cs].astype(np.float64); n = hc.shape[0]; to = lambda p: (int((p[1] + HALF) / C), int((p[0] + HALF) / C)); grad = np.hypot(*np.gradient(nd.gaussian_filter(hc, 1), C))
    cost = 1 + 14 * ss(.2, .6, grad) + 45 * ss(.45, .9, grad) + 60 * (hc < 1.6) + 90 * (lake[cs] < 1.16) + 80 * (hot[cs] > .05) + 9 * (rd[cs] < 16) + 1.5 * (rd[cs] < 40) + 3 * ash[cs]; sd = W.coastline(h, 6.0)
    def shore_pt(x, z, dx, dz, dist):              # walk inland from the sea until dist metres from the water
        t = np.arange(0, 1500); v = sample(sd, x + dx * t, z + dz * t); i = np.flatnonzero(v > dist)[0]; return float(x + dx * i), float(z + dz * i)
    S = river[1][0]; hi = np.flatnonzero(np.arange(len(S)) > 90)[0]; lo = len(S) - 150
    P = {'start': (AVENUE[0] - 40, AVENUE[2]), 'avenue': ((AVENUE[0] + AVENUE[1]) / 2, AVENUE[2]), 'avend': (AVENUE[1], AVENUE[2]), 'lagoon': shore_pt(1720, 1330, -.8, -.6, 26), 'terraces': (tx - 60, tz + 40), 'surf': shore_pt(2040, 860, -1, 0, 40),
         'temple': (shore[0] + 6, shore[1] + 20), 'splitgate': (170.0, 930.0), 'falls': (FX + 48, face1 + 62), 'streamhi': tuple(S[hi]), 'streamlo': tuple(S[lo]), 'jungle': (90.0, -330.0), 'saddle': (445.0, -880.0), 'serps': tuple(serp[0]), 'serpn': tuple(serp[-1]), 'pali': (130.0, -1500.0), 'northbeach': shore_pt(700, -2040, 0, 1, 40),
         'cliffeast': tuple(cl[-1]), 'cliffroad': tuple(cl[len(cl) // 2]), 'cliffwest': tuple(cl[0]), 'westbay': shore_pt(-2040, -350, 1, 0, 42), 'lavafield': (-1190.0, 560.0), 'volcfoot': foot, 'volcano': tuple(up[-1]), 'blacksand': shore_pt(-560, 2040, 0, -1, 44), 'banyan': (-760.0, 720.0), 'southbeach': shore_pt(120, 2040, 0, -1, 44)}
    links = [('streamhi', 'streamlo', 'stream'), ('cliffeast', 'cliffwest', 'cliff'), ('start', 'avend', 'avenue'), ('avend', 'lagoon', 'paved'), ('lagoon', 'surf', 'sand'), ('surf', 'streamlo', 'dirt'), ('surf', 'terraces', 'dirt'), ('terraces', 'splitgate', 'dirt'), ('splitgate', 'start', 'paved'), ('splitgate', 'temple', 'paved'),
             ('temple', 'banyan', 'dirt'), ('temple', 'falls', 'dirt'), ('falls', 'jungle', 'dirt'), ('jungle', 'streamhi', 'dirt'), ('streamhi', 'serps', 'dirt'), ('jungle', 'serps', 'dirt'), ('serps', 'serpn', 'serp'), ('serpn', 'pali', 'dirt'), ('serpn', 'northbeach', 'dirt'), ('pali', 'northbeach', 'dirt'), ('northbeach', 'streamlo', 'dirt'), ('pali', 'cliffeast', 'dirt'), ('cliffwest', 'westbay', 'dirt'),
             ('westbay', 'lavafield', 'rocky'), ('lavafield', 'volcfoot', 'rocky'), ('lavafield', 'banyan', 'rocky'), ('banyan', 'volcfoot', 'dirt'), ('volcfoot', 'volcano', 'up'), ('volcfoot', 'blacksand', 'dirt'), ('blacksand', 'southbeach', 'sand'), ('southbeach', 'start', 'dirt'), ('banyan', 'splitgate', 'dirt')]
    sandc = cost + 6 * ss(14, 40, np.abs(sd[cs] - 34)); trails, kinds, roads = [], [], []
    for a, b, kind in links:
        if kind == 'stream': L = S[hi:lo + 1].copy()
        elif kind == 'cliff': L = cl[::-1].copy()
        elif kind == 'up': L = up
        elif kind == 'serp': L = serp.copy()
        elif kind == 'avenue': L = np.stack([np.arange(P[a][0], P[b][0]), np.full(int(P[b][0] - P[a][0]), AVENUE[2])], 1)
        else:
            ids = _astar(sandc if kind == 'sand' else cost, hc, to(P[a]), to(P[b]), float(C), 260.0); p = np.stack([(ids % n) * C + C / 2 - HALF, (ids // n) * C + C / 2 - HALF], 1); p[0], p[-1] = P[a], P[b]; p = unknot(p)
            if len(p) < 6: p = np.array([np.array(P[a]) + (np.array(P[b]) - P[a]) * t for t in np.linspace(0, 1, 8)])
            L = spline(p, 1.0, smooth=len(p) * (40.0 if kind == 'paved' else 9.0))
        L = L[np.r_[True, np.hypot(*np.diff(L, axis=0).T) > .2]]; trails.append(L); kinds.append(kind)
        if kind in ('avenue', 'paved', 'serp'): roads.append(L)
        for x, z in L[::4]: i, j = np.clip(to((x, z)), 0, n - 1); cost[i, j] *= .72; sandc[i, j] *= .72
    log('trails', len(trails), sum(map(len, trails)), 'm', {k: int(sum(len(L) for L, c in zip(trails, kinds) if c == k)) for k in dict.fromkeys(kinds)})
    td = np.full((N, N), 1e9, np.float32); th = np.zeros((N, N), np.float32); ts = np.zeros((N, N), np.float32); ex = np.zeros((N, N), np.float32); tk = np.zeros((N, N), np.float32); W.lookout(h); hs = nd.gaussian_filter(h, 3)
    for L, kind in zip(trails, kinds):
        y = nd.gaussian_filter1d(sample(hs, L[:, 0], L[:, 1]), 26 if kind in ('avenue', 'paved') else 9 if kind == 'serp' else 11, mode='nearest'); wet_ = sample(q, L[:, 0], L[:, 1]) < 1.7; near = ss(16, 6, sample(td, L[:, 0], L[:, 1])); y = y * (1 - near) + sample(th, L[:, 0], L[:, 1]) * near
        g = .10 if kind == 'avenue' else .25; a, b = y.copy(), y.copy()
        for k in range(1, len(y)): a[k] = min(a[k], a[k - 1] + g); b[k] = max(b[k], b[k - 1] - g)
        for k in range(len(y) - 2, -1, -1): a[k] = min(a[k], a[k + 1] + g); b[k] = max(b[k], b[k + 1] - g)
        y = np.where(wet_, sample(rlev, L[:, 0], L[:, 1]) - .3, (a + b) / 2)
        for k in range(1, len(y)): y[k] = min(y[k], y[k - 1] + .27)
        for k in range(len(y) - 2, -1, -1): y[k] = min(y[k], y[k + 1] + .27)
        y = np.maximum(nd.gaussian_filter1d(y, 4, mode='nearest'), 1.1); e = np.pad(L, ((9, 9), (0, 0)), mode='edge'); a, b = e[9:-9] - e[:-18], e[18:] - e[9:-9]; bend = np.abs(np.arctan2(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0], (a * b).sum(1)))
        D, V = raster(L, [y, np.arange(len(L)), nd.gaussian_filter1d(nd.maximum_filter1d(3.2 * ss(.35, 1.0, bend), 15), 5) + dict(cliff=1.4, stream=1.0).get(kind, 0)], 14); both = (D < 14) & (td < 14); ww, wo = ss(14, 0, D), ss(14, 0, td)
        th = np.where(both, (V[0] * ww + th * wo) / np.maximum(ww + wo, 1e-3), np.where(D < 14, V[0], th)); m = D < td; ts[m] = V[1][m]; ex[m] = V[2][m]; tk[m] = dict(rocky=1, stream=2, sand=3, cliff=4, serp=5).get(kind, 0); td = np.minimum(td, D)
    pd, pv = raster(np.concatenate(roads), [np.concatenate([nd.gaussian_filter1d(sample(th, R[:, 0], R[:, 1]), 18, mode='nearest') for R in roads])], 14); k = ss(11, 4.5, pd); th = th * (1 - k) + pv[0] * k; paved = ss(4.6, 3.6, pd); ex = np.maximum(ex, 2.6 * ss(12, 6, pd))
    f = np.where(tk == 5, ss(5.6, 4.4, td), ss(8.5, 2.4, td - ex)); ford = ss(1.7, 1.0, q) * (lake > 1); h = h * (1 - f) + (th * (1 - ford) + np.maximum(rlev - .38, h) * ford) * f
    width = 2.5 + .7 * fbm(X1, Z1, 60, 2, 33, False) + (tk == 4) * .8; trail = ss(1.35, .75, td / width); rocky = nd.gaussian_filter(((tk == 1) & (td < 9)).astype(np.float32), 2) * trail; sandy = ((tk == 3) & (td < 9)) * trail
    wet = np.clip(ss(50, 8, rd) * .8 + ss(1.5, 1.05, lake) * .7 + ss(.15, .55, fbm(X1, Z1, 240, 3, 55, False)) * .8, 0, 1) * (1 - ash * .9) * ss(16, 40, sd); wet = np.maximum(wet, rice * .75); ruts = np.exp(-((td - .85) / .24) ** 2); bumps = fbm(X1, Z1, 7, 3, 35, False); loose = trail * (1 - paved) * (1 - ford)
    h -= loose * (1 - rocky) * (ruts * (.04 + .17 * wet) + bumps * (.05 + .12 * wet)); h += loose * (1 - rocky) * ss(.25, .5, fbm(X1, Z1, 300, 2, 36, False)) * .14 * np.sin(ts * .75) * np.where(np.sin(ts * .19) > 0, 1, .4)
    # the stony track: ledges and half-buried blocks the suspension has to climb over
    blocks = np.maximum(fbm(X1, Z1, 3.4, 2, 210, False) - .02, 0) * 1.15 + np.floor(fbm(X1, Z1, 13, 2, 211, False) * 7) * .055; h = (h + rocky * (1 - paved) * np.clip(blocks * .62, -.14, .24)).astype(np.float32)
    w_, out_ = W.lookout(h)
    for _ in range(14):
        bad = np.concatenate([L[::4][:-1][np.abs(np.diff(sample(h, L[::4, 0], L[::4, 1]))) / 4 > .38] for L in trails])
        if not len(bad): break
        D, _v = raster(bad, [np.zeros(len(bad))], 26); k = ss(25, 8, D); h = (h * (1 - k) + nd.gaussian_filter(h, 7) * k).astype(np.float32)
    log('steps left', len(bad)); td[w_] = np.minimum(td[w_], out_); hot *= ss(6, 9, td); rice *= ss(5.0, 6.5, td)
    for i, L in enumerate(roads): L = L[::2]; np.concatenate([L, nd.gaussian_filter1d(sample(nd.gaussian_filter(h, 1), L[:, 0], L[:, 1]), 2)[:, None]], 1).astype('<f4').tofile(f'{out}/road{i}.bin')
    np.concatenate([serp[::2], nd.gaussian_filter1d(sample(h, serp[::2, 0], serp[::2, 1]), 2)[:, None]], 1).astype('<f4').tofile(f'{out}/wall0.bin')
    del th, ts, ex, ruts, bumps, hs, D, V, blocks, loose

    # ---- masks
    gz, gx = np.gradient(nd.gaussian_filter(h, 1.2)); slope = np.hypot(gx, gz); fl = nd.zoom(nd.gaussian_filter(np.log1p(flow), 1.0), 2, order=1, mode='nearest', grid_mode=True); sd = W.coastline(h, 5.0)
    water = np.maximum.reduce([np.where(q < 1.5, rlev, -99), np.where(lake < 1.25, lev, -99), np.zeros_like(h)]); under = h < water + .06; fn = fbm(X1, Z1, 420, 4, 51, False) + .35 * fbm(X1, Z1, 60, 3, 52, False)
    wild = (1 - ash) * (1 - ss(.02, .3, terr)) * np.maximum(ss(42, 80, np.abs(Z1 - AVENUE[2])), ss(440, 520, np.abs(X1 - 725))); clear = np.ones_like(h)
    for k_, r_ in (('start', 55), ('temple', 45), ('splitgate', 34), ('falls', 34), ('saddle', 24), ('pali', 120)): clear *= ss(r_ * .55, r_, np.hypot(X1 - P[k_][0], Z1 - P[k_][1]))
    forest = ss(-.30, .02, fn) * ss(1.25, .75, slope) * ss(6, 14, h) * ss(45, 95, sd) * wild; forest *= clear * ss(3.2, 6.5, td) * (1 - ss(1.25, 1.1, lake)) * ss(1.5, 2.3, q)
    pebble = np.maximum(ss(2.1, 1.25, q) * ss(6, 1.5, h - rlev), np.maximum(ss(1.2, 1.08, lake), rocky)); mask = np.stack([trail * (1 - rocky * .6) * (1 - sandy * .8), wet, forest, np.maximum(pebble, ss(.7, 1, fl / 5.5) * .35)], -1).astype(np.float32); M = lambda a: (np.clip(a[::2, ::2] * .25 + a[1::2, ::2] * .25 + a[::2, 1::2] * .25 + a[1::2, 1::2] * .25, 0, 1) * 255).astype(np.uint8)
    M(mask).tofile(f'{out}/mask.bin'); Z0 = np.zeros_like(h); M(np.stack([Z0, Z0, hot, paved], -1)).tofile(f'{out}/mask2.bin'); M(np.stack([ash, Z0, Z0, rice], -1)).tofile(f'{out}/mask3.bin'); del mask, Z0

    # ---- plants and rocks
    def place(step, prob, seed):
        g = np.random.default_rng(seed); c = np.arange(-HALF + step, HALF - step, step); x, z = np.meshgrid(c, c); x = (x + g.uniform(-.48, .48, x.shape) * step).ravel(); z = (z + g.uniform(-.48, .48, z.shape) * step).ravel()
        i, j = np.clip((z + HALF).astype(int), 0, N - 1), np.clip((x + HALF).astype(int), 0, N - 1); ok = (g.random(len(x)) < prob[i, j]) & ~under[i, j]; x, z = x[ok], z[ok]; return x, z, sample(h, x, z), g
    counts = {}
    def save(name, x, y, z, s, r, kind, total, tilt=0.):
        nc = N // 64; key = (np.clip((z + HALF) // 64, 0, nc - 1).astype(int) * nc + np.clip((x + HALF) // 64, 0, nc - 1).astype(int)) * total + kind.astype(int); o = np.argsort(key, kind='stable'); x, y, z, s, r = (np.asarray(v)[o] for v in (x, y, z, s, r))
        g = np.random.default_rng(len(x)); tx_, tz_ = g.uniform(-1, 1, (2, len(x))) * tilt; c, d = np.cos(r) * s, np.sin(r) * s; np.stack([c, tx_ * s, d, x, -d * tz_ - c * tx_, s, c * tz_ - d * tx_, y, -d, -tz_ * s, c, z], 1).astype('<f4').tofile(f'{out}/{name}.bin')
        np.r_[0, np.cumsum(np.bincount(key, minlength=nc * nc * total))].astype('<i4').tofile(f'{out}/{name}.idx'); counts[name] = total; log(name, len(x))
    turn = lambda g, m: g.uniform(0, 6.283, m)
    # 0 banyan, 1 tall jungle tree, 2 rain tree, 3 bamboo, 4 banana, 5 tree fern
    bam = ss(.12, .3, fbm(X1, Z1, 170, 3, 220, False)); moist = ss(.0, .4, wet + .25 * fbm(X1, Z1, 90, 2, 221, False)); x, z, y, g = place(5.4, forest * .74, 1); i, j = (z + HALF).astype(int), (x + HALF).astype(int); u = g.random(len(x)); b = bam[i, j]; m = moist[i, j]
    kind = np.where(u < b * .85, 3, np.where(u < b * .85 + .16 + .18 * m, 4 + (g.random(len(x)) < .55), np.where(g.random(len(x)) < .60, 1, np.where(g.random(len(x)) < .5, 0, 2)))); kind[(kind == 0) & (td[i, j] < 12)] = 1; s = g.uniform(.75, 1.25, len(x)); save('trees', x, y - .12, z, s, turn(g, len(x)), kind, 6)
    x2, z2, y2, g = place(38, wild * clear * (1 - forest) * ss(.5, .3, slope) * ss(6, 9, td) * ss(6, 12, h) * .4 * ss(1.7, 2.6, q) * (lake > 1.2) * ss(45, 80, sd), 2); k2 = np.array([2, 2, 0, 4, 5, 2])[g.integers(0, 6, len(x2))]; s2 = g.uniform(.8, 1.3, len(x2)); save('lone', x2, y2 - .12, z2, s2, turn(g, len(x2)), k2, 6)
    X_, Y_, Z_, S_, K_ = [np.concatenate(v) for v in ((x, x2), (y, y2), (z, z2), (s, s2), (kind, k2))]; cell = np.floor((np.stack([X_, Z_]) + 4608) / 256).astype(int).clip(0, 35); key = cell[1] * 36 + cell[0]; o = np.argsort(key, kind='stable'); zz = np.zeros(len(o)); g9 = np.random.default_rng(9)
    np.stack([S_[o], zz, zz, X_[o], zz, S_[o], zz, Y_[o], zz, zz, S_[o], Z_[o], K_[o], g9.random(len(o)), zz, zz], 1).astype('<f4').tofile(f'{out}/billboards.bin'); np.r_[0, np.cumsum(np.bincount(key, minlength=36 * 36))].astype('<i4').tofile(f'{out}/billboards.idx')
    grove = ss(-.22, .10, fbm(X1, Z1, 95, 3, 109, False)) * ss(12, 24, sd) * ss(150, 70, sd) * (1 - cliffy) * ss(4.5, 7, td) * ss(.6, .4, slope) * ss(1.5, 2.3, q) * (1 - .8 * ash) * ss(10, 26, np.abs(Z1 - AVENUE[2])); grove = np.maximum(grove, .10 * forest * ss(160, 60, h)); grove = np.maximum(grove, .10 * ss(.02, .3, terr) * (rice < .1) * ss(5, 8, td))
    x, z, y, g = place(8, grove * .8, 8); ax_ = np.arange(AVENUE[0] - 30, AVENUE[1] + 6, 8.5); rowx = np.r_[ax_, ax_]; rowz = np.r_[np.full(len(ax_), AVENUE[2] - 7.2), np.full(len(ax_), AVENUE[2] + 7.2)]; keep = sample(td, rowx, rowz) > 5.2; rowx, rowz = rowx[keep], rowz[keep]; m = np.abs(z - AVENUE[2]) > 9
    x = np.r_[x[m], rowx]; z = np.r_[z[m], rowz]; y = np.r_[y[m], sample(h, rowx, rowz)]; save('palms', x, y - .1, z, np.r_[g.uniform(.75, 1.2, m.sum()), g.uniform(1.25, 1.45, len(rowx))], turn(g, len(x)), np.r_[g.integers(0, 3, m.sum()), np.ones(len(rowx), int)], 3)
    pb = wild * clear * (.72 * ss(.05, .5, forest) + .10) * ss(.9, .6, slope) * ss(3.6, 5.5, td) * ss(4, 9, h) * ss(1.3, 1.9, q) * ss(30, 50, sd); x, z, y, g = place(5.4, pb, 3); save('bushes', x, y - .05, z, g.uniform(.8, 2.1, len(x)), turn(g, len(x)), (g.random(len(x)) < .35).astype(int), 2)
    x, z, y, g = place(2.7, forest * .7 * ss(3.0, 4.5, td), 4); save('ferns', x, y, z, g.uniform(.9, 2.2, len(x)), turn(g, len(x)), g.integers(0, 4, len(x)), 4)
    rk = (.02 + .30 * ss(.7, 1.1, slope) * (1 - forest) + .28 * ss(1.0, 1.4, q) * ss(2.6, 1.7, q) + .16 * ash * ss(.2, .5, fbm(X1, Z1, 60, 3, 137, False) + .35) + .10 * ss(3, 1, h) * ss(.05, .3, fbm(X1, Z1, 160, 2, 108, False) + .5 * cliffy)) * np.where(tk == 1, ss(6.5, 9, td), ss(4.0, 6.0, td)) * ss(.1, 0, hot) * (1 - terr); x, z, y, g = place(8, rk, 5); s = np.clip(g.lognormal(-.35, .55, len(x)), .25, 3.2)
    # small stones lying on the stony and the wet road: too low to stop a car, high enough to feel and see
    on_ = ((tk == 1) | (tk == 2)) * ss(4.2, 2.5, td) * .30; xb, zb, yb, gb = place(2.2, np.where(paved > .1, 0, on_), 15); g_ = np.random.default_rng(77); sb = g_.uniform(.10, .26, len(xb))
    m = tk[(HALF + river[1][0][:, 1]).astype(int).clip(0, N - 1), (HALF + river[1][0][:, 0]).astype(int).clip(0, N - 1)] == 2; L = river[1][0][m][::3]; o_ = g_.uniform(-4.5, 4.5, (len(L), 2)); xs_, zs_ = L[:, 0] + o_[:, 0], L[:, 1] + o_[:, 1]; ss_ = g_.uniform(.12, .28, len(L))
    x, z, y, s = np.r_[x, xb, xs_], np.r_[z, zb, zs_], np.r_[y, yb, sample(h, xs_, zs_)], np.r_[s, sb, ss_]; save('rocks', x, y - .12 * s, z, s, turn(g, len(x)), g.integers(0, 8, len(x)), 8, .28)
    cl_ = (1 - ash) * ss(1.1, 1.5, nd.gaussian_filter(slope, 4)) * ss(16, 26, td) * .25; x, z, y, g = place(34, cl_, 6); W.seat_cliffs(out, h, x, z, g, sample); counts['cliffs'] = 2
    x, z, y, g = place(24, forest * .35 * ss(6, 9, td), 7); save('logs', x, y + .1, z, g.uniform(.8, 1.7, len(x)), turn(g, len(x)), g.integers(0, 2, len(x)), 2)

    # ---- water for the game
    rv = []
    for L, lv, w in river:
        L, lv, w = L[::3], lv[::3], w[::3] * 1.5; t = np.gradient(L, axis=0); t /= np.hypot(*t.T)[:, None]; nm = np.stack([-t[:, 1], t[:, 0]], 1); sp = np.clip(-np.gradient(lv, 3.0) * 9, 0, 1)
        rv.append(np.stack([np.stack([L[:, 0] + nm[:, 0] * w * c, lv, L[:, 1] + nm[:, 1] * w * c, np.full(len(L), c * .5 + .5), np.arange(len(L)) * 3.0, sp], 1) for c in np.linspace(-1, 1, 9)], 1).astype('<f4'))
    for i, a in enumerate(rv): a.tofile(f'{out}/river{i}.bin')
    wl = np.where((q < 1.5) & (lake > 1.0), rlev, np.where(lake < 1.3, lev, 0)); np.where((q < 1.5) | (lake < 1.3) | (h < .5), np.maximum(wl, 0), -999)[2::4, 2::4].astype('<f4').tofile(f'{out}/water_level.bin')
    inl = lake < 1.2; ww = nd.gaussian_filter(np.where(inl, h < lev, h < 0).astype(np.float32)[::2, ::2], 1.0) > .5; sw = nd.gaussian_filter((nd.distance_transform_edt(~ww) - nd.distance_transform_edt(ww)).astype(np.float32) * 2, 1.2); swell = np.where(inl, 0, 1 - .8 * ss(520, 330, np.hypot(X1 - 1720, Z1 - 1330)))[::2, ::2].astype(np.float32)
    np.stack([sw, nd.gaussian_filter(swell, 12)], -1)[::2, ::2].astype('<f2').tofile(f'{out}/shore.bin'); h.astype('<f4').tofile(f'{out}/height.bin'); ins = np.maximum(np.abs(X), np.abs(Z)) < HALF - 20; far[ins] = -60; np.zeros((FAR_N, FAR_N), np.uint8).tofile(f'{out}/far_ice.bin'); far.astype('<f4').tofile(f'{out}/far.bin')
    ((np.stack([-gx, -gz], -1) / np.sqrt(1 + slope ** 2)[..., None] * .5 + .5) * 255 + .5).astype(np.uint8).tofile(f'{out}/normal.bin'); b = h.reshape(32, 128, 32, 128); np.stack([b.min((1, 3)), b.max((1, 3))], -1).astype('<f4').tofile(f'{out}/bounds.bin')
    fall = [FX, float(river[2][1][-1]), float(river[2][0][-1, 1]), float(river[3][1][0]), float(river[3][0][0, 1])]
    info = dict(size=N, tropic=True, kinds=counts, far_size=FAR_N, far_cell=FAR_CELL, lake=dict(x=lx, z=lz, level=lev, w=680, d=520), river_rows=[len(a) for a in rv], river_cols=9, fall=fall, roads=len(roads), walls=1, lava_path=W.LAVA_PATH, lookout=LOOKOUT, volcano=[VOLCANO[0], W.LAVA_Y, VOLCANO[1]], temple=[temple[0], temple[1]],
                poi={k: [float(a), float(sample(h, [a], [b])[0]), float(b)] for k, (a, b) in P.items()}, trails=[[[round(float(x), 1), round(float(z), 1)] for x, z in L[::8]] for L in trails], trail_kinds=kinds)
    json.dump(info, open(f'{out}/info.json', 'w')); log('poi heights', {k: round(v[1]) for k, v in info['poi'].items()}, 'fall', np.round(fall))
    for i, L in enumerate(trails):
        g = np.abs(np.diff(sample(h, L[::4, 0], L[::4, 1]))) / 4; w = np.where(g > .45)[0]
        if len(w): log('  steep', links[i], 'metres', len(w) * 4, 'max', g.max().round(2), 'at', L[::4][w[:3]].astype(int).tolist())
    from PIL import Image
    col = np.zeros((N, N, 3), np.float32); mixc = lambda c, k, v: c * (1 - k[..., None]) + np.array(v, np.float32) * k[..., None]
    col[:] = (.33, .50, .16); col = mixc(col, forest * .75, (.10, .27, .09)); col = mixc(col, ss(1.1, 1.6, slope), (.30, .33, .22)); col = mixc(col, ss(5, 2.5, h), (.86, .77, .56)); col = mixc(col, rice, (.55, .72, .22)); col = mixc(col, ash, (.13, .12, .13)); col = mixc(col, trail * .9, (.62, .32, .18)); col = mixc(col, rocky, (.5, .5, .5)); col = mixc(col, paved, (.25, .25, .28))
    col *= np.clip(.85 - .8 * gz + .5 * gx, .3, 1.5)[..., None]; dp = np.clip(-h / 14, 0, 1); sea = np.stack([.13 * (1 - dp) + .02 * dp, .66 * (1 - dp) + .24 * dp, .68 * (1 - dp) + .42 * dp], -1); col = np.where((h < 0)[..., None], sea, np.where(under[..., None], np.array([.10, .42, .50], np.float32), col)); col = np.where(hot[..., None] > .5, np.array([1., .35, .05], np.float32), col)
    im = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)); im.save(f'{out}/map.jpg', quality=88)
    if preview: im.resize((1400, 1400)).save(preview); g1, g2 = np.gradient(far, 8.0); Image.fromarray((np.where(far < 0, .2, np.clip(.7 - .8 * g1 + .5 * g2, .1, 1.4) * np.clip(.35 + far / 1500, 0, 1)) * 255).clip(0, 255).astype(np.uint8)).resize((700, 700)).save(preview.replace('.png', '_far.png'))
    log('saved')


if __name__ == '__main__':
    a = sys.argv[1:]; main(a[0], a[a.index('--preview') + 1] if '--preview' in a else None)
