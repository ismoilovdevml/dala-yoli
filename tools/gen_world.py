"""Generates the whole world: eroded terrain, river, lake, trails, surface masks and
plant/rock placement. Output is raw binary read by scripts/world.gd.

  python gen_world.py ../assets/world [--preview out.png]

World axes: x = east, z = south, y = up, 1 unit = 1 m, map centre = origin, sea = 0.
Arrays are indexed [z, x]."""
import heapq, json, os, sys, time
import numpy as np
from numba import njit, prange
from scipy import ndimage as nd
from scipy.interpolate import splev, splprep

SEED = 11
N, HALF = 4096, 2048            # playable map, 1 m cells
FAR_N, FAR_CELL = 2048, 8.0     # 16 km backdrop
LAKE = (-430.0, 330.0, 74.0)    # x, z, water level
T0 = time.time()
log = lambda *a: print(f'[{time.time()-T0:5.1f}s]', *a, flush=True)


# ---------------------------------------------------------------- noise
@njit(cache=True)
def _h(ix, iy, s):
    n = (ix * 374761393 + iy * 668265263 + s * 1442695040) & 0xffffffff
    n = ((n ^ (n >> 13)) * 1274126177) & 0xffffffff
    return n ^ (n >> 16)


@njit(cache=True)
def _g(ix, iy, fx, fy, s):
    a = _h(ix, iy, s) * (2 * np.pi / 4294967296.0)
    return np.cos(a) * fx + np.sin(a) * fy


