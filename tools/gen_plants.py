"""Builds trees, bushes, grass, flowers, rocks and the stone circle. Run inside Blender:
  blender -b --python gen_plants.py -- <scan model dir> <leaf texture dir> <out assets dir>
Vertex colour: r = wind weight, g = ambient occlusion, b = random (flowers: rgb = petal colour)."""
import bpy, math, os, sys
import numpy as np
from mathutils import noise, Vector

MDL, LEAF, OUT, *ONLY = sys.argv[sys.argv.index('--') + 1:]   # a fourth argument 'palms' rebuilds only the palms
rng = np.random.default_rng(5)
V = lambda *a: np.array(a, float)
unit = lambda v: v / (np.linalg.norm(v) + 1e-9)


class M:
    """y-up mesh builder"""
    def __init__(s): s.v, s.n, s.uv, s.c, s.f, s.m = [], [], [], [], [], []

    def add(s, v, n, uv, c, f, mat):
        o = len(s.v); s.v += list(v); s.n += list(n); s.uv += list(uv); s.c += list(c)
        s.f += [tuple(i + o for i in q) for q in f]; s.m += [mat] * len(f)

    def tube(s, pts, rad, sides, mat, vscale=1.0, wind=(0, .2), ao=(1, 1), cap=False):
        pts = np.asarray(pts, float); v, n, uv, c, f = [], [], [], [], []; L = 0
        for i, p in enumerate(pts):
            t = unit(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
            a = unit(np.cross(t, V(0, 0, 1) if abs(t[2]) < .9 else V(1, 0, 0))); b = np.cross(t, a)
            if i: L += np.linalg.norm(p - pts[i - 1])
            k = i / (len(pts) - 1)
            for j in range(sides + 1):
                th = 2 * math.pi * j / sides; d = a * math.cos(th) + b * math.sin(th)
                v.append(p + d * rad[i]); n.append(d); uv.append((j / sides * max(1, round(rad[0] * 6)), L * vscale))
                c.append((wind[0] + (wind[1] - wind[0]) * k, ao[0] + (ao[1] - ao[0]) * k, 0))
        w = sides + 1
        for i in range(len(pts) - 1):
            for j in range(sides): f.append((i*w+j, i*w+j+1, (i+1)*w+j+1, (i+1)*w+j))
        s.add(v, n, uv, c, f, mat)

    def card(s, base, d, side, length, width, bend, nrm, wind, ao, mat, segs=2, rnd=0.0):
        """leaf spray: base point, growth direction, side vector; bends towards -y"""
        d, side = unit(d), unit(side); p = np.array(base, float); v, n, uv, c, f = [], [], [], [], []
        for i in range(segs + 1):
            t = i / segs
            for u in (0, 1):
                q = p + side * (u - .5) * width; v.append(q); n.append(nrm(q)); uv.append((u, t))
                c.append((wind * (.5 + .5 * t), ao(q), rnd))
            p = p + d * length / segs; d = unit(d + V(0, -bend / segs, 0))
        for i in range(segs): f.append((i*2, i*2+1, i*2+3, i*2+2))
        s.add(v, n, uv, c, f, mat)

    def obj(s, name, mats):
        me = bpy.data.meshes.new(name); z = lambda p: (p[0], -p[2], p[1])
        me.from_pydata([z(p) for p in s.v], [], s.f); [me.materials.append(m) for m in mats]
        me.polygons.foreach_set('material_index', s.m); me.polygons.foreach_set('use_smooth', [True] * len(s.f))
        li = [i for q in s.f for i in q]
        ul = me.uv_layers.new(name='UVMap'); ul.data.foreach_set('uv', np.array([s.uv[i] for i in li], 'f').ravel())
        ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.array([(*q, 1) for q in s.c], 'f').ravel())
        me.normals_split_custom_set_from_vertices([z(unit(q)) for q in s.n])
        o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o


