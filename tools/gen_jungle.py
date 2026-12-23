"""Builds the plants of the tropical island: banyan, tall jungle tree, rain tree, bamboo, banana, tree fern and taro. Run inside Blender:
  blender -b --python gen_jungle.py -- - - <out assets dir>
Uses the mesh builder of gen_plants.py and the leaves of gen_leaves.py. The far pictures land in <out>/plants/_jb*.png; join them with
  python gen_jungle.py <out assets dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
if '--' not in sys.argv:
    from PIL import Image
    P = sys.argv[1] + '/plants/'; a = Image.new('RGBA', (2048, 1024))
    for i in range(6): a.paste(Image.open(P + f'_jb{i}.png').convert('RGBA'), (i % 4 * 512, i // 4 * 512)); os.remove(P + f'_jb{i}.png')
    a.save(P + 'billboards_tropic.png', optimize=True); sys.exit()
exec(compile(open(HERE + '/gen_plants.py').read().split("\nP = OUT")[0], 'gen_plants.py', 'exec'))
P = OUT + '/plants/'


def big(h, seed, lod, crown, nb, girth, dens=1.0, size=1.5, butt=0, roots=0, flat=0.0):
    """broad jungle tree with a thick stem; butt = plank roots, roots = hanging roots that reached the ground, flat = umbrella crown"""
    g = np.random.default_rng(seed); m = broadleaf(h, seed, lod, crown, .02, dens, size, nb); lo, wr = crown; R = h * wr
    if flat: # press the crown into a wide low dome
        for i, q in enumerate(m.v):
            if q[1] > lo * h * .8: t = q[1] - lo * h * .8; m.v[i] = V(q[0], lo * h * .8 + t * (1 - flat), q[2])
    sd = 11 if lod == 0 else 6; ts = np.linspace(0, 1, 7 if lod == 0 else 3)
    m.tube([V(0, h * (lo + .22) * t - (.6 if t == 0 else 0), 0) for t in ts], [girth * (1.5 if t == 0 else 1 - .62 * t) for t in ts], sd, 0, .35, (0, .1), (.6, .8))
    for i in range(butt if lod == 0 else butt // 2):
        a = i * 6.283 / max(butt, 1) + g.uniform(-.3, .3); d = V(math.cos(a), 0, math.sin(a)); m.tube([d * girth * 3.0 - V(0, .4, 0), d * girth * 1.7 + V(0, .35, 0), d * girth * .95 + V(0, 1.7, 0), d * girth * .5 + V(0, 3.4, 0)], [.10, .17, .20, .12], 5, 0, .5, (0, 0), (.5, .8))
    for i in range(roots if lod == 0 else roots // 3):
        a = i * 2.4 + g.uniform(-.3, .3); r = R * (.10 + .55 * (i / max(roots, 1)) ** .8); y = h * (lo + .10 + .18 * g.random()); p = V(math.cos(a) * r, 0, math.sin(a) * r); w = g.uniform(.05, .16) * (1.6 if i < roots * .5 else 1)
        m.tube([p + V(g.uniform(-.2, .2), -.4, g.uniform(-.2, .2)), p + V(0, y * .35, 0), p * .96 + V(0, y * .7, 0), p * .80 + V(0, y, 0)], [w * 1.5, w, w * .8, w * .7], 5 if lod == 0 else 3, 0, .5, (0, .15), (.45, .6))
    if roots and lod == 0: # thin roots still in the air
        for i in range(46):
            a = g.uniform(0, 6.28); r = R * g.uniform(.1, .75); y = h * (lo + .12); p = V(math.cos(a) * r, y, math.sin(a) * r); m.tube([p, p - V(g.uniform(-.2, .2), g.uniform(1.2, 3.6), g.uniform(-.2, .2))], [.018, .006], 3, 0, .5, (.3, .9), (.5, .5))
    return m


def fold(m, base, d, L, W, bend, segs, ang=.35, rnd=.5, mat=1, nmix=.5):
    """one long leaf, two halves folded up along the rib, drooping over its length"""
    d = unit(d); side = unit(np.cross(d, V(0, 1, 0)))
    for s in (-1, 1):
        p = np.array(base, float); q = d.copy(); v, n, uv, c, f = [], [], [], [], []
        for k in range(segs + 1):
            t = k / segs; up = np.cross(side, q); up = up if up[1] > 0 else -up; out = side * s * math.cos(ang * (1 - t)) + up * math.sin(ang * (1 - t) - .25 * t)
            for u in (0, 1): v.append(p + out * W * .5 * u); n.append(unit(up + V(0, nmix, 0) + side * s * .25)); uv.append((.5 + .5 * s * u, t)); c.append((.15 + .85 * t, .45 + .55 * t, rnd))
            p = p + q * L / segs; q = unit(q + V(0, -bend * (.5 + t) / segs, 0))
        for k in range(segs): f.append((k*2, k*2+1, k*2+3, k*2+2))
        m.add(v, n, uv, c, f, mat)


def banana(seed, lod):
    g = np.random.default_rng(seed); m = M()
    for j, (x, z, k) in enumerate([(0, 0, 1.0), (.7, .4, .62), (-.5, .65, .45)][:3 if lod == 0 else 2]):
        H = 2.5 * k; b = V(x, 0, z); m.tube([b - V(0, .3, 0), b + V(0, H * .5, 0), b + V(.03, H, 0)], [.17 * k, .14 * k, .08 * k], 8 if lod == 0 else 5, 0, .6, (0, .2), (.7, .8)); n = (10 if lod == 0 else 7) - j * 2
        for i in range(n):
            th = i * 2.39996 + j + g.uniform(-.2, .2); el = 1.25 - .95 * i / n + g.uniform(-.1, .1); d = V(math.cos(th) * math.cos(el), math.sin(el), math.sin(th) * math.cos(el)); L = 2.9 * k * g.uniform(.8, 1.1); fold(m, b + V(0, H - .05, 0), d, L, .80 * k, 1.25 + .5 * i / n, 7 if lod == 0 else 3, rnd=g.random())
    return m


def bamboo(seed, lod):
    g = np.random.default_rng(seed); m = M(); n = 24 if lod == 0 else 11
    for i in range(n):
        a = i * 2.4; r = .11 * math.sqrt(i) * (1 if lod == 0 else 1.45) * 2.0; b = V(math.cos(a) * r, 0, math.sin(a) * r); H = g.uniform(10, 14.5); o = V(math.cos(a), 0, math.sin(a)) * g.uniform(1.6, 4.6) * (.3 + r)
        at = lambda t: b + o * t ** 2.4 + V(0, H * (t - .10 * t ** 4), 0); ts = np.linspace(0, 1, 8 if lod == 0 else 4); m.tube([at(t) - V(0, .3 if t == 0 else 0, 0) for t in ts], [.065 * (1 - .75 * t) for t in ts], 6 if lod == 0 else 3, 0, 2.2, (0, .8), (.35, 1))
        nrm = lambda q: unit(V(q[0], 0, q[2]) * .25 + V(0, .7, 0)); ao = lambda q: float(np.clip(.30 + .055 * q[1] + .06 * math.hypot(q[0], q[2]), .25, 1)); k2 = 13 if lod == 0 else 5
        for j in range(k2):
            t = .28 + .74 * (j + g.random() * .6) / k2; t = min(t, 1); c = g.uniform(0, 6.28); dd = unit(V(math.cos(c), g.uniform(-.25, .35), math.sin(c)) + o * .12); sz = g.uniform(1.2, 1.9) * (1 if lod == 0 else 1.6); m.card(at(t), dd, np.cross(dd, unit(g.normal(size=3))), sz, sz * .95, 1.0, nrm, .9, ao, 1, 2 if lod == 0 else 1, g.random())
    return m


def treefern(seed, lod):
    m = palm(seed, 7.2, lod, 21)
    for i, q in enumerate(m.v): m.v[i] = np.array(q) * V(.62, .62, .62)
    return m


def taro(seed, n, size):
    g = np.random.default_rng(seed); m = M()
    for i in range(n):
        a = i * 2.4 + g.uniform(-.3, .3); out = V(math.cos(a), 0, math.sin(a)); H = size * g.uniform(.65, 1.2) * (1 - .35 * i / n); r = size * (.12 + .55 * i / n); tip = out * r + V(0, H, 0); L = size * g.uniform(.62, .95)
        d = unit(out + V(0, -.35 - .5 * i / n, 0)); fold(m, tip - d * L * .30, d, L, L * .95, .45, 3 , .22, g.random(), 0, 1.0)
        s = unit(np.cross(out, V(0, 1, 0))) * .012 # stalk: takes its colour from the main vein
        for w in (s, V(0, 0, 0) + out * .012): m.add([V(0, 0, 0) - w, w, tip + w, tip - w], [V(0, 1, 0)] * 4, [(.495, .5), (.505, .5), (.505, .6), (.495, .6)], [(0, .3, .5), (0, .3, .5), (.3, .8, .5), (.3, .8, .5)], [(0, 1, 2, 3)], 0)
    return m


def T(lod):
    return [(big(15, 21, lod, (.34, .62), 34, .62, 1.0, 1.9, 5, 26, .25), 'boak', 'oak'), (big(27, 33, lod, (.60, .23), 30, .42, 1.15, 1.9, 6), 'bbirch', 'ash'), (big(15, 41, lod, (.42, .78), 34, .36, .95, 1.8, 0, 0, .42), 'boak', 'ash'),
            (bamboo(5, lod), 'bbam', 'bamboo'), (banana(7, lod), 'bbam', 'banana'), (treefern(9, lod), 'boak', 'palm')]


reset(); mats = {k: leafmat(k, P + f) for k, f in dict(oak='leaf_oak.png', ash='leaf_ash.png', bamboo='leaf_bamboo.png', banana='leaf_banana.png', palm='leaf_palm.png', boak='bark_oak.jpg', bbirch='bark_birch.jpg', bbam='bark_bamboo.jpg').items()}; objs = []
for lod in (0, 1):
    for i, (m, a, b) in enumerate(T(lod)): objs.append(m.obj(f'tree{i}_l{lod}', [mats[a], mats[b]]))
extra = [taro(1, 9, 1.0).obj('bush0', [bpy.data.materials.new('leaf')]), bush(2, 1.3, 80, .85).obj('bush1', [bpy.data.materials['leaf']])]
export(P + 'jungle.glb')
for o in extra: o.hide_render = True
s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = 32; s.cycles.use_denoising = False; s.render.film_transparent = True; s.view_settings.view_transform = 'Standard'; s.cycles.transparent_max_bounces = 32; s.cycles.max_bounces = 6
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; cam.rotation_euler = (math.pi / 2, 0, 0); s.render.resolution_x = s.render.resolution_y = 512; sizes = []
for i in range(6):
    for o in objs: o.hide_render = o.name != f'tree{i}_l0'
    o = bpy.data.objects[f'tree{i}_l0']; bb = [c[:] for c in o.bound_box]; k = max(max(c[2] for c in bb), 2 * max(abs(c[0]) for c in bb)) * 1.03; sizes.append(round(k, 3)); cam.data.ortho_scale = k; cam.location = (0, -60, k / 2 - .02 * k); s.render.filepath = P + f'_jb{i}.png'; bpy.ops.render.render(write_still=True)
print('## SIZES', sizes)
