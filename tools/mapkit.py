"""Steps shared by the younger maps (gen_america.py, gen_isles.py): land, rivers, road beds, plants and the files the game reads.
The formats are those of gen_world.py. The sea level is 0; every map has a coast, where the bridges to the other maps start."""
import json, os
import numpy as np
from scipy import ndimage as nd
import gen_world as W
from gen_world import N, HALF, FAR_N, FAR_CELL, fbm, ss, erode, relax, spline, unknot, sample, raster, _astar, log


def grid():
    a = (np.arange(N) - float(HALF)).astype(np.float32); return np.meshgrid(a, a)


def land(macro, after, drops=1_000_000, talus=1.45, rough=1.0):
    """macro(X, Z) is worn by water; after(h, X, Z) adds what water has not rounded: cliffs, buttes, towers"""
    ax = ((np.arange(FAR_N) - FAR_N / 2) * FAR_CELL).astype(np.float32); X, Z = np.meshgrid(ax, ax)
    raw = macro(X, Z); dry = np.where(raw > 2.5, np.minimum(raw, 2.5), -99).astype(np.float32); erode(raw, 400_000, 5, FAR_CELL); raw = np.maximum(raw, dry); raw = nd.gaussian_filter(relax(raw, FAR_CELL, talus, 40), .5).astype(np.float32); far = after(raw.copy(), X, Z).astype(np.float32); log('macro', far.min(), far.max())
    a2 = np.arange(N // 2) * 2.0 - HALF; X2, Z2 = np.meshgrid(a2, a2); at8 = lambda o: nd.map_coordinates(raw, [(Z2 + 8192) / 8, (X2 + 8192) / 8], order=o).astype(np.float32)
    h2 = at8(3); steep = ss(.3, .9, np.hypot(*np.gradient(nd.gaussian_filter(h2, 3), 2.0))); on = ss(1, 12, h2); h2 += (fbm(X2, Z2, 90, 5, 41, False) * (1.6 + 7 * steep) + fbm(X2, Z2, 34, 4, 47, True) * 9 * steep) * on * rough
    dry = np.where(h2 > 2.4, 2.2, -99).astype(np.float32); flow = erode(h2, drops, 2, 2.0); np.maximum(h2, dry, out=h2); edge = ss(0, 120, HALF - np.maximum(np.abs(X2), np.abs(Z2))); h2 = nd.gaussian_filter(at8(1) * (1 - edge) + h2 * edge, .7)
    X1, Z1 = grid(); h = nd.gaussian_filter(nd.zoom(h2, 2, order=1, mode='nearest', grid_mode=True).astype(np.float32), 1.0); h = after(h, X1, Z1).astype(np.float32); log('fine', h.min(), h.max()); return far, h, flow, X, Z


def beaches(h, X1, Z1, cliffy, wide=1.0):
    """a flat shore, except where cliffy is 1"""
    sd = W.coastline(h, 22.0); b = np.where(sd > 0, .05 * sd + 1.2 * ss(26, 52, sd) + .4 * fbm(X1, Z1, 38, 3, 105, False) * ss(28, 60, sd), np.maximum(.045 * sd, -2.6) + np.minimum((sd + 80) * .22, 0) + .25 * fbm(X1, Z1, 45, 2, 106, False) * ss(-8, -40, sd))
    k = ss(88 * wide, 50 * wide, sd) * (1 - cliffy) * ss(-330, -230, sd); return (h * (1 - k) + b * k).astype(np.float32)


def carve(h, X1, Z1, rivers, lake, lev, wall):
    """rivers: name -> (points, level at the start or None, level at the end or None, widths along it, sway). wall(rd, rw): height of the banks over the water"""
    out = []
    for pts, start, end, wide, amp in rivers:
        L = spline(pts); t = np.linspace(0, 1, len(L)); s = t * len(L); L = spline((L + np.stack([amp * np.sin(s / 43), amp * np.sin(s / 57 + 1)], 1) * (np.sin(np.pi * t) ** .5)[:, None])[::min(12, max(len(L) // 30, 1))])
        g = nd.minimum_filter1d(sample(nd.gaussian_filter(h, 6), L[:, 0], L[:, 1]), 60) - 1.4
        if start is not None: g[0] = start
        lv = np.minimum.accumulate(g); e = float(g.min()) if end is None else end; lv = nd.gaussian_filter1d(np.maximum(lv, e), 14, mode='nearest'); a = np.linspace(0, 1, len(lv)); f = ss(.93, 1, a); lv = lv * (1 - f) + e * f
        if start is not None: f = ss(.06, 0, a); lv = lv * (1 - f) + start * f
        out.append((L, np.minimum.accumulate(lv), np.interp(a, np.linspace(0, 1, len(wide)), wide)))
    rd = np.full((N, N), 1e9, np.float32); rlev = np.zeros((N, N), np.float32); rw = np.ones((N, N), np.float32)
    for L, lv, w in out: D, V = raster(L, [lv, w], 110); m = D < rd; rd[m] = D[m]; rlev[m] = V[0][m]; rw[m] = V[1][m]
    q = rd / np.maximum(rw, 1); f = ss(110, 80, rd); h = h * (1 - f) + np.minimum(h, rlev + wall(rd, rw)) * f
    bed = rlev - 1.15 * (1 - np.clip(q, 0, 1.3) ** 2 * .9) + .12 * fbm(X1, Z1, 5, 3, 82, False); f = ss(1.45, .95, q); return (h * (1 - f) + np.where(lake < .95, h, bed) * f).astype(np.float32), out, q, rd, rlev


def tarn(h, X1, Z1, lx, lz, lev, rx, rz, deep=11.0, shore=.25):
    r = (np.hypot((X1 - lx) / rx, (Z1 - lz) / rz) + .20 * fbm(X1, Z1, 150, 3, 60, False)).astype(np.float32); k = ss(1.7, 1.0, r); h = h * (1 - k) + (lev + 1.2 + np.clip(h - lev, 0, 40) * shore) * k
    return np.where(r < 1.08, np.minimum(h, lev - deep * ss(1.0, .35, r) + (r > 1) * (r - 1) * 14), h).astype(np.float32), r


def mountain_road(h, start, head, y_end, seed, xr, zr, grade=.10):
    """down a slope at a steady grade: round the spurs and into the gullies, turning back after legs of very different length (see gen_tropics.py).
    It runs along z between xr; hand it h.T to go along x. zr: the stretch it may use, it is done past its far end or at y_end."""
    g = np.random.default_rng(seed); x0, z0 = int(xr[0] - 120), int(min(zr) - 60); w, d = int(xr[1] - xr[0] + 240), int(abs(zr[1] - zr[0]) + 120); f = nd.gaussian_filter(h[z0 + HALF:z0 + d + HALF, x0 + HALF:x0 + w + HALF], 11); gz, gx = np.gradient(f); s2 = 2.0
    def S(a, p): return float(a[min(max(int(p[1] - z0), 0), a.shape[0] - 1), min(max(int(p[0] - x0), 0), a.shape[1] - 1)])
    p = np.array(start, float); y = S(f, p) - 4; P, Y, hair = [p.copy()], [y], []; a, side, leg, run, turn, n0, rad = head, 1 if g.random() < .5 else -1, g.uniform(60, 160), 0., False, 0, 15.; low = -8.0; back = []; tries = 0; best = None
    while len(P) < 2600:
        dx, dz = S(gx, p), S(gz, p); sl = max(np.hypot(dx, dz), .08); down = np.arctan2(-dz, -dx); yn = S(f, p); off = np.arccos(np.clip((grade + .005 * (yn - y)) / sl, -.8, .95)); e = (down + side * off - a + np.pi) % (2 * np.pi) - np.pi; gr = grade
        if turn:
            a += side * s2 / rad; gr = grade * .6; n0 += 1
            if abs(e) < .12 or n0 > rad * 1.9: turn = False; run = 0; leg = float(np.clip(g.lognormal(4.35, .75), 30, 430))
        else:
            a += np.clip(e, -s2 / 18, s2 / 18); run += s2; ahead = np.cos(a) * 55
            if (run > leg and yn - y > low) or (run > 36 and not xr[0] < p[0] + ahead < xr[1] and ahead * (p[0] - sum(xr) / 2) > 0): back.append((len(P), p.copy(), y, a, side, len(hair))); turn = True; n0 = 0; rad = max(g.uniform(13, 23) * min(.6 / sl, 1.0), 10.5); low = g.uniform(-26, 2); side = -side; hair.append(len(P))
        p = p + np.array([np.cos(a), np.sin(a)]) * s2; y -= gr * s2; P.append(p.copy()); Y.append(y); old = np.array(P[:-32]) if len(P) > 40 else None
        if (old is not None and (np.hypot(*(old - p).T) < 12 + .6 * np.abs(np.array(Y[:-32]) - y)).any()) or abs(yn - y) > 42 or not xr[0] - 45 < p[0] < xr[1] + 45:
            tries += 1
            if tries > 500 or not back: break
            for _ in range(min(int(g.integers(1, 4)), len(back))): n, p, y, a, side, k = back.pop()
            p = p.copy(); P, Y, hair = P[:n], Y[:n], hair[:k]; turn = False; run = 0; leg = float(g.uniform(8, 200)); continue
        if y <= y_end or (p[1] < zr[1] if head < 0 else p[1] > zr[1]): best = 1; break
    return np.array(P), np.array(Y), hair, tries, best


def over_the_pass(h, legs, flip=False, seeds=50, most=14):
    """legs: two sets of (start, head, y_end, xr, zr) from the saddle down both sides; of many tries the most winding is kept. Lays the road into h."""
    F = h.T if flip else h; got = []
    for start, head, y_end, xr, zr in legs:
        P_, Y_, hair, tries, ok = max((mountain_road(F, start, head, y_end, s, xr, zr) for s in range(seeds)), key=lambda q: (len(q[2]) if len(q[2]) < most else 0) if q[4] else -1); assert ok, 'no way over the pass'
        got.append((P_, Y_)); log('  pass', len(P_) * 2, 'm', len(hair), 'hairpins, ends at', P_[-1].round(), round(Y_[-1]))
    raw = np.concatenate([got[1][0][::-1], got[0][0]]); L = spline(raw[::3], 1.0, smooth=300.0); q_ = np.r_[0, np.cumsum(np.hypot(*np.diff(raw, axis=0).T))]; y_ = np.r_[got[1][1][::-1], got[0][1]]
    s_ = np.r_[0, np.cumsum(np.hypot(*np.diff(L, axis=0).T))]; y = nd.gaussian_filter1d(np.interp(s_ * q_[-1] / s_[-1], q_, y_), 14, mode='nearest'); L = L[:, ::-1].copy() if flip else L
    return cut(h, L, y, 5.6, 1.9, .95), L


def cut(h, L, y, half, up, down, reach=43):
    """lays a road bed at height y into a slope: the bank above rises with slope up, the one below falls with slope down"""
    D, V = raster(L, [y], reach + 1); near = D < reach; d = np.maximum(D - half, 0); hi = V[0] + d * up; lo = V[0] - d * down; e = ss(reach, reach * .7, D); return np.where(near, h * (1 - e) + np.clip(h, lo, hi) * e, h).astype(np.float32)


class Roads:
    def __init__(s, h, P, water, cost, cell=8):
        s.C = cell; c = np.s_[cell // 2::cell, cell // 2::cell]; s.h = nd.uniform_filter(h, cell)[c].astype(np.float64); s.n = s.h.shape[0]; s.P = P; grad = np.hypot(*np.gradient(nd.gaussian_filter(s.h, 1), cell))
        s.cost = 1 + 14 * ss(.2, .6, grad) + 45 * ss(.45, .9, grad) + water[c] + cost[c]; s.lines, s.kinds, s.paved, s.links = [], [], [], []
    def to(s, p): return (int((p[1] + HALF) / s.C), int((p[0] + HALF) / s.C))
    def add(s, a, b, kind, line=None, paved=False, smooth=9.0, extra=None):
        if line is None:
            c = s.cost if extra is None else s.cost + extra[s.C // 2::s.C, s.C // 2::s.C]; ids = _astar(c, s.h, s.to(s.P[a]), s.to(s.P[b]), float(s.C), 260.0); p = np.stack([(ids % s.n) * s.C + s.C / 2 - HALF, (ids // s.n) * s.C + s.C / 2 - HALF], 1); p[0], p[-1] = s.P[a], s.P[b]; p = unknot(p)
            if len(p) < 6: p = np.array([np.array(s.P[a]) + (np.array(s.P[b]) - s.P[a]) * t for t in np.linspace(0, 1, 8)])
            line = spline(p, 1.0, smooth=len(p) * (40.0 if paved else smooth))
        line = line[np.r_[True, np.hypot(*np.diff(line, axis=0).T) > .2]]; s.lines.append(line); s.kinds.append(kind); s.links.append((a, b))
        if paved: s.paved.append(line)
        for x, z in line[::4]: i, j = np.clip(s.to((x, z)), 0, s.n - 1); s.cost[i, j] *= .72


def beds(h, X1, Z1, R, q, rlev, lake, wet, soft, given=(), rut=1.0):
    """levels a bed for every road into h. soft: kind -> smoothing length of the grade; given: kinds whose bed already lies in the land."""
    td = np.full((N, N), 1e9, np.float32); th = np.zeros((N, N), np.float32); ts = np.zeros((N, N), np.float32); ex = np.zeros((N, N), np.float32); tk = np.zeros((N, N), np.uint8); hs = nd.gaussian_filter(h, 3); names = list(dict.fromkeys(R.kinds))
    for L, kind in zip(R.lines, R.kinds):
        y = nd.gaussian_filter1d(sample(hs, L[:, 0], L[:, 1]), soft.get(kind, 11), mode='nearest'); wet_ = (sample(q, L[:, 0], L[:, 1]) < 1.7); near = ss(16, 6, sample(td, L[:, 0], L[:, 1])); y = y * (1 - near) + sample(th, L[:, 0], L[:, 1]) * near; a, b = y.copy(), y.copy(); g = .25
        for k in range(1, len(y)): a[k] = min(a[k], a[k - 1] + g); b[k] = max(b[k], b[k - 1] - g)
        for k in range(len(y) - 2, -1, -1): a[k] = min(a[k], a[k + 1] + g); b[k] = max(b[k], b[k + 1] - g)
        y = np.where(wet_, sample(rlev, L[:, 0], L[:, 1]) - .3, (a + b) / 2)
        for k in range(1, len(y)): y[k] = min(y[k], y[k - 1] + .27)
        for k in range(len(y) - 2, -1, -1): y[k] = min(y[k], y[k + 1] + .27)
        y = np.maximum(nd.gaussian_filter1d(y, 4, mode='nearest'), 1.1); e = np.pad(L, ((9, 9), (0, 0)), mode='edge'); a, b = e[9:-9] - e[:-18], e[18:] - e[9:-9]; bend = np.abs(np.arctan2(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0], (a * b).sum(1)))
        D, V = raster(L, [y, np.arange(len(L)), nd.gaussian_filter1d(nd.maximum_filter1d(3.2 * ss(.35, 1.0, bend), 15), 5)], 14); both = (D < 14) & (td < 14); ww, wo = ss(14, 0, D), ss(14, 0, td)
        th = np.where(both, (V[0] * ww + th * wo) / np.maximum(ww + wo, 1e-3), np.where(D < 14, V[0], th)); m = D < td; ts[m] = V[1][m]; ex[m] = V[2][m]; tk[m] = names.index(kind) + 1; td = np.minimum(td, D)
    pd, pv = raster(np.concatenate(R.paved), [np.concatenate([nd.gaussian_filter1d(sample(th, r[:, 0], r[:, 1]), 18, mode='nearest') for r in R.paved])], 14); k = ss(11, 4.5, pd); th = th * (1 - k) + pv[0] * k; paved = ss(4.6, 3.6, pd); ex = np.maximum(ex, 2.6 * ss(12, 6, pd)); is_ = lambda n: (tk == names.index(n) + 1) if n in names else np.zeros((N, N), bool)
    cutin = np.any([is_(n) for n in given], 0) if given else np.zeros((N, N), bool); f = np.where(cutin, ss(5.6, 4.4, td), ss(8.5, 2.4, td - ex)); ford = ss(1.7, 1.0, q) * (lake > 1); h = h * (1 - f) + (th * (1 - ford) + np.maximum(rlev - .38, h) * ford) * f
    width = 2.5 + .7 * fbm(X1, Z1, 60, 2, 33, False); trail = ss(1.35, .75, td / width); rocky = nd.gaussian_filter((is_('rocky') & (td < 9)).astype(np.float32), 2) * trail; sandy = (is_('sand') & (td < 9)) * trail
    ruts = np.exp(-((td - .85) / .24) ** 2); bumps = fbm(X1, Z1, 7, 3, 35, False); loose = trail * (1 - paved) * (1 - ford); h -= loose * (1 - rocky) * (ruts * (.04 + .17 * wet) + bumps * (.05 + .12 * wet)) * rut; h += loose * (1 - rocky) * ss(.25, .5, fbm(X1, Z1, 300, 2, 36, False)) * .14 * np.sin(ts * .75) * np.where(np.sin(ts * .19) > 0, 1, .4)
    blocks = np.maximum(fbm(X1, Z1, 3.4, 2, 210, False) - .02, 0) * 1.15 + np.floor(fbm(X1, Z1, 13, 2, 211, False) * 7) * .055; h = (h + rocky * (1 - paved) * np.clip(blocks * .62, -.14, .24)).astype(np.float32)
    for _ in range(14):
        bad = np.concatenate([L[::4][:-1][np.abs(np.diff(sample(h, L[::4, 0], L[::4, 1]))) / 4 > .38] for L in R.lines])
        if not len(bad): break
        D, _v = raster(bad, [np.zeros(len(bad))], 26); k = ss(25, 8, D); h = (h * (1 - k) + nd.gaussian_filter(h, 7) * k).astype(np.float32)
    log('roads', {k: int(sum(len(L) for L, c in zip(R.lines, R.kinds) if c == k)) for k in names}, 'm; steps left', len(bad)); return h, dict(td=td, trail=trail, rocky=rocky, sandy=sandy, paved=paved, ford=ford, is_=is_)


class Out:
    """writes one map"""
    def __init__(s, out, h, under): os.makedirs(out, exist_ok=True); s.out, s.h, s.under, s.counts = out, h, under, {}
    def bytes(s, name, a): a.tofile(f'{s.out}/{name}.bin')
    def mask(s, name, *c): s.bytes(name, (np.clip(np.stack([(a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) * .25 if a is not None else np.zeros((N // 2, N // 2), np.float32) for a in c], -1), 0, 1) * 255).astype(np.uint8))
    def place(s, step, prob, seed):
        g = np.random.default_rng(seed); c = np.arange(-HALF + step, HALF - step, step); x, z = np.meshgrid(c, c); x = (x + g.uniform(-.48, .48, x.shape) * step).ravel(); z = (z + g.uniform(-.48, .48, z.shape) * step).ravel()
        i, j = np.clip((z + HALF).astype(int), 0, N - 1), np.clip((x + HALF).astype(int), 0, N - 1); ok = (g.random(len(x)) < prob[i, j]) & ~s.under[i, j]; x, z = x[ok], z[ok]; return x, z, sample(s.h, x, z), g
    def save(s, name, x, y, z, k, r, kind, total, tilt=0.):
        nc = N // 64; key = (np.clip((z + HALF) // 64, 0, nc - 1).astype(int) * nc + np.clip((x + HALF) // 64, 0, nc - 1).astype(int)) * total + np.asarray(kind).astype(int); o = np.argsort(key, kind='stable'); x, y, z, k, r = (np.asarray(v)[o] for v in (x, y, z, k, r))
        g = np.random.default_rng(len(x)); tx_, tz_ = g.uniform(-1, 1, (2, len(x))) * tilt; c, d = np.cos(r) * k, np.sin(r) * k; s.bytes(name, np.stack([c, tx_ * k, d, x, -d * tz_ - c * tx_, k, c * tz_ - d * tx_, y, -d, -tz_ * k, c, z], 1).astype('<f4'))
        np.r_[0, np.cumsum(np.bincount(key, minlength=nc * nc * total))].astype('<i4').tofile(f'{s.out}/{name}.idx'); s.counts[name] = total; log(name, len(x))
    def boards(s, *sets):
        X_, Y_, Z_, S_, K_ = [np.concatenate(v) for v in zip(*sets)]; cell = np.floor((np.stack([X_, Z_]) + 4608) / 256).astype(int).clip(0, 35); key = cell[1] * 36 + cell[0]; o = np.argsort(key, kind='stable'); zz = np.zeros(len(o)); g = np.random.default_rng(9)
        s.bytes('billboards', np.stack([S_[o], zz, zz, X_[o], zz, S_[o], zz, Y_[o], zz, zz, S_[o], Z_[o], K_[o], g.random(len(o)), zz, zz], 1).astype('<f4')); np.r_[0, np.cumsum(np.bincount(key, minlength=36 * 36))].astype('<i4').tofile(f'{s.out}/billboards.idx')
    def cliffs(s, x, z, g): W.seat_cliffs(s.out, s.h, x, z, g, sample); s.counts['cliffs'] = 2
    def finish(s, far, X, Z, river, q, rlev, lake, lk, swell, R, P, **more):
        h = s.h; rv = []
        for L, lv, w in river:
            L, lv, w = L[::3], lv[::3], w[::3] * 1.5; t = np.gradient(L, axis=0); t /= np.hypot(*t.T)[:, None]; nm = np.stack([-t[:, 1], t[:, 0]], 1); sp = np.clip(-np.gradient(lv, 3.0) * 9, 0, 1)
            rv.append(np.stack([np.stack([L[:, 0] + nm[:, 0] * w * c, lv, L[:, 1] + nm[:, 1] * w * c, np.full(len(L), c * .5 + .5), np.arange(len(L)) * 3.0, sp], 1) for c in np.linspace(-1, 1, 9)], 1).astype('<f4'))
        for i, a in enumerate(rv): s.bytes(f'river{i}', a)
        lev = lk['level']; wl = np.where((q < 1.5) & (lake > 1.0), rlev, np.where(lake < 1.3, lev, 0)); s.bytes('water_level', np.where((q < 1.5) | (lake < 1.3) | (h < .5), np.maximum(wl, 0), -999)[2::4, 2::4].astype('<f4'))
        inl = lake < 1.2; ww = nd.gaussian_filter(np.where(inl, h < lev, h < 0).astype(np.float32)[::2, ::2], 1.0) > .5; sw = nd.gaussian_filter((nd.distance_transform_edt(~ww) - nd.distance_transform_edt(ww)).astype(np.float32) * 2, 1.2)
        s.bytes('shore', np.stack([sw, nd.gaussian_filter(np.where(inl, 0, swell)[::2, ::2].astype(np.float32), 12)], -1)[::2, ::2].astype('<f2')); s.bytes('height', h.astype('<f4')); far = far.copy(); far[np.maximum(np.abs(X), np.abs(Z)) < HALF - 20] = -60; s.bytes('far_ice', np.zeros((FAR_N, FAR_N), np.uint8)); s.bytes('far', far.astype('<f4'))
        gz, gx = np.gradient(nd.gaussian_filter(h, 1.2)); s.bytes('normal', ((np.stack([-gx, -gz], -1) / np.sqrt(1 + gx ** 2 + gz ** 2)[..., None] * .5 + .5) * 255 + .5).astype(np.uint8)); b = h.reshape(32, 128, 32, 128); s.bytes('bounds', np.stack([b.min((1, 3)), b.max((1, 3))], -1).astype('<f4'))
        for i, L in enumerate(R.paved): L = L[::2]; s.bytes(f'road{i}', np.concatenate([L, nd.gaussian_filter1d(sample(nd.gaussian_filter(h, 1), L[:, 0], L[:, 1]), 2)[:, None]], 1).astype('<f4'))
        info = dict(size=N, kinds=s.counts, far_size=FAR_N, far_cell=FAR_CELL, lake=lk, river_rows=[len(a) for a in rv], river_cols=9, roads=len(R.paved), poi={k: [float(a), float(sample(h, [a], [b])[0]), float(b)] for k, (a, b) in P.items()}, trails=[[[round(float(x), 1), round(float(z), 1)] for x, z in L[::8]] for L in R.lines], trail_kinds=R.kinds, **more)
        json.dump(info, open(f'{s.out}/info.json', 'w')); log('poi', {k: round(v[1]) for k, v in info['poi'].items()})
        for i, L in enumerate(R.lines):
            g = np.abs(np.diff(sample(h, L[::4, 0], L[::4, 1]))) / 4; w = np.where(g > .45)[0]
            if len(w): log('  steep', R.links[i], 'metres', len(w) * 4, 'max', g.max().round(2), 'at', L[::4][w[:3]].astype(int).tolist())
    def picture(s, col, far, preview):
        from PIL import Image
        h = s.h; gz, gx = np.gradient(nd.gaussian_filter(h, 1.2)); col = col * np.clip(.85 - .8 * gz + .5 * gx, .3, 1.5)[..., None]; dp = np.clip(-h / 14, 0, 1); sea = np.stack([.10 * (1 - dp) + .02 * dp, .42 * (1 - dp) + .20 * dp, .52 * (1 - dp) + .36 * dp], -1); col = np.where((h < 0)[..., None], sea, np.where(s.under[..., None], np.array([.10, .36, .48], np.float32), col))
        im = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)); im.save(f'{s.out}/map.jpg', quality=88)
        if preview: im.resize((1400, 1400)).save(preview); g1, g2 = np.gradient(far, 8.0); Image.fromarray((np.where(far < 0, .2, np.clip(.7 - .8 * g1 + .5 * g2, .1, 1.4) * np.clip(.35 + far / 1200, 0, 1)) * 255).clip(0, 255).astype(np.uint8)).resize((700, 700)).save(preview.replace('.png', '_far.png'))


def tint(c, k, v): return c * (1 - k[..., None]) + np.array(v, np.float32) * k[..., None]