def spruce(h, seed, lod, spread=.2):
    g = np.random.default_rng(seed); m = M(); ns = 9 if lod == 0 else 4; sd = 9 if lod == 0 else 5
    lean = g.uniform(-.02, .02, 2) * h
    axis = lambda t: V(lean[0] * t * t, h * t, lean[1] * t * t)
    ts = np.linspace(0, 1, ns); r0 = h * .0125
    m.tube([axis(t) - V(0, .5 if t == 0 else 0, 0) for t in ts], [r0 * (1.35 if t == 0 else 1) * (1 - t) ** .8 + .015 for t in ts], sd, 0, .5, (0, .25), (.55, .9))
    R = h * spread
    nrm = lambda q: unit(unit(V(q[0], 0, q[2]) + 1e-6) * .75 + V(0, .65, 0))
    nb = 118 if lod == 0 else 62; ph = g.uniform(0, 6)
    for i in range(nb):
        t = .10 + .88 * (i + .5) / nb; t += g.uniform(-.008, .008); th = ph + i * 2.39996 + g.uniform(-.3, .3)
        L = (R * (1 - t) ** .78 * (1 - .35 * math.exp(-((t - .1) / .06) ** 2)) + .35) * g.uniform(.72, 1.12)
        out = V(math.cos(th), 0, math.sin(th)); el = -.32 + 1.15 * t ** 1.6 + g.uniform(-.1, .1)
        d = unit(out * math.cos(el) + V(0, math.sin(el), 0)); side = np.cross(d, V(0, 1, 0))
        ao = lambda q, L=L: float(np.clip(.28 + .8 * math.hypot(q[0], q[2]) / (R * (1 - q[1] / h) ** .78 + .5), .2, 1))
        base = axis(t); P = [base + d * L * k + V(0, -.16 * L * k * k + .10 * L * k ** 3, 0) for k in np.linspace(0, 1, 5)]
        if lod == 0: m.tube(P, [.012 * L + .006] * 4 + [.004], 3, 0, .5, (.2, .5), (.4, .8))
        at = lambda k: np.array([np.interp(k, np.linspace(0, 1, 5), [p[a] for p in P]) for a in range(3)])
        rnd = g.random()
        if lod == 0:
            n = max(2, int(L / .55)); size = np.clip(L * .62, .42, 1.6)
            for j in range(n):
                k = .22 + .62 * j / n
                for sg in (-1, 1):
                    dd = unit(d * .75 + side * sg * .8 + V(0, g.uniform(-.12, .12), 0)); sv = unit(np.cross(dd, V(0, 1, 0)) + V(0, g.uniform(-1.1, 1.1), 0))
                    sz = size * (1.1 - .45 * k) * g.uniform(.8, 1.15); m.card(at(k), dd, sv, sz, sz * .85, .30, nrm, .5 + .5 * k, ao, 1, 1, rnd)
                # twigs hanging below the branch give the tree its dense, layered silhouette
                dd = unit(d * g.uniform(.25, .7) + V(0, -.75, 0) + side * g.uniform(-.35, .35)); sz = size * (1.05 - .4 * k) * g.uniform(.75, 1.1)
                m.card(at(k + .05), dd, unit(d + side * g.uniform(-.5, .5)), sz, sz * .95, .1, nrm, .5 + .5 * k, ao, 1, 1, rnd)
            m.card(at(.62), d, side + V(0, g.uniform(-.4, .4), 0), size * 1.05, size * .95, .15, nrm, 1, ao, 1, 2, rnd)
        else:
            m.card(at(.12), d, side + V(0, g.uniform(-.5, .5), 0), L * 1.02, L * .95, .22, nrm, .8, ao, 1, 1, rnd)
            m.card(at(.25), unit(d + V(0, -.45, 0)), unit(d * .8 + V(0, .5, 0)), L * .8, L * .8, .1, nrm, .8, ao, 1, 1, rnd)
    for a in (0, 1.57):
        m.card(axis(.93), V(0, 1, 0), V(math.cos(a), 0, math.sin(a)), h * .07, h * .035, 0, nrm, .6, lambda q: 1.0, 1, 1, .5)
    return m