@njit(cache=True)
def perlin(x, y, s):
    ix, iy = int(np.floor(x)), int(np.floor(y))
    fx, fy = x - ix, y - iy
    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    v = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a = _g(ix, iy, fx, fy, s); b = _g(ix + 1, iy, fx - 1, fy, s)
    c = _g(ix, iy + 1, fx, fy - 1, s); d = _g(ix + 1, iy + 1, fx - 1, fy - 1, s)
    return ((a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v) * 1.5


@njit(cache=True, parallel=True)
def fbm(X, Z, scale, octv, seed, ridged):
    out = np.empty(X.shape, np.float32)
    for i in prange(X.shape[0]):
        for j in range(X.shape[1]):
            f = 1.0 / scale; a = 1.0; t = 0.0; w = 0.0; prev = 1.0
            for o in range(octv):
                n = perlin(X[i, j] * f + o * 17.3, Z[i, j] * f - o * 9.1, seed + o)
                if ridged:
                    n = 1 - abs(n) * 1.6; n = n * n * prev; prev = min(max(n, 0.0), 1.0)
                t += n * a; w += a; a *= 0.5; f *= 2.03
            out[i, j] = t / w
    return out


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- erosion
@njit(cache=True)
def erode(h, drops, seed, cell, inertia=0.06, cap=5.0, dep=0.25, ero=0.35, evap=0.015, steps=70):
    np.random.seed(seed)
    n = h.shape[0]
    flow = np.zeros_like(h)
    for _ in range(drops):
        x = np.random.random() * (n - 3) + 1; y = np.random.random() * (n - 3) + 1
        dx = dy = 0.0; sp = 1.0; w = 1.0; sed = 0.0
        for _s in range(steps):
            i, j = int(y), int(x); v, u = y - i, x - j
            h00, h01, h10, h11 = h[i, j], h[i, j+1], h[i+1, j], h[i+1, j+1]
            gx = ((h01 - h00) * (1 - v) + (h11 - h10) * v) / cell
            gy = ((h10 - h00) * (1 - u) + (h11 - h01) * u) / cell
            hh = (h00 * (1 - u) + h01 * u) * (1 - v) + (h10 * (1 - u) + h11 * u) * v
            if hh < -3: break
            dx = dx * inertia - gx * (1 - inertia); dy = dy * inertia - gy * (1 - inertia)
            l = np.sqrt(dx * dx + dy * dy)
            if l < 1e-6: break
            dx /= l; dy /= l; nx, ny = x + dx, y + dy
            if nx < 1 or ny < 1 or nx >= n - 2 or ny >= n - 2: break
            a, b = int(ny), int(nx); vv, uu = ny - a, nx - b
            h2 = (h[a, b]*(1-uu)+h[a, b+1]*uu)*(1-vv)+(h[a+1, b]*(1-uu)+h[a+1, b+1]*uu)*vv
            dh = (h2 - hh) / cell
            c = max(-dh, 0.01) * sp * w * cap
            if sed > c or dh > 0:
                d = min(dh, sed) if dh > 0 else (sed - c) * dep
                sed -= d; d *= cell
                h[i, j] += d*(1-u)*(1-v); h[i, j+1] += d*u*(1-v); h[i+1, j] += d*(1-u)*v; h[i+1, j+1] += d*u*v
            else:
                d = min((c - sed) * ero, -dh); sed += d; d *= cell
                # spread over a 3x3 brush so channels do not become one-cell cracks
                for p in range(-1, 2):
                    for q in range(-1, 2):
                        k = 0.25 if p == 0 and q == 0 else (0.125 if p == 0 or q == 0 else 0.0625)
                        ii, jj = i + p, j + q
                        if 0 <= ii < n and 0 <= jj < n: h[ii, jj] -= d * k
            flow[i, j] += w
            sp = np.sqrt(max(sp * sp - dh * 4.0, 0.05)); w *= 1 - evap; x, y = nx, ny
    return flow


@njit(cache=True, parallel=True)
def relax(h, cell, talus, n):
    """thermal erosion: rock steeper than the talus slope slumps, so ridges stay sharp but never become needles"""
    a = h.copy(); m = h.shape[0]; lim = talus * cell
    for _ in range(n):
        b = a.copy()
        for i in prange(1, m - 1):
            for j in range(1, m - 1):
                c = a[i, j]; d = 0.0
                for p, q in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    e = a[i + p, j + q] - c
                    if e > lim: d += (e - lim) * .2
                    elif e < -lim: d += (e + lim) * .2
                b[i, j] = c + d
        a = b
    return a


# ---------------------------------------------------------------- macro shape
def coast(z):
    return 1330 + 210 * np.sin(z / 620.0 + .6) + 120 * np.sin(z / 260.0)


def macro(X, Z):
    wx = X + 260 * fbm(X, Z, 1500, 4, 90, False); wz = Z + 260 * fbm(X, Z, 1500, 4, 95, False)
    d = coast(wz) - wx                                   # metres inland
    land = ss(-60, 700, d)
    hills = fbm(wx, wz, 900, 6, SEED, False)
    ridge = fbm(wx, wz, 2600, 8, SEED + 20, True)
    west = ss(300, 3600, -wx)                            # the big range
    side = ss(900, 3000, np.abs(wz - 100)) * ss(-300, 1500, d)
    h = -34 * ss(0, -900, d) - 3 * ss(30, -60, d)
    h = h + land * (62 + 46 * hills) + ss(200, 1500, d) * 24
    h = h + west * (120 + 1250 * ridge ** 1.15) + side * (70 + 560 * ridge ** 1.3)
    # headland and islands closing the bay so the horizon is not an empty line
    for cx, cz, rx, rz, hh in ((3000, 3300, 1500, 700, 330), (3500, -3700, 1700, 900, 420), (5400, 600, 1500, 900, 26),
                               (6900, 2300, 1500, 1200, 520), (7000, -1600, 1300, 1700, 610), (2350, 1500, 260, 180, 55)):
        r = np.sqrt(((X - cx) / rx) ** 2 + ((Z - cz) / rz) ** 2) + .25 * fbm(X, Z, 700, 4, 70, False)
        k = ss(1.15, .1, r)
        h = np.maximum(h, -34 + k * (34 + hh * (.35 + .9 * ridge)) if hh > 100 else -34 + ss(1.1, .8, r) * (34 + hh * .4))
    return h.astype(np.float32)


# ---------------------------------------------------------------- fjord
FJORD = [(-190, -1640), (60, -1600), (330, -1665), (620, -1600), (900, -1650), (1160, -1600), (1420, -1650), (1700, -1640), (2600, -1700), (3900, -1500), (5200, -1400)]
BENCH = 36.0                    # flat shore strip under the walls, wide enough for a road


@njit(cache=True, parallel=True)
def linedist(X, Z, P):
    """distance to a polyline and position along it (0..1)"""
    D = np.empty(X.shape, np.float32); T = np.empty(X.shape, np.float32); m = P.shape[0] - 1
    for i in prange(X.shape[0]):
        for j in range(X.shape[1]):
            b = 1e18; t = 0.0
            for k in range(m):
                dx = P[k + 1, 0] - P[k, 0]; dz = P[k + 1, 1] - P[k, 1]; ex = X[i, j] - P[k, 0]; ez = Z[i, j] - P[k, 1]
                u = min(1.0, max(0.0, (ex * dx + ez * dz) / (dx * dx + dz * dz))); d = (ex - u * dx) ** 2 + (ez - u * dz) ** 2
                if d < b: b = d; t = (k + u) / m
            D[i, j] = np.sqrt(b); T[i, j] = t
    return D, T


def fjord_q(X, Z):
    """metres from the fjord's shoreline (negative on the water), position along it"""
    P = spline(FJORD, 40.0); D, T = linedist(X, Z, P); T = T * (len(P) - 1) / np.argmin(np.abs(P[:, 0] - 1700))  # 1 = the headlands
    return (D - np.interp(T, [0, .12, .5, .8, 1, 1.5], [62, 105, 128, 165, 240, 700]).astype(np.float32) - 26 * fbm(X, Z, 230, 3, 101, False)).astype(np.float32), T


def fjord_floor(q): return np.where(q > 0, .10 * q, -.35 + np.maximum(q * .5, -30))


def fjord(h, X, Z):
    """a drowned glacial valley: deep still water, a narrow shore and walls that go straight up"""
    q, T = fjord_q(X, Z); P = spline(FJORD, 40.0); south = Z > np.interp(X, P[:, 0], P[:, 1])
    H = (215 + 270 * fbm(X, Z, 620, 5, 103, True)) * ss(.02, .16, T) * (1 - .55 * ss(.68, .95, T))
    H = H * np.where(south, 1 - .93 * np.exp(-((X - 1200) / 120) ** 2), 1)   # a low saddle lets the coast road through
    F = np.where(south, ss(500, 250, q), ss(900, 420, q)); wall = np.minimum(np.maximum(q - BENCH, 0) * 1.35, H) * F - 80 * (1 - F)
    cap = 3.6 + np.maximum(q - BENCH, 0) * (.10 + 1.7 * ss(.02, .14, T)) + np.maximum(q - 330, 0) * 3
    f = np.where(q < BENCH, fjord_floor(q), np.minimum(np.maximum(h, wall), cap)); M = ss(1.28, 1.0, T)      # past the headlands only the deep channel goes on
    return np.where(M < 1, h * (1 - M) + np.where(q < 0, np.minimum(h, f), f) * M, f).astype(np.float32)


def coastline(h, sigma):
    """signed distance to the sea in metres (inland positive), smoothed so that beaches run in clean curves"""
    land = nd.gaussian_filter((h[::2, ::2] > 0).astype(np.float32), sigma / 2) > .5
    d = (nd.distance_transform_edt(land) - nd.distance_transform_edt(~land)).astype(np.float32) * 2
    return nd.zoom(nd.gaussian_filter(d, 2), 2, order=1, mode='nearest', grid_mode=True)


# ---------------------------------------------------------------- lines (river, trails)
RIM = (80, 1.5)  # share of the rim that must be buried, and how far the rest may stick out
def shell_rims(path):
    """The cliff scans are open shells that only have a front. Returns (rim points, sample of all points) of each mesh."""
    d = open(path, 'rb').read(); n = int.from_bytes(d[12:16], 'little'); J = json.loads(d[20:20 + n]); B = d[28 + n:]; res = []
    def acc(i):
        a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; t = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']]; c = {'SCALAR': 1, 'VEC3': 3}[a['type']]
        return np.frombuffer(B, t, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    for m in J['meshes']:
        q = m['primitives'][0]; u, inv = np.unique(acc(q['attributes']['POSITION']).round(3), axis=0, return_inverse=True); f = inv.reshape(-1)[acc(q['indices']).astype(int)].reshape(-1, 3)
        e = np.sort(np.r_[f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]], 1); e, c = np.unique(e[e[:, 0] != e[:, 1]], axis=0, return_counts=True); res.append((u[np.unique(e[c == 1])], u[::9]))
    return res


def seat_cliffs(out, h, x, z, g, sample):
    """Lays each shell against the slope, front downhill, and sinks it until its rim is under the ground, so its open back is not seen."""
    rims = shell_rims(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/rocks/cliffs.glb')); hs = nd.gaussian_filter(h, 5); rows = []; key = []
    e = 3.0; gx = (sample(hs, x + e, z) - sample(hs, x - e, z)) / (2 * e); gz = (sample(hs, x, z + e) - sample(hs, x, z - e)) / (2 * e)
    for k in range(len(x)):
        kind = int(g.integers(0, 2)); s = float(g.uniform(.7, 1.9)); rim, body = rims[kind]
        nz = np.array([-gx[k], 1.0, -gz[k]]); nz /= np.linalg.norm(nz); up = np.array([0.0, 1.0, 0.0]) - nz * nz[1]; up /= np.linalg.norm(up); M = np.stack([np.cross(up, nz), up, nz], 1) * s
        mid = np.array([body[:, 0].mean(), body[:, 1].max() / 2, 0.0]); o = np.array([x[k], float(sample(h, x[k:k + 1], z[k:k + 1])[0]), z[k]]) - M @ mid
        over = lambda P, o: (P @ M.T + o)[:, 1] - sample(h, (P @ M.T + o)[:, 0], (P @ M.T + o)[:, 2])
        for _ in range(24):
            r = over(rim, o)
            if np.percentile(r, RIM[0]) < 0 and r.max() < RIM[1]: break
            o = o - nz * .18 * s
        else: continue
        if np.mean(over(body, o) > .3) < .2: continue             # nothing left to see
        rows.append(np.concatenate([np.c_[M, o]]).ravel()); key.append((int(np.clip((o[2] + HALF) // 64, 0, N // 64 - 1)) * (N // 64) + int(np.clip((o[0] + HALF) // 64, 0, N // 64 - 1))) * 2 + kind)
    key = np.array(key); q = np.argsort(key, kind='stable'); np.array(rows)[q].astype('<f4').tofile(f'{out}/cliffs.bin')
    np.r_[0, np.cumsum(np.bincount(key, minlength=(N // 64) ** 2 * 2))].astype('<i4').tofile(f'{out}/cliffs.idx'); log('cliffs seated', len(rows), 'of', len(x))


def spline(pts, step=1.0, smooth=0.0):
    p = np.asarray(pts, float)
    keep = np.r_[True, np.hypot(*np.diff(p[:, :2], axis=0).T) > 1e-3]
    tck, _ = splprep(p[keep].T, s=smooth, k=3)
    q = np.array(splev(np.linspace(0, 1, 6000), tck)).T
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(q[:, :2], axis=0).T))]
    t = np.arange(0, s[-1], step)
    return np.stack([np.interp(t, s, q[:, k]) for k in range(q.shape[1])], 1)


def unknot(p, near=26.0):
    """Cuts hairpins whose legs run so close that their road beds would merge."""
    out, i = [], 0
    while i < len(p):
        out.append(p[i]); d = np.hypot(*(p[i + 1:i + 80] - p[i]).T); run = np.cumsum(np.hypot(*np.diff(p[i:i + 80], axis=0).T))
        back = np.where((d < near) & (run > 2.2 * near))[0]
        i += 1 + (back[-1] if len(back) else 0)
    return np.array(out)


def sample(h, x, z, half=HALF, cell=1.0):
    return nd.map_coordinates(h, [(np.asarray(z) + half) / cell, (np.asarray(x) + half) / cell], order=1, mode='nearest')


def raster(line, vals, reach):
    """For every map cell: distance to the polyline and the line's values at the nearest point."""
    D = np.full((N, N), 1e9, np.float32); V = np.zeros((len(vals), N, N), np.float32)
    _raster(D, V, line.astype(np.float64), np.asarray(vals, np.float64), reach)
    return D, V


@njit(cache=True)
def _raster(D, V, L, vals, reach):
    n = D.shape[0]; R = int(reach)
    for i in range(0, L.shape[0]):
        cx, cz = L[i, 0] + n / 2, L[i, 1] + n / 2
        for a in range(max(0, int(cz) - R), min(n, int(cz) + R + 1)):
            for b in range(max(0, int(cx) - R), min(n, int(cx) + R + 1)):
                d = (a - cz) ** 2 + (b - cx) ** 2
                if d < D[a, b]:
                    D[a, b] = d
                    for k in range(vals.shape[0]): V[k, a, b] = vals[k, i]
    for a in range(n):
        for b in range(n): D[a, b] = np.sqrt(D[a, b])


@njit(cache=True)
def _astar(cost, h, s, t, cell, slope_pen):
    n = cost.shape[0]
    g = np.full((n, n), 1e18); par = np.full((n, n), -1, np.int64)
    q = [(0.0, s[0] * n + s[1])]; g[s] = 0
    while q:
        f, k = heapq.heappop(q); a, b = k // n, k % n
        if (a, b) == t: break
        for da in range(-2, 3):
            for db in range(-2, 3):
                if (da == 0 and db == 0) or (abs(da) == 2 and db % 2 == 0) or (abs(db) == 2 and da % 2 == 0): continue
                i, j = a + da, b + db
                if i < 2 or j < 2 or i >= n - 2 or j >= n - 2: continue
                l = cell * np.sqrt(da * da + db * db)
                sl = abs(h[i, j] - h[a, b]) / l
                c = g[a, b] + l * (1 + slope_pen * sl * sl) * cost[i, j]
                if c < g[i, j]:
                    g[i, j] = c; par[i, j] = k
                    heapq.heappush(q, (c + cell * np.sqrt((i - t[0]) ** 2 + (j - t[1]) ** 2), i * n + j))
    out = [t[0] * n + t[1]]
    while par[out[-1] // n, out[-1] % n] >= 0: out.append(par[out[-1] // n, out[-1] % n])
    return np.array(out[::-1])


# ---------------------------------------------------------------- special places
VOLCANO = (-1300.0, 1420.0); RIM_R, RIM_Y, LAVA_Y = 88.0, 324.0, 300.0
LOOKOUT = dict(angle=100.0, half=17.0, r0=67.0, r1=98.0, y=310.5)  # level ground on the crater rim, degrees round the crater and metres from its middle
SPRINGS = [(-196, -590, 25), (-140, -622, 9), (-118, -596, 6), (-205, -540, 7), (-160, -548, 4.5)]   # x, z, radius of the hot pools
GEYSER = (-104.0, -556.0)
FIELDS = (400.0, 1430.0, 150.0, 165.0)          # centre and half size; lavender north of the track, tulips south of it
BIRCH = (-190.0, 1500.0, 190.0)
SKY = (-1130.0, -1560.0)                        # foot of the serpentine


RING = [(-1262, -1000), (-1300, -930), (-1352, -850), (-1398, -770), (-1448, -690), (-1500, -610), (-1548, -535), (-1580, -480)]   # the asphalt road over the plain, straight at the glacier
ICE_X = [-4600, -3600, -2900, -2400, -2048]; ICE_Z = [-1150, -900, -720, -610, -470]; ICE_W = [1500, 1100, 700, 470, 340]; ICE_Y = [1230, 960, 700, 480, 352]


def icefield(h, X, Z):
    """the ice cap behind the map: it pours down from the range in steps and feeds the tongue inside the map"""
    c = np.interp(X, ICE_X, ICE_Z) + 90 * fbm(X, Z, 900, 2, 150, False); w = np.interp(X, ICE_X, ICE_W) * (1 + .3 * fbm(X, Z, 700, 3, 151, False)); d = np.abs(Z - c); m = ss(w, w * .72, d) * ss(-1700, -1950, X)
    y = np.interp(X, ICE_X, ICE_Y); y = y + 34 * np.sin(y / 34) * .8 + 60 * (1 - (d / w) ** 2)
    steep = np.clip(np.cos(y / 34) * -1 + .4, 0, 1); crev = fbm(X, (Z * .4).astype(np.float32), 95, 4, 152, True); rocks = ss(.52, .70, fbm(X, Z, 620, 4, 153, True)) * ss(-2500, -2900, X)
    return np.where(m > 0, h * (1 - m) + (np.maximum(y - (6 + 26 * steep) * crev, h * rocks) + 90 * rocks) * m, h).astype(np.float32), (m * (1 - rocks)).astype(np.float32)


# granite towers in the manner of Fitz Roy, west of the lake: offset x, z, radius, height over the massif, how blunt
SPIRES = [(0, 0, 300, 800, 1.6), (-40, -290, 170, 520, 1.7), (60, -430, 120, 330, 1.5), (-30, 330, 210, 560, 1.9), (40, 520, 150, 420, 1.6), (0, 720, 170, 300, 1.4), (-120, -900, 170, 460, 1.7), (-100, -1060, 120, 480, 1.7), (-60, 1050, 220, 360, 1.5)]
MASSIF = (-3750.0, 560.0)


def towers(h, X, Z):
    dx, dz = X - MASSIF[0], Z - MASSIF[1]; r = np.hypot(dx / 1000, dz / 1900) + .16 * fbm(X, Z, 640, 4, 160, False); n = fbm(X, Z, 520, 6, 161, True)
    y = np.maximum(h, (600 * np.clip(1 - r, 0, 1) ** .9) + 330 * n * ss(1.1, .5, r)); flute = fbm(X, Z, 60, 3, 162, True)
    for ox, oz, rad, top, blunt in SPIRES:
        d = np.hypot(dx - ox, (dz - oz) * 1.15) / rad * (1 + .30 * fbm(X, Z, 130, 3, 163, False)); y = y + top * np.clip(1 - d ** blunt, 0, 1) ** 1.45 * (1 - .10 * flute)
    return y.astype(np.float32)


LAVA_PATH = []


def march(h, start, grade, stop, zlim=None, turn=1, flip=13.0, left=1):
    """A road that climbs a slope at a constant grade: it follows the contour, a little uphill, and makes a hairpin at the limits zlim."""
    p = np.array(start, float); out = [p.copy()]; way = left; since = 0
    H = lambda q: sample(h, [q[0]], [q[1]])[0]
    for _ in range(6000):
        g = np.array([H(p + (4, 0)) - H(p - (4, 0)), H(p + (0, 4)) - H(p - (0, 4))]) / 8; m = max(np.hypot(*g), 1e-3); u = g / m
        s = min(grade / m, .95); t = np.array([-u[1], u[0]]) * way; d = t * np.sqrt(1 - s * s) + u * s
        if len(out) > 1: e = out[-1] - out[-2]; e = e / np.hypot(*e); d = e * .8 + d * .2; d /= np.hypot(*d)
        since += 1
        if zlim and since > 40 and ((p[1] < zlim[0] and d[1] < 0) or (p[1] > zlim[1] and d[1] > 0)):
            c = p + u * flip; a0 = np.arctan2(*(p - c)[::-1]); sg = 1.0 if d[0] * (c - p)[1] - d[1] * (c - p)[0] < 0 else -1.0
            for k in range(1, int(np.pi * flip) + 1): out.append(c + flip * np.array([np.cos(a0 - sg * k / flip), np.sin(a0 - sg * k / flip)]))
            p = out[-1].copy(); way = -way; since = 0; continue
        p = p + d; out.append(p.copy())
        if stop(p, H(p)): break
    return np.array(out)


def volcano(h, X, Z):
    """a cinder cone with a lava lake in its crater and one breach the lava runs out of"""
    dx, dz = X - VOLCANO[0], Z - VOLCANO[1]; r = np.hypot(dx, dz); a = np.arctan2(dz, dx)
    gully = fbm((a * 260 + 26 * fbm(X, Z, 150, 3, 138, False)).astype(np.float32), (r * .3).astype(np.float32), 30, 4, 121, True) * (.4 + 1.2 * np.clip(.5 + fbm(X, Z, 190, 2, 139, False), 0, 1)) * ss(120, 260, r) * ss(560, 380, r) * np.minimum(ss(-3.14, -2.9, a), ss(3.14, 2.9, a))
    q = r * (1 + .05 * fbm(X, Z, 210, 3, 122, False)); t = np.clip((q - RIM_R) / 470, 0, 1); base = h * (1 - ss(430, 130, r)) + 112 * ss(430, 130, r)
    cone = base + (RIM_Y - 112) * (1 - t) ** 1.45 - 5 * gully + .5 * fbm(X, Z, 9, 3, 123, False)
    pit = LAVA_Y - 3 + np.maximum(q - 46, 0) * .92 + 2.5 * fbm(X, Z, 16, 4, 124, True) * ss(46, 60, q); k = 5.0
    y = np.where(q < RIM_R + 40, -k * np.logaddexp(-cone / k, -pit / k), cone); y = np.where(r < 640, y, h)
    P = spline([(VOLCANO[0] + 30, VOLCANO[1] + 30), (-1236, 1487), (-1190, 1530), (-1130, 1600), (-1085, 1640), (-1010, 1700), (-930, 1722), (-850, 1770)])
    L = nd.gaussian_filter1d(np.minimum.accumulate(np.minimum(sample(nd.gaussian_filter(y, 5), P[:, 0], P[:, 1]) - 2.0, LAVA_Y - np.arange(len(P)) * .03)), 8); L[:20] = LAVA_Y
    s = np.arange(len(P)) / len(P); D, V = raster(P, [L, np.interp(s, [0, .1, .5, .9, 1], [11, 6, 7, 13, 3])], 60)
    w = V[1] * (1 + .35 * fbm(X, Z, 26, 3, 125, False)); near = D < 59
    bank = V[0] + 1.6 * ss(0, 5, D - w) + np.maximum(D - w - 5, 0) * .75; y = np.where(near, np.minimum(y, np.where(D < w, V[0], bank)), y)
    levee = 1.7 * np.exp(-((D - w - 5) / 3.0) ** 2) * ss(110, 150, r) * near; hot = np.maximum(ss(1.0, -1.5, D - w) * near, ss(49, 46, q))
    y = np.where(q < 47, LAVA_Y, y + levee * ss(560, 800, r) * .8)
    ash = ss(620, 430, r + 60 * fbm(X, Z, 120, 4, 126, False)); ash = np.maximum(ash, ss(34, 14, D - w) * near)
    LAVA_PATH[:] = [[float(P[i, 0]), float(L[i]), float(P[i, 1])] for i in range(70, len(P) - 20, 62)]
    return y.astype(np.float32), hot.astype(np.float32), ash.astype(np.float32)


GENTLE = [(-1800, 700, 190, 300, 24, 15), (-1350, -75, 55, 105, 15, 0), (-1822, 250, 40, 90, 14, 0)]  # x, z, inner and outer radius, smoothing, level ground on top: the white peak and a hairpin below the pass, a junction under the peak


def ease(h, x, z, r0, r1, sg, flat):
    """rounds broken ground in place so that a trail can climb it without tilting"""
    m = r1 + 3 * sg; j, i = max(z + HALF - m, 0), max(x + HALF - m, 0); w = np.s_[j:z + HALF + m, i:x + HALF + m]; a = h[w]; dz, dx = np.mgrid[:a.shape[0], :a.shape[1]].astype(np.float32); d = np.hypot(dz + j - z - HALF, dx + i - x - HALF)
    k = ss(r1, r0, d); a = a * (1 - k) + nd.gaussian_filter(a, sg) * k
    if flat: k = ss(flat * 2.6, flat, d); a = a * (1 - k) + a[d < flat].mean() * k
    h[w] = a


def lookout(h):
    """levels the viewpoint on the crater rim in place; returns its window and the distance to the level ground in it"""
    j, i = int(VOLCANO[1]) + HALF - 140, int(VOLCANO[0]) + HALF - 140; w = np.s_[j:j + 280, i:i + 280]; dz, dx = np.mgrid[-140:140, -140:140].astype(np.float32); r = np.hypot(dx, dz); L = LOOKOUT
    d = np.hypot(np.radians(np.maximum(np.abs(np.degrees(np.arctan2(dz, dx)) - L['angle']) - L['half'], 0)) * r, np.maximum(np.abs(r - (L['r0'] + L['r1']) / 2) - (L['r1'] - L['r0']) / 2, 0))
    f = ss(9, .5, d); h[w] = h[w] * (1 - f) + L['y'] * f; return w, d


def main(out, preview):
    os.makedirs(out, exist_ok=True)
    rng = np.random.default_rng(SEED)
    ax = (np.arange(FAR_N) - FAR_N / 2) * FAR_CELL
    X, Z = np.meshgrid(ax, ax)
    far = macro(X, Z)
    erode(far, 900_000, 1, FAR_CELL)
    far = relax(far, FAR_CELL, 1.05, 220)
    steep = ss(.3, .9, np.hypot(*np.gradient(nd.gaussian_filter(far, 2), FAR_CELL)))
    far += steep * (70 * (fbm(X, Z, 420, 5, 91, True) - .35) + 26 * fbm(X, Z, 110, 4, 92, True)) * ss(60, 300, far)
    erode(far, 700_000, 3, FAR_CELL); far = nd.gaussian_filter(relax(far, FAR_CELL, 1.35, 30), .45)
    far = towers(far, X.astype(np.float32), Z.astype(np.float32)); far, far_ice = icefield(far, X.astype(np.float32), Z.astype(np.float32)); far = fjord(far, X.astype(np.float32), Z.astype(np.float32))
    log('macro terrain', far.min(), far.max())

    # ---- playable map at 2 m, eroded again, then 1 m
    ax2 = (np.arange(N // 2)) * 2.0 - HALF
    X2, Z2 = np.meshgrid(ax2, ax2)
    h2 = nd.map_coordinates(far, [(Z2 + 8192) / 8, (X2 + 8192) / 8], order=3).astype(np.float32)
    steep = ss(.25, .8, np.hypot(*np.gradient(nd.gaussian_filter(h2, 3), 2.0)))
    h2 += fbm(X2, Z2, 90, 5, 41, False) * (2.0 + 9 * steep) + fbm(X2, Z2, 60, 5, 47, True) * 14 * steep
    base = h2.copy()
    flow = erode(h2, 1_500_000, 2, 2.0)
    edge = ss(0, 160, HALF - np.maximum(np.abs(X2), np.abs(Z2)))
    farb = nd.map_coordinates(far, [(Z2 + 8192) / 8, (X2 + 8192) / 8], order=1)
    h2 = farb * (1 - edge) + h2 * edge
    h2 = nd.gaussian_filter(h2, .7)
    ax1 = np.arange(N) - float(HALF)
    X1, Z1 = np.meshgrid(ax1.astype(np.float32), ax1.astype(np.float32))   # single precision: the build needs half the memory
    h = nd.zoom(h2, 2, order=1, mode='nearest', grid_mode=True).astype(np.float32)
    h = nd.gaussian_filter(h, 1.0)
    log('fine terrain', h.min(), h.max())

    # ---- escarpment with a waterfall above the lake
    FX = -620.0; face = -60 + 9 * np.sin(X1 / 31) + 5 * np.sin(X1 / 11 + 1) + 95 * np.clip((X1 - FX) / 330, -1, 1) ** 2
    de = face - Z1; side_ = ss(345, 210, np.abs(X1 - FX))
    apron = ss(-150, -20, de) * ss(60, 0, de) * side_
    h = h * (1 - apron * .8) + (LAKE[2] + 8 + 5 * fbm(X1, Z1, 60, 3, 73, False)) * apron * .8
    top = LAKE[2] + 66 + np.clip(de, 0, 600) * .05 + 6 * fbm(X1, Z1, 110, 4, 71, False)
    k = ss(0, 6.5, de) * ss(640, 260, de) * side_
    h = (h * (1 - k) + np.maximum(top, h) * k).astype(np.float32)
    # ---- the wind-swept plain in front of the glacier
    pr = np.hypot(X1 + 1400, Z1 + 730) + 50 * fbm(X1, Z1, 200, 3, 170, False); k = ss(430, 270, pr); h = (h * (1 - k) + (nd.gaussian_filter(h, 55) + .5 * fbm(X1, Z1, 28, 3, 171, False)) * k).astype(np.float32)
    # ---- glacier: a convex tongue of ice filling the valley the river comes from
    gl = spline([(-2500, -640), (-2230, -520), (-1990, -430), (-1800, -375), (-1610, -345)])
    gy = np.minimum.accumulate(nd.gaussian_filter1d(sample(nd.gaussian_filter(h, 25), gl[:, 0], gl[:, 1]), 40)); ga = np.arange(len(gl)) / len(gl)
    D, V = raster(gl[gl[:, 0] > -2047], [gy[gl[:, 0] > -2047], ga[gl[:, 0] > -2047]], 345)
    gw = 340 - 130 * V[1]; u = D / gw; thick = 74 * ss(-2046, -1900, X1) * np.sqrt(np.clip(1 - V[1] ** 6, 0, 1)) * np.sqrt(np.clip(1 - u ** 2, 0, 1))
    crev = fbm(X1 + .5 * Z1, Z1, 26, 4, 75, True)
    ice_h = V[0] + thick - 10 - (8.5 * crev + 3.2 * fbm(X1, Z1, 9, 3, 172, True)) * ss(0, 24, thick); ice = ((u < 1) & (ice_h > h)).astype(np.float32)
    bed = h.copy(); h = np.where(ice > 0, ice_h, h).astype(np.float32); ice = nd.gaussian_filter(ice, 1.5)
    # ---- moss-covered lava fields
    lava = ss(.10, .30, fbm(X1, Z1, 620, 3, 77, False) + .25 * fbm(X1, Z1, 90, 3, 78, False)) * ss(5, 11, h) * ss(210, 150, h) * (1 - k) * (1 - ice)
    lava *= ss(120, 220, np.hypot(X1 - 560, Z1 + 250)) * ss(70, 150, np.hypot(X1 - 120, Z1 - 120))
    h += lava * (2.6 * (1 - np.abs(fbm(X1, Z1, 15, 3, 79, False)) * 2.6) + .8 * fbm(X1, Z1, 4.5, 2, 80, False) - 1.0)
    log('escarpment, glacier, lava')

    # ---- lake
    lx, lz, lev = LAKE
    r = np.hypot((X1 - lx) / 330, (Z1 - lz) / 215) + .22 * fbm(X1, Z1, 170, 3, 60, False)
    bowl = lev - 13 * ss(1.0, .35, r)
    k = ss(1.55, 1.0, r)
    h = h * (1 - k) + (lev + 1.1 + np.clip(h - lev, 0, 40) * .25) * k
    h = np.where(r < 1.08, np.minimum(h, bowl + (r > 1) * (r - 1) * 14), h)
    lake_mask = r

    # ---- sea shore: clean the fjord's bank, then lay real beaches along the open coast
    X1f, Z1f = X1.astype(np.float32), Z1.astype(np.float32); fq, ft = fjord_q(X1f, Z1f)
    k = ss(46, 30, fq) * ss(1.2, 1.02, ft); h = np.where((fq > 3) & (fq < 400) & (ft < 1), np.maximum(h, .4), h); h = (h * (1 - k) + (fjord_floor(fq) + .25 * fbm(X1, Z1, 14, 3, 104, False) * ss(-6, 4, fq)) * k).astype(np.float32)
    sd = coastline(h, 26.0); open_ = ss(60, 200, fq)
    beach_ = np.where(sd > 0, .048 * sd + 1.1 * ss(24, 48, sd) + .5 * fbm(X1, Z1, 38, 3, 105, False) * ss(28, 60, sd), np.maximum(.04 * sd, -3) + np.minimum((sd + 75) * .10, 0) + .25 * fbm(X1, Z1, 45, 2, 106, False) * ss(-8, -40, sd))
    k = ss(85, 48, sd) * open_ * ss(190, 290, np.abs(Z1 + 40)) * ss(-420, -300, sd)
    h = (h * (1 - k) + beach_ * k).astype(np.float32)
    sd = coastline(h, 5.0)
    log('fjord and beaches')

    # ---- river: mountains -> lake -> sea
    lakeN = [(-700, 270)]
    up = [(-1600, -345), (-1520, -340), (-1430, -360), (-1180, -180), (-960, 40), (-800, 190), (-650, 290)]
    dn = [(-190, 380), (40, 480), (260, 430), (480, 560), (740, 520), (980, 640), (1240, 610), (1500, 660), (1730, 700)]
    river = []
    top_ = [(-700, -420), (-650, -300), (-628, -170), (FX, float(face[2048 + int(-62), 2048 + int(FX)]) - 1.0)]; low = [(FX, float(top_[-1][1]) + 9), (-612, 10), (-585, 70), (-560, 140), (-545, 190)]
    for pts, start, end in ((up, None, lev), (dn, lev, -.4), (top_, None, None), (low, None, lev)):
        L = spline(pts)
        t = np.linspace(0, 1, len(L)); s = t * len(L)
        L = L + np.stack([14 * np.sin(s / 47), 14 * np.sin(s / 61 + 1)], 1) * (np.sin(np.pi * t) ** .5)[:, None]
        L = spline(L[::12])
        g = nd.minimum_filter1d(sample(nd.gaussian_filter(h, 6), L[:, 0], L[:, 1]), 60) - 1.4
        if start is not None: g[0] = start
        lv = np.minimum.accumulate(g)
        end = float(g.min()) if end is None else end
        lv = np.maximum(lv, end); lv = nd.gaussian_filter1d(lv, 14, mode='nearest')
        a = np.linspace(0, 1, len(lv)); f = ss(.93, 1, a); lv = lv * (1 - f) + end * f
        if start is not None: f = ss(.06, 0, a); lv = lv * (1 - f) + start * f
        lv = np.minimum.accumulate(lv)
        w = np.full(len(a), 3.2) if len(river) >= 2 else np.interp(a, [0, 1], [5, 8]) if start is None else np.interp(a, [0, .85, 1], [7, 11, 22])
        river.append((L, lv, w))
    rdist = np.full((N, N), 1e9, np.float32); rlev = np.zeros((N, N), np.float32); rw = np.ones((N, N), np.float32)
    for L, lv, w in river:
        D, V = raster(L, [lv, w], 75)
        m = D < rdist; rdist[m] = D[m]; rlev[m] = V[0][m]; rw[m] = V[1][m]
    q = rdist / np.maximum(rw, 1)
    bank = rlev + .5 + np.clip(rdist - rw, 0, 80) * .16 + np.clip(rdist - rw - 12, 0, 80) ** 1.5 * .06
    f = ss(75, 45, rdist)
    h = h * (1 - f) + np.minimum(h, bank) * f
    rbed = rlev - 1.15 * (1 - np.clip(q, 0, 1.3) ** 2 * .9) + .18 * fbm(X1, Z1, 5, 3, 81, False)
    f = ss(1.45, .95, q); h = h * (1 - f) + np.where(lake_mask < .95, h, rbed) * f
    log('river')

    # ---- special places: volcano, hot springs, flower fields, birches, the slope of the serpentine
    h, hot, ash = volcano(h, X1f, Z1f); lava *= 1 - ash; bed0 = None
    gd = np.hypot(X1 + 150, Z1 + 575); k = ss(210, 90, gd); h = (h * (1 - k) + (93 + (nd.gaussian_filter(h, 14) - 93) * .35) * k).astype(np.float32); geo = ss(125, 60, gd + 34 * fbm(X1, Z1, 45, 3, 131, False)) * .45; pools = []
    for x, z, r in SPRINGS:
        d = np.hypot(X1 - x, Z1 - z) * (1 + .10 * fbm(X1, Z1, 22, 2, 132, False)); y0 = float(sample(nd.gaussian_filter(h[z + 1948:z + 2148, x + 1948:x + 2148], 6), [0], [0], half=-100)[0]); k = ss(r * 1.5 + 9, r + 2, d)
        h = h * (1 - k) + (y0 + .10 * ss(r + 3, r, d) - .035 * np.maximum(d - r, 0)) * k; h = np.where(d < r, np.minimum(h, y0 + .1 - 3.2 * ss(0, min(r, 9), r - d)), h).astype(np.float32)
        e = d + 5 * fbm(X1, Z1, 9, 3, 133, False); geo = np.maximum(geo, .45 * ss(r * 1.6 + 16, r * 1.35 + 6, e) + .55 * ss(r * 1.35 + 9, r, e)); pools.append([x, y0 + .02, z, r])
    d = np.hypot(X1 - GEYSER[0], Z1 - GEYSER[1]); h = (h + 1.9 * np.exp(-(d / 3.6) ** 2) + .5 * np.exp(-(d / 10) ** 2) - 2.2 * ss(1.1, .4, d)).astype(np.float32); geo = np.maximum(geo, .45 * ss(30, 17, d) + .45 * ss(17, 4, d))
    fx_, fz_, fa, fb = FIELDS; e_ = np.maximum(np.abs(X1 - fx_) - fa, np.abs(Z1 - fz_) - fb); k = ss(60, 5, e_); h = (h * (1 - k) + nd.gaussian_filter(h, 22) * k).astype(np.float32); field = ss(1.5, -1.5, e_)
    bd = np.hypot(X1 - BIRCH[0], Z1 - BIRCH[1]) + 60 * fbm(X1, Z1, 110, 3, 134, False); birch = ss(BIRCH[2], BIRCH[2] - 55, bd)
    k = ss(0, 110, np.minimum.reduce([X1 + 1960, -1050 - X1, Z1 + 1830, -1350 - Z1]) + 70 * fbm(X1, Z1, 160, 4, 140, False)); h = (h * (1 - k) + (nd.gaussian_filter(h, 16) + .5 * fbm(X1, Z1, 18, 3, 135, False)) * k).astype(np.float32)
    for x, z, r0, r1, sg, flat in GENTLE: ease(h, x, z, r0, r1, sg, flat)
    soft = nd.gaussian_filter(h, 9); up_sky = march(soft, SKY, .115, lambda p, y: y > 520 or p[0] < -1960, zlim=(-1690, -1470))
    foot = (VOLCANO[0] + 455, VOLCANO[1] - 165); up_vol = march(soft, foot, .185, lambda p, y: np.hypot(*(p - VOLCANO)) < RIM_R + 7, left=1)
    a_ = np.degrees(np.arctan2(up_vol[:, 1] - VOLCANO[1], up_vol[:, 0] - VOLCANO[0])); near_ = np.hypot(*(up_vol - VOLCANO).T) < 170; e_ = np.flatnonzero(near_ & (a_ < LOOKOUT['angle'] + LOOKOUT['half'] + 6) & (a_ > 60))[0]
    c_ = np.radians(LOOKOUT['angle'] - 3); up_vol = np.concatenate([up_vol[:e_ - 25], spline(np.array([up_vol[e_ - 25], up_vol[e_ - 13], [VOLCANO[0] + 87 * np.cos(c_ + .16), VOLCANO[1] + 87 * np.sin(c_ + .16)], [VOLCANO[0] + 81 * np.cos(c_), VOLCANO[1] + 81 * np.sin(c_)]]))])  # ends on the lookout, well before the breach
    a_ = np.unwrap(np.arctan2(up_vol[:, 1] - VOLCANO[1], up_vol[:, 0] - VOLCANO[0])); log('serpentine', len(up_sky), 'm to', up_sky[-1].round(), soft[int(up_sky[-1][1]) + HALF, int(up_sky[-1][0]) + HALF].round(), '| volcano road', len(up_vol), 'm, turns', ((a_[-1] - a_[0]) / 6.283).round(2), 'ends', up_vol[-1].round(), 'metres from the lava', np.hypot(*(up_vol[:, None, :] - np.argwhere(hot[::4, ::4] > .5)[None, ::9, ::-1] * 4 + HALF).transpose(2, 0, 1)).min().round())
    for n__, a__ in dict(h=h, hot=hot, ash=ash, geo=geo, field=field, birch=birch, lava=lava, ice=ice).items(): assert np.isfinite(a__).all(), n__

    # ---- trails, routed over the terrain by slope cost
    C = 8
    hc = nd.uniform_filter(h, C)[C // 2::C, C // 2::C].astype(np.float64)
    n = hc.shape[0]; to = lambda p: (int((p[1] + HALF) / C), int((p[0] + HALF) / C))
    grad = np.hypot(*np.gradient(nd.gaussian_filter(hc, 1), C))
    cost = 1 + 14 * ss(.2, .6, grad) + 45 * ss(.45, .9, grad)
    cost = cost + 40 * (ice[C // 2::C, C // 2::C] > .3) + .8 * lava[C // 2::C, C // 2::C]; cost = cost + 60 * (hc < 1.5) + 80 * (lake_mask[C // 2::C, C // 2::C] < 1.13)
    cost = cost + 80 * (hot[C // 2::C, C // 2::C] > .05) + 6 * ash[C // 2::C, C // 2::C] + 80 * (geo[C // 2::C, C // 2::C] > .62) + 20 * (field[C // 2::C, C // 2::C] > .5) * (np.abs(Z1[C // 2::C, C // 2::C] - fz_) > 9)
    rc = rdist[C // 2::C, C // 2::C]; cost = cost + 9 * (rc < 16) + 1.5 * (rc < 40)
    POI = {
        'waterfall': (-566, 6), 'glacier': (-1500, -250), 'basalt': (1190, -60),
        'start': (120, 120), 'gate': (560, -250), 'cape': (1090, -980), 'beach': (1210, 330), 'forest': (120, 1150),
        'southpeak': (-560, 1480), 'lakeside': (-420, 590), 'falls': (-1240, -60), 'pass': (-1650, -900),
        'ridge': (-700, -1180), 'northwood': (130, -900), 'ford': (400, 640), 'delta': (1010, 860), 'snow': (-1800, 700),
        'lakenorth': (-420, 60), 'westmeadow': (-1080, 420),
    }
    POI |= {'geyser': (-160.0, -508.0), 'lavender': (fx_, fz_), 'birch': (BIRCH[0], BIRCH[1]), 'volcano': tuple(up_vol[-1]), 'volcfoot': foot, 'sky': tuple(up_sky[-1]), 'skyfoot': SKY}
    # places on the shore are found on the finished coastline
    on = lambda z, d: (float(np.where(sd[int(z) + HALF, HALF + 700:] <= d)[0][0] + 700), float(z))
    POI |= {'surf': on(430, 46), 'blacksand': on(1020, 46), 'palmbay': on(1760, 46), 'cape': on(-980, 46)}
    P_ = spline(FJORD, 1.0); m_ = P_[np.argmin(np.abs(P_[:, 0] - 1060))]; col_ = fq[int(m_[1]) + HALF:, int(m_[0]) + HALF]
    POI |= {'fjordmouth': (float(m_[0]), float(m_[1] + np.where(col_ > 22)[0][0])), 'fjordhead': (-300.0, -1635.0)}
    POI |= {'iceroad': RING[3]}; road = spline(RING, 1.0); roads = []
    shore_cost = cost + 5 * ss(16, 42, np.abs(np.where(fq < 300, sd - 22, sd - 48)[C // 2::C, C // 2::C]))
    links = [('start', 'gate'), ('gate', 'cape'), ('gate', 'beach'), ('beach', 'delta'), ('delta', 'ford'), ('ford', 'start'),
             ('ford', 'forest'), ('forest', 'southpeak'), ('southpeak', 'lakeside'), ('lakeside', 'ford'), ('start', 'lakenorth'),
             ('lakenorth', 'falls'), ('falls', 'pass'), ('pass', 'ridge'), ('ridge', 'northwood'), ('northwood', 'cape'),
             ('northwood', 'start'), ('falls', 'westmeadow'), ('westmeadow', 'lakeside'), ('westmeadow', 'snow'), ('snow', 'southpeak'),
             ('forest', 'delta'), ('lakenorth', 'waterfall'), ('falls', 'glacier'), ('gate', 'basalt'), ('basalt', 'beach'),
             ('ridge', 'fjordhead'), ('fjordhead', 'fjordmouth'), ('fjordmouth', 'cape'), ('cape', 'basalt'), ('beach', 'surf'),
             ('surf', 'blacksand'), ('delta', 'blacksand'), ('blacksand', 'palmbay'), ('palmbay', 'forest'),
             ('geyser', 'start'), ('geyser', 'ridge'), ('forest', 'lavender'), ('lavender', 'birch'), ('birch', 'southpeak'), ('lavender', 'palmbay'), ('southpeak', 'volcfoot'), ('volcfoot', 'westmeadow'), ('skyfoot', 'ridge')]
    paved_links = {('cape', 'basalt'): .72, ('start', 'lakenorth'): .93}
    shore_links = {('fjordhead', 'fjordmouth'), ('fjordmouth', 'cape'), ('cape', 'basalt'), ('surf', 'blacksand'), ('blacksand', 'palmbay')}
    trails = []
    for a, b in links:
        ids = _astar(shore_cost if (a, b) in shore_links else cost, hc, to(POI[a]), to(POI[b]), float(C), 260.0)
        p = np.stack([(ids % n) * C + C / 2 - HALF, (ids // n) * C + C / 2 - HALF], 1)
        p[0], p[-1] = POI[a], POI[b]; p = unknot(p)
        if len(p) < 6: p = np.array([np.array(POI[a]) + (np.array(POI[b]) - POI[a]) * t for t in np.linspace(0, 1, 8)])   # next door
        L = spline(p, 1.0, smooth=len(p) * (40.0 if (a, b) in paved_links else 9.0))
        d = np.hypot(*(L[:, None] - road[None, ::2]).transpose(2, 0, 1)); w = ss(26, 14, d.min(1))[:, None]; L = L * (1 - w) + road[::2][d.argmin(1)] * w   # trails run along the asphalt instead of beside it
        if (a, b) == ('snow', 'southpeak'):                  # one road serves the peak: go down the way up, and part from it below
            up = trails[links.index(('westmeadow', 'snow'))][::-1]; d = np.hypot(*(L[:, None] - up[None]).transpose(2, 0, 1)); i = np.flatnonzero((d.min(1) < 22) & (np.hypot(*(L - POI['snow']).T) < 420))[-1]; j = d[i].argmin()
            J = nd.gaussian_filter1d(np.concatenate([up[:j + 1], L[i + 1:]]), 5, axis=0, mode='nearest'); near = ss(30, 12, np.abs(np.arange(len(J)) - j))[:, None]; L = np.concatenate([up[:j + 1], L[i + 1:]]) * (1 - near) + J * near; log('peak road shared for', j, 'm')
        L = L[np.r_[True, np.hypot(*np.diff(L, axis=0).T) > .2]]; trails.append(L)
        if (a, b) in paved_links: roads.append(L[:int(len(L) * paved_links[a, b])])
        for x, z in L[::4]:                              # later links prefer to join existing trails
            i, j = to((x, z)); i, j = max(0, min(n-1, i)), max(0, min(n-1, j)); cost[i, j] *= .72; shore_cost[i, j] *= .72
    trails.insert(0, road); roads.insert(0, road); trails += [up_sky, up_vol]; roads.append(up_sky)
    log('trails', len(trails), sum(len(t) for t in trails), 'm')
    tdist = np.full((N, N), 1e9, np.float32); th = np.zeros((N, N), np.float32); ts = np.zeros((N, N), np.float32); extra = np.zeros((N, N), np.float32)
    lookout(h)                                               # once before the roads, so that the volcano road climbs to it, and once after
    hs = nd.gaussian_filter(h, 3)
    for i, L in enumerate(trails):
        paved_ = any(len(L) >= len(R) and np.array_equal(L[:len(R)], R) for R in roads); y = nd.gaussian_filter1d(sample(hs, L[:, 0], L[:, 1]), 26 if paved_ else 11, mode='nearest')
        fordp = sample(q, L[:, 0], L[:, 1]) < 1.7            # meet the river at water level, then ramp out of it
        near = ss(16, 6, sample(tdist, L[:, 0], L[:, 1])); y = y * (1 - near) + sample(th, L[:, 0], L[:, 1]) * near  # join earlier trails at their height
        lo_, up_ = y.copy(), y.copy()                        # limit the grade half by cutting, half by filling
        for k in range(1, len(y)): lo_[k] = min(lo_[k], lo_[k - 1] + .25); up_[k] = max(up_[k], up_[k - 1] - .25)
        for k in range(len(y) - 2, -1, -1): lo_[k] = min(lo_[k], lo_[k + 1] + .25); up_[k] = max(up_[k], up_[k + 1] - .25)
        y = (lo_ + up_) / 2
        y = np.where(fordp, sample(rlev, L[:, 0], L[:, 1]) - .3, y)
        for k in range(1, len(y)): y[k] = min(y[k], y[k - 1] + .27)
        for k in range(len(y) - 2, -1, -1): y[k] = min(y[k], y[k + 1] + .27)
        y = nd.gaussian_filter1d(y, 4, mode='nearest')
        e = np.pad(L, ((9, 9), (0, 0)), mode='edge'); a_, b_ = e[9:-9] - e[:-18], e[18:] - e[9:-9]; bend = np.abs(np.arctan2(a_[:, 0] * b_[:, 1] - a_[:, 1] * b_[:, 0], (a_ * b_).sum(1)))   # the bed widens in tight bends
        D, V = raster(L, [y, np.arange(len(L)), nd.gaussian_filter1d(nd.maximum_filter1d(3.2 * ss(.35, 1.0, bend), 15), 5)], 14)
        # where trails meet, average heights so junctions stay smooth
        both = (D < 14) & (tdist < 14)
        ww = ss(14, 0, D); wo = ss(14, 0, tdist)
        th = np.where(both, (V[0] * ww + th * wo) / np.maximum(ww + wo, 1e-3), np.where(D < 14, V[0], th))
        m = D < tdist; ts[m] = V[1][m]; extra[m] = V[2][m]; tdist = np.minimum(tdist, D)
    pd, pv = raster(np.concatenate(roads), [np.concatenate([nd.gaussian_filter1d(sample(th, R[:, 0], R[:, 1]), 18, mode='nearest') for R in roads])], 14); k = ss(11, 4.5, pd); th = th * (1 - k) + pv[0] * k   # asphalt decides the height where dirt tracks join it
    paved = ss(4.6, 3.6, pd); extra = np.maximum(extra, 2.6 * ss(12, 6, pd)); extra = np.maximum(extra, 1.8 * ss(330, 250, np.hypot(X1f - GENTLE[0][0], Z1f - GENTLE[0][1])))  # a wider shelf up to the peak
    width = 2.5 + .7 * fbm(X1, Z1, 60, 2, 33, False)
    f = ss(8.5, 2.4, tdist - extra)
    # keep the river bed: fords are shallow rather than filled in
    ford = ss(1.7, 1.0, q) * (lake_mask > 1)
    tgt = th * (1 - ford) + np.maximum(rlev - .38, h) * ford
    h = h * (1 - f) + tgt * f
    trail = ss(1.35, .75, tdist / width)
    wet = np.clip(ss(55, 8, rdist) * .8 + ss(1.5, 1.05, lake_mask) * .7 + ss(.1, .5, fbm(X1, Z1, 240, 3, 55, False)) * .9, 0, 1)
    ruts = np.exp(-((tdist - .85) / .24) ** 2)
    bumps = fbm(X1, Z1, 7, 3, 35, False)
    h -= trail * (1 - paved) * (1 - ford) * (ruts * (.05 + .2 * wet) + bumps * (.05 + .13 * wet))
    # mud holes and moguls: something for the suspension to do
    mogul = ss(.25, .5, fbm(X1, Z1, 300, 2, 36, False))
    h += trail * (1 - paved) * (1 - ford) * mogul * .15 * np.sin(ts * .75) * np.where(np.sin(ts * .19) > 0, 1, .4)
    for _ in range(6):                                       # soften the steps left where legs of different height meet
        bad = [L[::4][:-1][np.abs(np.diff(sample(h, L[::4, 0], L[::4, 1]))) / 4 > .36] for L in trails]; bad = np.concatenate(bad)
        if not len(bad): break
        D, _v = raster(bad, [np.zeros(len(bad))], 18); k = ss(17, 5, D); h = (h * (1 - k) + nd.gaussian_filter(h, 5) * k).astype(np.float32)
    log('steps left', len(bad))
    w_, out_ = lookout(h); tdist[w_] = np.minimum(tdist[w_], out_)
    for i, L in enumerate(roads): L = L[::2]; np.concatenate([L, nd.gaussian_filter1d(sample(nd.gaussian_filter(h, 1), L[:, 0], L[:, 1]), 2)[:, None]], 1).astype('<f4').tofile(f'{out}/road{i}.bin')
    # ---- ice cave: a passage right through the glacier. The cut is made here, scripts/places.gd puts the vault over it
    cave = spline([(-1690, -60), (-1700, -160), (-1728, -260), (-1765, -340), (-1752, -420), (-1715, -500), (-1692, -590), (-1668, -690)]); n_ = len(cave)
    y = nd.gaussian_filter1d(np.minimum(sample(nd.gaussian_filter(bed, 6), cave[:, 0], cave[:, 1]), sample(h, cave[:, 0], cave[:, 1])), 22, mode='nearest'); s = np.arange(n_)
    e0, e1 = sample(h, cave[[0, -1], 0], cave[[0, -1], 1]); y = y + (e0 - y[0]) * ss(40, 0, s) + (e1 - y[-1]) * ss(n_ - 40, n_, s)
    for k in range(1, n_): y[k] = np.clip(y[k], y[k - 1] - .2, y[k - 1] + .2)
    y = nd.gaussian_filter1d(y, 5, mode='nearest'); lid = [sample(h, cave[:, 0] + o * np.gradient(cave[:, 1]), cave[:, 1] - o * np.gradient(cave[:, 0])) for o in np.linspace(-11, 11, 12)]
    D, V = raster(cave, [y], 16); cave_d = D; f = ss(7.6, 6.4, D); h = (h * (1 - f) + (V[0] + .05 * fbm(X1, Z1, 5, 3, 136, False)) * f).astype(np.float32)
    trail = np.maximum(trail, ss(3.4, 2.2, D) * .8); tdist = np.minimum(tdist, D); ice = ice * (1 - .75 * ss(6.6, 5.4, D))
    np.concatenate([cave, y[:, None], np.stack(lid, 1)], 1).astype('<f4').tofile(f'{out}/cave.bin'); log('ice cave', n_, 'm; ice above the floor', (lid[6] - y)[::30].round(1))
    for a, b in (('cave_s', cave[0]), ('cave_n', cave[-1])):          # join it to the nearest trail
        o = min((L[np.argmin(np.hypot(*(L - b).T))] for L in trails), key=lambda q: np.hypot(*(q - b))); L = np.stack([np.linspace(b[i_], o[i_], max(int(np.hypot(*(o - b))), 8)) for i_ in (0, 1)], 1); log('  ', a, 'joins', o.round(), len(L), 'm')
        yy = nd.gaussian_filter1d(sample(nd.gaussian_filter(h, 3), L[:, 0], L[:, 1]), 9, mode='nearest'); yy[0], yy[-1] = sample(h, [b[0], o[0]], [b[1], o[1]]); D, V = raster(L, [yy], 14); f = ss(8.5, 2.4, D); h = (h * (1 - f) + V[0] * f).astype(np.float32); trail = np.maximum(trail, ss(1.35, .75, D / width)); tdist = np.minimum(tdist, D); trails.append(L)
    trails.append(cave); POI['icecave'] = tuple(cave[n_ // 2]); hot *= ss(6, 9, tdist)
    field *= ss(2.6, 4.2, tdist); log('carved')
    del th, ts, extra, tgt, ruts, bumps, mogul, ford, pd, pv, hs, soft, width, rdist, X1f, Z1f, D, V      # room for the masks

    # ---- masks
    gz, gx = np.gradient(nd.gaussian_filter(h, 1.2))
    k = ss(8.0, 7.0, cave_d); gx, gz = gx * (1 - k), gz * (1 - k); slope = np.hypot(gx, gz)   # the walls of the cut must not tilt the light on the cave's floor
    fl = nd.zoom(nd.gaussian_filter(np.log1p(flow), 1.0), 2, order=1, mode='nearest', grid_mode=True)
    water = np.maximum.reduce([np.where(q < 1.5, rlev, -99), np.where(lake_mask < 1.25, lev, -99), np.zeros_like(h)])
    under = h < water + .06
    fn = fbm(X1, Z1, 420, 4, 51, False) + .35 * fbm(X1, Z1, 60, 3, 52, False)
    treeline = 235 + 50 * fn
    bush_ = ss(420, 300, fq) * ss(BENCH - 6, BENCH + 12, fq)   # rain forest clings to the fjord's walls
    forest = np.maximum(ss(-.12, .22, fn) * ss(.75, .5, slope), bush_ * ss(1.55, 1.05, slope) * ss(-.35, .05, fbm(X1, Z1, 130, 4, 107, False)) * .8) * ss(0, -60, h - treeline) * ss(5, 14, h) * (1 - .92 * lava) * (1 - ice)
    gate = POI['gate']; forest = np.maximum(forest * (1 - ss(BIRCH[2] + 50, BIRCH[2], bd)), birch * .62 * ss(.75, .5, slope)); wild = (1 - ash) * (1 - ss(.02, .2, geo)) * ss(-1, 7, e_)
    forest *= wild; assert forest.max() > .5, 'no forest'
    clear = ss(60, 150, np.hypot(X1 - gate[0], Z1 - gate[1])) * ss(35, 90, np.hypot(X1 - POI['start'][0], Z1 - POI['start'][1]))
    # open view corridor from the stone gate and the start towards the bay
    corr = ss(90, 220, np.abs(Z1 - (gate[1] + (X1 - gate[0]) * .12))) + ss(0, -120, X1 - 80)
    forest *= clear * np.clip(corr, .06, 1) * ss(4, 9, tdist) * (1 - ss(1.25, 1.1, lake_mask)) * ss(1.6, 2.6, q) * np.maximum(ss(40, 100, sd), ss(300, 200, fq))
    pebble = np.maximum(ss(2.1, 1.25, q) * ss(6, 1.5, h - rlev), ss(1.2, 1.08, lake_mask))
    mask = np.stack([trail, wet, forest, np.maximum(pebble, ss(.62, 1, fl / 5.5) * .45)], -1)
    M2 = (np.clip(mask[::2, ::2] * .25 + mask[1::2, ::2] * .25 + mask[::2, 1::2] * .25 + mask[1::2, 1::2] * .25, 0, 1) * 255).astype(np.uint8)

    # ---- placement
    def place(step, prob, seed):
        g = np.random.default_rng(seed); c = np.arange(-HALF + step, HALF - step, step)
        x, z = np.meshgrid(c, c); x = (x + g.uniform(-.48, .48, x.shape) * step).ravel(); z = (z + g.uniform(-.48, .48, z.shape) * step).ravel()
        i, j = np.clip((z + HALF).astype(int), 0, N-1), np.clip((x + HALF).astype(int), 0, N-1)
        ok = (g.random(len(x)) < prob[i, j]) & ~under[i, j]
        x, z = x[ok], z[ok]
        return x, z, sample(h, x, z), g
    counts = {}
    def save(name, x, y, z, s, r, kind, tilt=None):
        # MultiMesh-ready 3x4 transforms sorted by (64 m chunk, kind) plus an offset table
        kinds = int(kind.max()) + 1; nc = N // 64
        cid = np.clip((z + HALF) // 64, 0, nc - 1).astype(int) * nc + np.clip((x + HALF) // 64, 0, nc - 1).astype(int)
        key = cid * kinds + kind.astype(int); o = np.argsort(key, kind='stable'); x, y, z, s, r = (np.asarray(q)[o] for q in (x, y, z, s, r))
        g = np.random.default_rng(len(x)); tx, tz = (g.uniform(-1, 1, (2, len(x))) * (tilt or 0))
        c, d = np.cos(r) * s, np.sin(r) * s
        B = np.stack([c, tx * s, d, x, -d * tz - c * tx, s, c * tz - d * tx, y, -d, -tz * s * 0 + 0 * s, c, z], 1)
        B[:, 9] = -tz * s
        B.astype('<f4').tofile(f'{out}/{name}.bin')
        np.r_[0, np.cumsum(np.bincount(key, minlength=nc * nc * kinds))].astype('<i4').tofile(f'{out}/{name}.idx')
        counts[name] = kinds; log(name, len(x), 'kinds', kinds)
    # conifers higher and in the cores, broadleaf low and on the edges
    broad = .42 * ss(150, 40, h + 90 * fbm(X1, Z1, 300, 3, 58, False))
    x, z, y, g = place(5.2, forest * .8, 1)
    i, j = (z + HALF).astype(int), (x + HALF).astype(int)
    b = g.random(len(x)) < np.maximum(broad[i, j] * (1.15 - .75 * forest[i, j]), birch[i, j] * 5)
    kind = np.where(b, 3 + g.integers(0, 3, len(x)), g.integers(0, 3, len(x))); kind = np.where(birch[i, j] > .1, 3 + kind % 2, kind)
    s = g.uniform(.7, 1.25, len(x)) * (1 - .5 * ss(130, 250, y))
    save('trees', x, y - .15, z, s, g.uniform(0, 6.283, len(x)), kind)
    # scattered lone trees in meadows
    x2, z2, y2, g = place(34, wild * (1 - birch) * (1 - forest) * ss(.45, .3, slope) * ss(6, 9, tdist) * ss(5, 12, h) * ss(230, 170, h) * (1 - ice) * .3 * ss(40, 80, np.hypot(X1 - gate[0], Z1 - gate[1])) * ss(1.7, 2.6, q) * (lake_mask > 1.2), 2)
    k2 = np.where(g.random(len(x2)) < .35, 3 + g.integers(0, 3, len(x2)), g.integers(0, 3, len(x2)))
    _lone_s = g.uniform(.75, 1.3, len(x2))
    save('lone', x2, y2 - .15, z2, _lone_s, g.uniform(0, 6.283, len(x2)), k2)
    pb = wild * (.30 * ss(.05, .5, forest) * ss(1.0, .5, forest) + .06 + .1 * forest) * ss(.7, .5, slope) * ss(4, 6.5, tdist) * ss(3.5, 8, h) * ss(250, 180, h) * (1 - ice) * ss(1.3, 1.9, q)
    # billboards for every tree, plus woods on the backdrop hills around the map
    X_, Y_, Z_, S_, K_ = [np.concatenate(q) for q in ((x, x2), (y, y2), (z, z2), (s, _lone_s), (kind, k2))]
    fg = np.random.default_rng(9); fx, fz = fg.uniform(-4600, 3300, (2, 330000)); fy = nd.map_coordinates(far, [(fz + 8192) / 8, (fx + 8192) / 8], order=1)
    fgz, fgx = np.gradient(far, 8.0); fs = nd.map_coordinates(np.hypot(fgx, fgz), [(fz + 8192) / 8, (fx + 8192) / 8], order=1)
    fnn = fbm(fx[None], fz[None], 420, 4, 51, False)[0]
    ok = (np.maximum(np.abs(fx), np.abs(fz)) > HALF + 6) & (fy > 6) & (fy < 240 + 50 * fnn) & (fs < .75) & (fnn > -.12)
    fx, fz, fy = fx[ok], fz[ok], fy[ok]; fk = np.where(fg.random(len(fx)) < .3 * ss(150, 40, fy), 3 + fg.integers(0, 3, len(fx)), fg.integers(0, 3, len(fx)))
    X_, Y_, Z_, S_, K_ = [np.concatenate(q) for q in ((X_, fx), (Y_, fy - .5), (Z_, fz), (S_, fg.uniform(.9, 1.5, len(fx))), (K_, fk))]
    cell = np.floor((np.stack([X_, Z_]) + 4608) / 256).astype(int).clip(0, 35); key = cell[1] * 36 + cell[0]; o = np.argsort(key, kind='stable'); zz = np.zeros(len(o))
    np.stack([S_[o], zz, zz, X_[o], zz, S_[o], zz, Y_[o], zz, zz, S_[o], Z_[o], K_[o], fg.random(len(o)), zz, zz], 1).astype('<f4').tofile(f'{out}/billboards.bin')
    np.r_[0, np.cumsum(np.bincount(key, minlength=36 * 36))].astype('<i4').tofile(f'{out}/billboards.idx'); log('billboards', len(o))
    grove = ss(-.10, .22, fbm(X1, Z1, 95, 3, 109, False)) * ss(18, 30, sd) * ss(170, 80, sd) * ss(350, 800, Z1) * ss(5, 8, tdist) * ss(.6, .4, slope) * ss(1.7, 2.6, q)
    x, z, y, g = place(9, grove * .75, 8); save('palms', x, y - .1, z, g.uniform(.75, 1.2, len(x)), g.uniform(0, 6.283, len(x)), g.integers(0, 3, len(x)))
    x, z, y, g = place(6.5, pb, 3); save('bushes', x, y - .05, z, g.uniform(.6, 1.5, len(x)), g.uniform(0, 6.283, len(x)), g.integers(0, 2, len(x)))
    x, z, y, g = place(3.6, forest * .5 * ss(3.2, 5, tdist), 4); save('ferns', x, y, z, g.uniform(.7, 1.7, len(x)), g.uniform(0, 6.283, len(x)), g.integers(0, 4, len(x)))
    rockp = (1 - ice) * ss(.1, .0, hot) * (1 - ss(.02, .2, geo)) * ss(-1, 4, e_) * (.10 * ash * ss(.3, .5, fbm(X1, Z1, 60, 3, 137, False) + .3) + .02 + .5 * ss(.45, .8, slope) + .25 * ss(1.0, 1.4, q) * ss(2.6, 1.7, q) + .12 * ss(180, 300, h) + .16 * lava + .10 * ss(3, 1, h) * ss(.05, .3, fbm(X1, Z1, 160, 2, 108, False) + .5 * ss(120, 40, fq))) * ss(4.0, 6.5, tdist)
    x, z, y, g = place(8, rockp, 5); s = np.clip(g.lognormal(-.35, .55, len(x)), .25, 3.2)
    save('rocks', x, y - .12 * s, z, s, g.uniform(0, 6.283, len(x)), g.integers(0, 8, len(x)), .28)
    cl = (1 - ash) * ss(.75, 1.1, nd.gaussian_filter(slope, 4)) * ss(14, 22, tdist)
    x, z, y, g = place(30, cl * .5, 6); i, j = (z + HALF).astype(int), (x + HALF).astype(int)
    seat_cliffs(out, h, x, z, g, sample); counts["cliffs"] = 2
    x, z, y, g = place(26, forest * .35 * ss(6, 9, tdist), 7); save('logs', x, y + .1, z, g.uniform(.8, 1.7, len(x)), g.uniform(0, 6.283, len(x)), g.integers(0, 2, len(x)))

    # ---- basalt columns: hexagonal prisms along the escarpment, by the sea and as sea stacks
    g = np.random.default_rng(21); col = []
    at_ = lambda x, z: float(sample(h, [x], [z])[0])
    def prism(x, z, top, bot, rad): col.append((x, z, top, bot, rad))
    def hexes(x0, x1, z0, z1, rad):
        dx, dz = rad * 1.74, rad * 1.5; a = [(x0 + (i + .5 * (j % 2)) * dx, z0 + j * dz) for j in range(int((z1 - z0) / dz)) for i in range(int((x1 - x0) / dx))]
        return np.array(a)
    q_ = hexes(FX - 300, FX + 300, -90, 60, .95); fz_ = nd.map_coordinates(face, [q_[:, 1] + HALF, q_[:, 0] + HALF], order=1); d_ = fz_ - q_[:, 1]
    for (x, z), d in zip(q_[(d_ > -2.6) & (d_ < 3.6)], d_[(d_ > -2.6) & (d_ < 3.6)]):
        up_ = at_(x, z + d - 11); lo = at_(x, z + d + 9)
        if up_ - lo < 10 or abs(x - FX) < 3.4: continue
        n_ = float(fbm(np.array([[x]]), np.array([[z]]), 9.0, 2, 61, False)[0, 0]); big = float(fbm(np.array([[x]]), np.array([[z]]), 55.0, 3, 62, False)[0, 0])
        if big < -.02 + .25 * n_: continue                    # bare, mossy rock shows between groups of columns
        prism(x, z, up_ - .2 - (up_ - lo) * np.clip((1.2 - d) / 3.8, 0, 1) ** 1.5 * (.65 + 1.3 * n_) - g.uniform(0, 1.3) - 16 * max(0, .16 - big) * (1 + n_), lo - 3, .97 * g.uniform(.93, 1.05))
    def stack(cx, cz, R, H, rad, lean=0):
        a = hexes(cx - R, cx + R, cz - R, cz + R, rad)
        for x, z in a:
            t = np.hypot(x - cx, (z - cz) * 1.25) / R
            if t < 1: b_ = at_(x, z); prism(x, z, b_ + H * (1 - t ** 1.3) * g.uniform(.72, 1.05) + .4, b_ - 3, rad)
    for cx, cz, R, H in ((1418, 118, 15, 58), (1452, 146, 11, 40), (1396, 160, 8, 24), (1476, 128, 7, 30)): stack(cx, cz, R, H, .9)
    bx, bz = POI['basalt']
    for i in range(7): t_ = i / 6 * 2 - 1; stack(bx + 34 + 7 * t_ * t_, bz + 30 * t_, 9, 11 + 5 * np.sin(i * 1.9) + 6 * (1 - t_ * t_), .8)
    c_ = np.array(col); np.stack([c_[:, 4], 0 * c_[:, 0], 0 * c_[:, 0], c_[:, 0], 0 * c_[:, 0], c_[:, 2] - c_[:, 3], 0 * c_[:, 0], c_[:, 3], 0 * c_[:, 0], 0 * c_[:, 0], c_[:, 4], c_[:, 1]], 1).astype('<f4').tofile(f'{out}/columns.bin'); log('columns', len(c_))
    fall_top = float(river[2][1][-1]); fall_low = float(river[3][1][0]); fall = [FX, fall_top, float(river[2][0][-1, 1]), fall_low, float(river[3][0][0, 1])]; log('waterfall', fall)

    # ---- river ribbons: x y z, u(across) v(along) speed
    rv = []
    for L, lv, w in river:
        L, lv, w = L[::3], lv[::3], w[::3] * 1.5
        t = np.gradient(L, axis=0); t /= np.hypot(*t.T)[:, None]; nrm = np.stack([-t[:, 1], t[:, 0]], 1)
        sp = np.clip(-np.gradient(lv, 3.0) * 9, 0, 1)
        rows = [np.stack([L[:, 0] + nrm[:, 0] * w * c, lv, L[:, 1] + nrm[:, 1] * w * c, np.full(len(L), c * .5 + .5), np.arange(len(L)) * 3.0, sp], 1) for c in np.linspace(-1, 1, 9)]
        rv.append(np.stack(rows, 1).astype('<f4'))
    M3 = np.stack([lava, ice, hot, np.maximum(ss(420, 760, Z1) * ss(320, 200, sd), paved * (Z1 < 400))], -1)[1::2, 1::2]; (np.clip(M3, 0, 1) * 255).astype(np.uint8).tofile(f'{out}/mask2.bin')
    M4 = np.stack([ash, geo, field, birch], -1)[1::2, 1::2]; (np.clip(M4, 0, 1) * 255).astype(np.uint8).tofile(f'{out}/mask3.bin')
    for i, a in enumerate(rv): a.tofile(f'{out}/river{i}.bin')
    pool = np.zeros_like(h)
    for x, y, z, r in pools: pool = np.where((np.hypot(X1 - x, Z1 - z) < r * 1.05), y, pool)
    wl = np.where((q < 1.5) & (lake_mask > 1.0), rlev, np.where(lake_mask < 1.3, lev, pool))[::4, ::4]
    np.where((q < 1.5) | (lake_mask < 1.3) | (h < .5) | (pool > 0), np.maximum(wl[..., None].repeat(1, -1)[..., 0].repeat(4, 0).repeat(4, 1), 0), -999)[2::4, 2::4].astype('<f4').tofile(f'{out}/water_level.bin')

    # distance to the waterline (sea, fjord or lake) and how much ocean swell reaches it: the water shader builds surf from this
    inl = lake_mask < 1.2; wet_ = nd.gaussian_filter(np.where(inl, h < lev, h < 0).astype(np.float32)[::2, ::2], 1.0) > .5
    sw = nd.gaussian_filter((nd.distance_transform_edt(~wet_) - nd.distance_transform_edt(wet_)).astype(np.float32) * 2, 1.2)
    swell = np.where(inl, 0, np.where(fq < 220, ss(.72, .97, ft), 1.0))[::2, ::2]
    np.stack([sw, nd.gaussian_filter(swell.astype(np.float32), 12)], -1)[::2, ::2].astype('<f2').tofile(f'{out}/shore.bin')
    h.astype('<f4').tofile(f'{out}/height.bin'); M2.tofile(f'{out}/mask.bin')
    # sink the backdrop slightly under the detailed map
    ins = np.maximum(np.abs(X), np.abs(Z)) < HALF - 20
    far[ins] = -60; (far_ice * 255).astype(np.uint8).tofile(f'{out}/far_ice.bin')
    far[::1, ::1].astype('<f4').tofile(f'{out}/far.bin')
    nrm = np.stack([-gx, -gz], -1) / np.sqrt(1 + slope ** 2)[..., None]
    ((nrm * .5 + .5) * 255 + .5).astype(np.uint8).tofile(f'{out}/normal.bin')
    b = h.reshape(32, 128, 32, 128); np.stack([b.min((1, 3)), b.max((1, 3))], -1).astype('<f4').tofile(f'{out}/bounds.bin')
    info = dict(size=N, kinds=counts, far_size=FAR_N, far_cell=FAR_CELL, lake=dict(x=lx, z=lz, level=lev),
                river_rows=[len(a) for a in rv], river_cols=9, fall=fall, roads=len(roads), lava_path=LAVA_PATH, lookout=LOOKOUT, springs=pools, geyser=[GEYSER[0], float(h[int(GEYSER[1]) + HALF, int(GEYSER[0]) + HALF]), GEYSER[1]], volcano=[VOLCANO[0], LAVA_Y, VOLCANO[1]],
                poi={k: [float(a), float(sample(h, [a], [b])[0]), float(b)] for k, (a, b) in POI.items()},
                trails=[[[round(float(x), 1), round(float(z), 1)] for x, z in L[::8]] for L in trails])
    json.dump(info, open(f'{out}/info.json', 'w'))
    log('saved; poi heights', {k: round(v[1]) for k, v in info['poi'].items()})
    grade = np.concatenate([np.abs(np.diff(sample(h, L[::10, 0], L[::10, 1]))) / 10 for L in trails])
    log('trail grade p50/p95/max', np.percentile(grade, [50, 95, 100]).round(2))
    for i, L in enumerate(trails):
        g = np.abs(np.diff(sample(h, L[::4, 0], L[::4, 1]))) / 4; w = np.where(g > .45)[0]
        if len(w): log('  steep trail', i, 'metres', len(w) * 4, 'max', g.max().round(2), 'at', L[::4][w[:3]].astype(int).tolist())
    if preview:
        from PIL import Image
        col = np.zeros((N, N, 3), np.float32); col[:] = (.42, .5, .22)
        col = col * (1 - forest[..., None] * .7)
        rk = ss(.6, .85, slope)[..., None]; col = col * (1 - rk) + np.array([.45, .43, .4], np.float32) * rk
        sn = (ss(240, 310, h + 30 * fn) * ss(1.1, .8, slope))[..., None]; col = col * (1 - sn) + sn * .95
        col = col * (1 - trail[..., None]) + np.array([.62, .45, .28], np.float32) * trail[..., None]
        shade = np.clip(.75 - .9 * gz + .5 * gx, .25, 1.5)[..., None]; col *= shade
        col = col * (1 - ash[..., None] * .75); col = col * (1 - field[..., None]) + np.where(Z1[..., None] < FIELDS[1], np.array([.42, .28, .62], np.float32), np.array([.75, .22, .2], np.float32)) * field[..., None]; k = ss(.2, .5, geo)[..., None]; col = col * (1 - k) + np.array([.8, .68, .48], np.float32) * k; k = birch[..., None] * .5; col = col * (1 - k) + np.array([.85, .66, .12], np.float32) * k
        col[under] = (.1, .35, .5); col = np.where(hot[..., None] > .5, np.array([1.0, .35, .05], np.float32), col); col = np.where(pool[..., None] > 0, np.array([.05, .55, .7], np.float32), col)
        im = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)); im.save(f'{out}/map.jpg', quality=88)
        im.resize((1400, 1400)).save(preview)
        F = far.copy(); F[ins] = nd.zoom(h, .125, order=1)[:1, :1].mean()
        g1, g2 = np.gradient(F, 8.0); s = np.clip(.7 - .8 * g1 + .5 * g2, .1, 1.4)
        Image.fromarray((np.where(F < 0, .2, s * np.clip(.35 + F / 1500, 0, 1)) * 255).clip(0, 255).astype(np.uint8)).resize((900, 900)).save(preview.replace('.png', '_far.png'))


if __name__ == '__main__':
    a = sys.argv[1:]
    main(a[0], a[a.index('--preview') + 1] if '--preview' in a else None)