def broadleaf(h, seed, lod, crown=(.36, .27), lean=.05, dens=1.0, size=1.0, nb=30):
    g = np.random.default_rng(seed); m = M(); a = g.uniform(0, 6.28); lx, lz = math.cos(a) * lean * h, math.sin(a) * lean * h
    wob = g.uniform(-1, 1, 4) * .012 * h
    axis = lambda t: V(lx * t + wob[0] * math.sin(t * 6), h * .93 * t, lz * t + wob[1] * math.sin(t * 5 + 1))
    ts = np.linspace(0, 1, 11 if lod == 0 else 5); r0 = h * .0135
    m.tube([axis(t) - V(0, .5 if t == 0 else 0, 0) for t in ts], [r0 * (1.4 if t == 0 else 1) * (1 - t) ** .7 + .012 for t in ts], 9 if lod == 0 else 5, 0, .45, (0, .3), (.75, .8))
    lo, wr = crown; c = axis(.5 * (1 + lo)); R = h * wr
    nrm = lambda q: unit(unit((q - c) * V(1, .7, 1)) + V(0, .45, 0))
    ao = lambda q: float(np.clip(.30 + .75 * np.linalg.norm((q - c) / V(R, h * (1 - lo) * .55, R)), .25, 1))
    prof = lambda t: math.sin(math.pi * np.clip((t - lo) / (1.04 - lo), 0, 1) ** .8) ** .7
    n = nb if lod == 0 else nb // 2
    for i in range(n):
        t = lo + (.97 - lo) * (i + .5) / n; th = i * 2.39996 + g.uniform(-.4, .4); L = max(.5, R * prof(t)) * g.uniform(.75, 1.15)
        el = g.uniform(.45, .9) + .4 * (t - lo); out = V(math.cos(th), 0, math.sin(th)); d = unit(out * math.cos(el) + V(0, math.sin(el), 0))
        P = [axis(t) + d * L * k * 1.15 + V(0, -.38 * L * k * k, 0) for k in np.linspace(0, 1, 5)]
        at = lambda k: np.array([np.interp(k, np.linspace(0, 1, 5), [p[a] for p in P]) for a in range(3)])
        if lod == 0:
            m.tube(P, [.016 * L + .008, .012 * L + .006, .008 * L + .005, .005 * L + .004, .004], 4, 0, .45, (.2, .6), (.6, .9))
            k2 = int((5 + L * 2.6) * dens)
            for j in range(k2):
                k = .25 + .75 * (j + g.random()) / k2; a = g.uniform(0, 6.28); dd = unit(d * .5 + V(math.cos(a), g.uniform(-.25, .5), math.sin(a)))
                sz = g.uniform(.75, 1.2) * size; b = at(k) + dd * g.uniform(0, .25) * L * .5
                m.card(b, dd, np.cross(dd, unit(g.normal(size=3))), sz, sz * .95, .5, nrm, .6 + .4 * k, ao, 1, 1, g.random())
        else:
            for j in range(3):
                k = .35 + .28 * j; a = g.uniform(0, 6.28); dd = unit(d * .5 + V(math.cos(a), .2, math.sin(a))); sz = 1.7 * size * g.uniform(.9, 1.2)
                m.card(at(k) - dd * sz * .3, dd, np.cross(dd, unit(g.normal(size=3))), sz, sz * .95, .3, nrm, .8, ao, 1, 1, g.random())
    return m


def bush(seed, r=1.0, n=60, size=.75):
    g = np.random.default_rng(seed); m = M()
    nrm = lambda q: unit(q * V(1, .8, 1) + V(0, .5, 0)); ao = lambda q: float(np.clip(.25 + .75 * np.linalg.norm(q) / r, .2, 1))
    for i in range(n):
        a = i * 2.4; el = math.asin(g.uniform(.05, 1)); d = V(math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el))
        sz = size * g.uniform(.8, 1.3); m.card(d * r * g.uniform(.1, .5), d, np.cross(d, unit(g.normal(size=3))), sz, sz, .35, nrm, .7, ao, 0, 1, g.random())
    return m


def grass(seed, blades, r, h, w, segs):
    g = np.random.default_rng(seed); m = M()
    for i in range(blades):
        a, q = g.uniform(0, 6.28), r * math.sqrt(g.random()); p = V(math.cos(a) * q, 0, math.sin(a) * q)
        f = g.uniform(0, 6.28); d = V(math.cos(f), 0, math.sin(f)); s = V(-d[2], 0, d[0]); H = h * g.uniform(.55, 1.15); b = g.uniform(.15, .75) * H; rnd = g.random()
        v, n, uv, c, fc = [], [], [], [], []
        for k in range(segs + 1):
            t = k / segs; x = p + d * b * t ** 2 + V(0, H * (t - .18 * t * t), 0); ww = w * (1 - t ** 1.6) * .5
            for u in ((-1, 1) if k < segs else (0,)):
                v.append(x + s * ww * u); n.append(unit(V(0, 1, 0) + s * u * .55 - d * .25)); uv.append((u * .5 + .5, t)); c.append((t * t, .25 + .75 * t, rnd))
        for k in range(segs):
            o = k * 2; fc.append((o, o + 1, o + 3, o + 2) if k < segs - 1 else (o, o + 1, o + 2))
        m.add(v, n, uv, c, fc, 0)
    return m


def quad(m, p, d, s, L, W, col, h, tip=.5):
    d, s = np.array(d, float), np.array(s, float)
    m.add([p, p + d * L * .5 + s * W * .5, p + d * L, p + d * L * .5 - s * W * .5], [unit(np.cross(s, d) + V(0, 1.2, 0))] * 4, [(0, h)] * 4, [np.array(col) * .7, col, np.array(col) * (1 + tip * .3), col], [(0, 1, 2, 3)], 0)


def stem(m, p, q, w, c0, c1, h):
    s = V(w, 0, 0)
    for s in (V(w, 0, 0), V(0, 0, w)): m.add([p - s, p + s, q + s * .5, q - s * .5], [V(0, 1, 0)] * 4, [(0, 0), (0, 0), (0, h), (0, h)], [c0, c0, c1, c1], [(0, 1, 2, 3)], 0)


def lupine(seed, stems=5):
    g = np.random.default_rng(seed); m = M(); gr = (.10, .19, .04)
    for _ in range(stems):
        a, q = g.uniform(0, 6.28), g.uniform(.02, .28); p = V(math.cos(a) * q, 0, math.sin(a) * q); H = g.uniform(.65, 1.15); top = p + V(g.uniform(-.1, .1), H, g.uniform(-.1, .1))
        stem(m, p, top, .006, gr, gr, H); hue = g.uniform(-.06, .1)
        for i in range(34):
            t = i / 34; y = .38 + .62 * t; c = p + (top - p) * y; a = i * 2.4; r = .052 * (1 - t) ** .6 + .008
            d = unit(V(math.cos(a), .55 + .5 * t, math.sin(a))); col = np.array((.30 + hue, .055, .60)) * (1.15 - .45 * t) if t < .9 else np.array((.2, .22, .3))
            quad(m, c, d, unit(np.cross(d, V(0, 1, 0))), r * 1.5 + .012, .034 * (1 - .5 * t), col, float(c[1]))
        for i in range(6):
            a = g.uniform(0, 6.28); d = unit(V(math.cos(a), .5, math.sin(a))); quad(m, p + (top - p) * g.uniform(.08, .32), d, unit(np.cross(d, V(0, 1, 0))), .16, .035, gr, .2)
    return m


def daisy(seed, col, eye, n=6, H0=.38, R=.030, petals=9):
    g = np.random.default_rng(seed); m = M(); gr = (.12, .22, .05)
    for _ in range(n):
        a, q = g.uniform(0, 6.28), g.uniform(.03, .33); p = V(math.cos(a) * q, 0, math.sin(a) * q); H = H0 * g.uniform(.6, 1.25); top = p + V(g.uniform(-.06, .06), H, g.uniform(-.06, .06))
        stem(m, p, top, .004, gr, gr, H); up = unit(V(g.uniform(-.4, .4), 1, g.uniform(-.4, .4))); x = unit(np.cross(up, V(1, 0, 0))); z = np.cross(up, x)
        for i in range(petals):
            a = 6.283 * i / petals; d = unit(x * math.cos(a) + z * math.sin(a) + up * .22); quad(m, top, d, np.cross(d, up), R, R * 2.0 / petals * 1.9, col, H, 0)
        quad(m, top - x * R * .28 + up * .004, x, z, R * .56, R * .6, eye, H, 0)
    return m


def pampas(seed, n=9):
    g = np.random.default_rng(seed); m = M(); c0, c1 = np.array((.17, .16, .06)), np.array((.62, .42, .26))
    for _ in range(n):
        a, q = g.uniform(0, 6.28), g.uniform(.02, .25); p = V(math.cos(a) * q, 0, math.sin(a) * q); H = g.uniform(1.0, 1.55); lean = V(math.cos(a), 0, math.sin(a)) * g.uniform(.05, .3); top = p + lean * .6 + V(0, H, 0)
        stem(m, p, top, .005, c0, c0 * 1.4, H)
        for i in range(16):
            t = i / 16; c = top + lean * .28 * t + V(0, .30 * t - .06 * t * t, 0) - V(0, .1, 0); a = i * 2.4
            d = unit(V(math.cos(a) * .55, .9 - .5 * t, math.sin(a) * .55) + lean); quad(m, c, d, unit(np.cross(d, V(0, 1, 0))), .15 * (1.15 - t), .022, c1 * g.uniform(.8, 1.15), H)
        for i in range(3):
            a = g.uniform(0, 6.28); d = unit(V(math.cos(a), 1.6, math.sin(a))); quad(m, p, d, unit(np.cross(d, V(0, 1, 0))), H * .8, .016, c0 * 1.3, .4)
    return m


def stone(seed, w, h, d, taper=.7):
    """weathered standing stone: subdivided box pushed around by layered noise"""
    me = bpy.data.meshes.new(f'stone'); o = bpy.data.objects.new('stone', me); bpy.context.scene.collection.objects.link(o)
    import bmesh
    b = bmesh.new(); bmesh.ops.create_cube(b, size=1); bmesh.ops.subdivide_edges(b, edges=b.edges[:], cuts=26, use_grid_fill=True)
    g = Vector((seed * 7.3, seed * 3.1, seed * 1.7))
    for v in b.verts:
        p = v.co.copy(); s = p.normalized() * .62; p = p.lerp(s, .38); t = p.z + .5
        k = 1 - (1 - taper) * t; q = Vector((p.x * w * k, p.y * d * k, p.z * h)); n = q.normalized()
        f = noise.fractal(q * .35 + g, 1, 2, 3) * .35 + noise.fractal(q * 1.3 + g, 1, 2, 5) * .13
        ridge = abs(noise.noise(Vector((q.x * 1.6, q.y * 1.6, q.z * .35)) + g)) * .22
        q += Vector((n.x, n.y, n.z * .5)) * (f - ridge) * min(w, 1.6); v.co = q
    b.to_mesh(me); b.free(); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); return o


def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)


def export(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_image_format='NONE', export_vertex_color='ACTIVE', export_yup=True, export_tangents=False)
    for o in bpy.data.objects: print('##', os.path.basename(path), o.name, len(o.data.polygons) if o.type == 'MESH' else '', [round(x, 2) for x in o.dimensions])


def palm(seed, h, lod=0, fronds=17):
    """coconut palm: a leaning, ringed trunk and drooping feathered fronds folded along the rib"""
    g = np.random.default_rng(seed); m = M(); a = g.uniform(0, 6.28); lean = h * g.uniform(.10, .30); dx, dz = math.cos(a), math.sin(a)
    at = lambda t: V(dx * lean * t ** 1.8, h * t, dz * lean * t ** 1.8); ts = np.linspace(0, 1, 13 if lod == 0 else 5)
    m.tube([at(t) - V(0, .5 if t == 0 else 0, 0) for t in ts], [.26 if t == 0 else .165 - .055 * t for t in ts], 9 if lod == 0 else 5, 0, .5, (0, .35), (.8, .8)); top = at(1)
    n = fronds if lod == 0 else 11; seg = 7 if lod == 0 else 3
    for i in range(n):
        th = i * 2.39996 + g.uniform(-.2, .2); up = 1.15 - 1.5 * (i / n) + g.uniform(-.1, .1); L = g.uniform(3.3, 4.4); d = unit(V(math.cos(th), math.sin(up) * 1.1, math.sin(th))); side = unit(np.cross(d, V(0, 1, 0)))
        for s in (-1, 1):
            p = top + V(0, .05, 0); q = d.copy(); v, nn, uv, c, f = [], [], [], [], []; W = .95
            for k in range(seg + 1):
                t = k / seg; upv = unit(np.cross(side, q)); upv = upv if upv[1] > 0 else -upv; out = side * s * math.cos(.45) - V(0, 1, 0) * math.sin(.45 + .5 * t)
                for u in (0, 1):
                    v.append(p + out * W * u); nn.append(unit(upv + V(0, .5, 0) + side * s * .3)); uv.append((.5 + .5 * s * u, t)); c.append((.35 + .65 * t, .55 + .45 * t, g.random() if k == 0 and u == 0 else c[0][2]))
                p = p + q * L / seg; q = unit(q + V(0, -(1.25 + .35 * t) / seg, 0))
            for k in range(seg): f.append((k*2, k*2+1, k*2+3, k*2+2))
            m.add(v, nn, uv, c, f, 1)
    return m


# ------------------------------------------------------------------ trees + billboards
def leafmat(name, img):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(img); nt.links.new(t.outputs[0], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = 1; b.inputs['Specular IOR Level'].default_value = 0
    if img.endswith('.png'): nt.links.new(t.outputs[1], b.inputs['Alpha'])
    return m


P = OUT + '/plants/'
reset(); mt = [bpy.data.materials.new('trunk'), bpy.data.materials.new('leaf')]
for i, (hh, sd) in enumerate([(8.5, 3), (10.5, 8), (6.5, 12)]):
    for lod in (0, 1): palm(sd, hh, lod).obj(f'palm{i}_l{lod}', mt)
export(P + 'palms.glb')
if ONLY: sys.exit()

reset()
mats = {k: leafmat(k, P + f) for k, f in dict(pine='leaf_pine.png', birch='leaf_birch.png', oak='leaf_oak.png', ash='leaf_ash.png', bpine='bark_pine.jpg', bbirch='bark_birch.jpg', boak='bark_oak.jpg').items()}
def T(lod):
    return [(spruce(15, 1, lod), 'bpine', 'pine'), (spruce(19, 2, lod, .155), 'bpine', 'pine'), (spruce(10, 3, lod, .24), 'bpine', 'pine'),
            (broadleaf(13, 4, lod, (.34, .24), dens=1.15), 'bbirch', 'birch'), (broadleaf(15, 9, lod, (.40, .20), .07, 1.15), 'bbirch', 'birch'), (broadleaf(12, 6, lod, (.26, .40), .03, 1.35, 1.15, 36), 'boak', 'oak')]
objs = []
for lod in (0, 1):
    for i, (m, a, b) in enumerate(T(lod)):
        o = m.obj(f'tree{i}_l{lod}', [mats[a], mats[b]]); objs.append(o)
export(P + 'trees.glb')
# billboard atlas: rendered under flat white light, so it holds albedo x occlusion
s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = 48; s.cycles.use_denoising = False; s.render.film_transparent = True; s.view_settings.view_transform = 'Standard'
s.cycles.transparent_max_bounces = 32; s.cycles.max_bounces = 6
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; cam.rotation_euler = (math.pi / 2, 0, 0)
s.render.resolution_x = s.render.resolution_y = 512
for i in range(6):
    for o in objs: o.hide_render = o.name != f'tree{i}_l0'
    o = bpy.data.objects[f'tree{i}_l0']; hgt = max(c[2] for c in o.bound_box); cam.data.ortho_scale = hgt * 1.04; cam.location = (0, -60, hgt * 1.04 / 2 - .02 * hgt)
    s.render.filepath = P + f'_bb{i}.png'; bpy.ops.render.render(write_still=True); print('## bb', i, round(hgt * 1.04, 3))

reset()
mt = [bpy.data.materials.new('leaf')]
bush(1).obj('bush0', mt); bush(2, 1.3, 80, .85).obj('bush1', mt)
grass(1, 26, .42, .52, .017, 3).obj('grass_near0', mt); grass(2, 22, .42, .72, .015, 3).obj('grass_near1', mt)
grass(3, 20, .75, .60, .042, 2).obj('grass_mid', mt); grass(4, 18, 1.7, .66, .12, 1).obj('grass_far', mt)
lupine(1).obj('lupine0', mt); lupine(2, 7).obj('lupine1', mt)
daisy(1, (.86, .86, .82), (.75, .45, .03)).obj('daisy', mt); daisy(2, (.85, .55, .03), (.5, .25, .02), 7, .45, .024, 7).obj('yellow', mt)
daisy(3, (.80, .10, .03), (.05, .03, .03), 5, .5, .042, 5).obj('poppy', mt); daisy(4, (.25, .38, .85), (.8, .8, .7), 8, .3, .018, 5).obj('blue', mt)
pampas(1).obj('pampas0', mt); pampas(2, 12).obj('pampas1', mt)
export(P + 'small.glb')

# ------------------------------------------------------------------ scanned rocks and ferns
def scan(src, picks, target, name, height=None):
    bpy.ops.import_scene.gltf(filepath=f'{MDL}/{src}/{src}.gltf'); new = [o for o in bpy.context.selected_objects if o.type == 'MESH']; new.sort(key=lambda o: o.name)
    for i, o in enumerate(new):
        if picks is not None and not any(o.name.endswith(p) for p in picks): bpy.data.objects.remove(o); continue
        o.location = (0, 0, 0); o.parent = None; n = len(o.data.polygons)
        if n > target:
            bpy.context.view_layer.objects.active = o; w = o.modifiers.new('w', 'WELD'); w.merge_threshold = 1e-4; bpy.ops.object.modifier_apply(modifier='w'); n = len(o.data.polygons); md = o.modifiers.new('d', 'DECIMATE'); md.ratio = target / n; bpy.ops.object.modifier_apply(modifier='d')
        if height: k = height / max(o.dimensions); o.data.transform(__import__('mathutils').Matrix.Scale(k, 4))
        zz = min(v.co.z for v in o.data.vertices); cx = sum(v.co.x for v in o.data.vertices) / len(o.data.vertices); cy = sum(v.co.y for v in o.data.vertices) / len(o.data.vertices)
        o.data.transform(__import__('mathutils').Matrix.Translation((-cx, -cy, -zz))); o.name = f'{name}{i}'; o.data.name = o.name
reset(); scan('rock_moss_set_01', ['rock01', 'rock02', 'rock04', 'rock05'], 2600, 'mossa', 2.6); scan('rock_moss_set_02', ['rock11', 'rock13'], 2200, 'mossb', 2.0)
scan('boulder_01', None, 3000, 'boulder', 2.2); scan('namaqualand_boulder_03', None, 3000, 'nama', 2.8); export(OUT + '/rocks/rocks.glb')
reset(); scan('namaqualand_cliff_02', None, 14000, 'cliffa', 20); scan('mountainside', None, 12000, 'cliffb', 16); export(OUT + '/rocks/cliffs.glb')
reset(); scan('fern_02', None, 900, 'fern'); scan('dead_tree_trunk', None, 1600, 'log'); scan('tree_stump_01', None, 1800, 'stump'); export(P + 'floor.glb')
reset()
for i, a in enumerate([(3.4, 10.5, 2.5, .62), (3.1, 10.2, 2.6, .66), (2.6, 8.2, 2.3, .9), (2.0, 3.2, 1.7, .75), (1.7, 2.6, 1.6, .8), (2.3, 3.6, 1.5, .7)]):
    o = stone(i + 1, *a); o.name = o.data.name = f'stone{i}'
export(OUT + '/rocks/stones.glb')
