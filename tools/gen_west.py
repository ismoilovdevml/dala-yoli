"""Builds the plants of the American map: giant and common redwoods, a young one, juniper, Joshua tree, saguaro, sagebrush and huckleberry. Run inside Blender:
  blender -b --python gen_west.py -- - - <out assets dir>
Uses the mesh builder of gen_plants.py and leaves that are there already. The far pictures land in <out>/plants/_wb*.png; join them with
  python gen_west.py <out assets dir>"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
if '--' not in sys.argv:
    from PIL import Image
    P = sys.argv[1] + '/plants/'; a = Image.new('RGBA', (2048, 1024))
    for i in range(6): a.paste(Image.open(P + f'_wb{i}.png').convert('RGBA'), (i % 4 * 512, i // 4 * 512)); os.remove(P + f'_wb{i}.png')
    a.save(P + 'billboards_west.png', optimize=True); sys.exit()
exec(compile(open(HERE + '/gen_plants.py').read().split("\nP = OUT")[0], 'gen_plants.py', 'exec'))
P = OUT + '/plants/'


def fluted(m, H, r, seed, lod, flutes, top=.08, wind=(0, .25)):
    """a thick stem with buttressed ribs that fade upwards"""
    g = np.random.default_rng(seed); sd = 26 if lod == 0 else 10; hs = [-.8, 0, .5, 1.2, 2.4, 4.5, 8, 14, 22, 32, 44, 58] if lod == 0 else [-.8, 0, 1.2, 4.5, 14, 32, 58]; hs = [h for h in hs if h < H * .96] + [H * .985]; ph = g.uniform(0, 6, 3); v, n, uv, c, f = [], [], [], [], []
    rad = lambda y: r * ((1 - (1 - top) * (max(y, 0) / H) ** .85) + .42 * math.exp(-max(y, 0) / 1.6) * min(1, 1.3 - .3 * (y < 0)))
    for i, y in enumerate(hs):
        for j in range(sd + 1):
            a = 2 * math.pi * j / sd; rib = math.sin(a * flutes + ph[0]) * .6 + math.sin(a * (flutes * 2 - 1) + ph[1]) * .4; k = .045 + .15 * math.exp(-max(y, 0) / 2.2); R = rad(y) * (1 + k * rib); v.append(V(math.cos(a) * R, y, -math.sin(a) * R)); n.append(unit(V(math.cos(a), .02, -math.sin(a)))); uv.append((j / sd * max(1, round(r * 4)), y * .45)); t = max(y, 0) / H; c.append((wind[0] + (wind[1] - wind[0]) * t, .62 + .30 * min(1, .5 + .5 * rib) + .08 * t, 0))
    w = sd + 1
    for i in range(len(hs) - 1):
        for j in range(sd): f.append((i*w+j, i*w+j+1, (i+1)*w+j+1, (i+1)*w+j))
    m.add(v, n, uv, c, f, 0); return rad


def redwood(H, r, seed, lod, lo, R, nb, size):
    """a column of bark; short drooping branches begin high up"""
    g = np.random.default_rng(seed); m = M(); rad = fluted(m, H, r, seed, lod, 7 if r > 1 else 5); nrm = lambda q: unit(unit(V(q[0], 0, q[2]) + 1e-6) * .75 + V(0, .6, 0)); n = nb if lod == 0 else int(nb * .52); ph = g.uniform(0, 6)
    prof = lambda t: (1 - ((t - lo) / (1 - lo)) ** 1.7) ** .8 * min(1, .55 + (t - lo) * 5)
    for i in range(n):
        t = lo + (.985 - lo) * ((i + .5) / n) ** .92; y = H * t; th = ph + i * 2.39996 + g.uniform(-.4, .4); L = (R * prof(t) + .5) * g.uniform(.6, 1.2); out = V(math.cos(th), 0, math.sin(th)); el = -.30 + .85 * ((t - lo) / (1 - lo)) ** 2 + g.uniform(-.15, .15); d = unit(out * math.cos(el) + V(0, math.sin(el), 0)); side = np.cross(d, V(0, 1, 0)); base = out * rad(y) * .7 + V(0, y, 0); rnd = g.random()
        ao = lambda q, L=L: float(np.clip(.32 + .75 * (math.hypot(q[0], q[2]) - rad(y)) / (L + .3), .25, 1)); at = lambda k: base + d * L * k - V(0, .14 * L * k * k, 0)
        if lod == 0:
            m.tube([at(0), at(.5), at(1)], [.022 * L + .01, .014 * L + .006, .006], 3, 0, .5, (.2, .5), (.4, .7)); q = max(2, int(L / (.62 * size)))
            for j in range(q):
                k = .22 + .70 * j / q
                for sg in (-1, 1): dd = unit(d * .7 + side * sg * .85 + V(0, g.uniform(-.25, .1), 0)); sz = size * (1.25 - .4 * k) * g.uniform(.8, 1.2); m.card(at(k), dd, unit(np.cross(dd, V(0, 1, 0)) + V(0, g.uniform(-1, 1), 0)), sz, sz * .85, .35, nrm, .5 + .5 * k, ao, 1, 1, rnd)
                dd = unit(d * g.uniform(.3, .7) + V(0, -.7, 0) + side * g.uniform(-.4, .4)); sz = size * (1.1 - .3 * k); m.card(at(k + .04), dd, unit(d + side * g.uniform(-.5, .5)), sz, sz * .95, .1, nrm, .5 + .5 * k, ao, 1, 1, rnd)
            m.card(at(.66), d, side + V(0, g.uniform(-.4, .4), 0), size * 1.2, size * 1.1, .15, nrm, 1, ao, 1, 1, rnd)
        else:
            m.card(at(.05), d, side + V(0, g.uniform(-.5, .5), 0), L * 1.15, L * .95, .25, nrm, .8, ao, 1, 1, rnd); m.card(at(.18), unit(d + V(0, -.45, 0)), unit(d * .8 + V(0, .5, 0)), L * .95, L * .85, .1, nrm, .8, ao, 1, 1, rnd)
    for a in (0, 1.57): m.card(V(0, H * .955, 0), V(0, 1, 0), V(math.cos(a), 0, math.sin(a)), H * .055, H * .03, 0, nrm, .6, lambda q: 1.0, 1, 1, .5)
    return m


def juniper(seed, lod):
    """a low twisted stem that forks near the ground, with dense tufts"""
    g = np.random.default_rng(seed); m = M(); nrm = lambda q: unit((q - V(0, 1.6, 0)) * V(1, .9, 1) + V(0, .5, 0)); ao = lambda q: float(np.clip(.32 + .30 * np.linalg.norm((q - V(0, 1.5, 0)) * V(1, .8, 1)), .3, 1))
    for i in range(5):
        a = i * 1.35 + g.uniform(-.3, .3); o = V(math.cos(a), 0, math.sin(a)); L = g.uniform(1.6, 2.6); P = [V(0, -.3, 0) + o * .08, o * .25 + V(0, .5, 0), o * L * .42 + V(0, 1.2 + g.uniform(-.2, .3), 0), o * L * .62 + V(g.uniform(-.3, .3), 2.0 + .35 * i, g.uniform(-.3, .3))]; m.tube(P, [.17, .13, .085, .03], 7 if lod == 0 else 4, 0, .8, (0, .3), (.6, .8))
        for j in range(64 if lod == 0 else 13):
            k = g.uniform(.45, 1.0); p = P[2] * (1 - k) + P[3] * k if k < .9 else P[3]; d = unit(g.normal(size=3) + V(0, .55, 0) + o * .5); sz = g.uniform(.55, .95) * (1 if lod == 0 else 1.75); m.card(p + d * g.uniform(0, .55), d, np.cross(d, unit(g.normal(size=3))), sz, sz * .9, .2, nrm, .5, ao, 1, 1, g.random())
    return m


def blade(m, p, d, L, W, rnd, ao=(.45, 1.0)):
    """a stiff pointed leaf; the texture coordinates stay on the green part of the banana leaf"""
    d = unit(d); s = unit(np.cross(d, V(.13, 1, .07))) * W * .5; up = unit(np.cross(s, d)); up = up if up[1] > 0 else -up; nn = unit(up + V(0, .3, 0)); q = p + d * L * .45
    m.add([p - s, p + s, q + s * .8, q - s * .8, p + d * L], [nn] * 5, [(.60, .30), (.66, .30), (.66, .5), (.60, .5), (.63, .62)], [(0, ao[0], rnd)] * 2 + [(.06, .85, rnd)] * 2 + [(.12, ao[1], rnd)], [(0, 1, 2, 3), (3, 2, 4)], 1)


def joshua(seed, lod):
    """arms that fork twice, a ball of daggers on each end and a skirt of dead ones below"""
    g = np.random.default_rng(seed); m = M(); ends = []
    def arm(p, d, L, r, depth):
        q = p + unit(d) * L; m.tube([p - unit(d) * .1, (p + q) / 2 + g.normal(size=3) * .06, q], [r, r * .92, r * .85], 8 if lod == 0 else 5, 0, .9, (0, .05), (.7, .8))
        if depth == 0 or depth < 3 and g.random() < .12: ends.append((q, unit(d))); return
        a = g.uniform(0, 6.28)
        for i in range(2 if g.random() < .6 else 3): b = a + i * 2.3 + g.uniform(-.4, .4); arm(q, unit(d * .5 + V(math.cos(b) * .85, g.uniform(.25, .9), math.sin(b) * .85)), L * g.uniform(.5, .8), r * .8, depth - 1)
    arm(V(0, -.3, 0), V(.06, 1, .03), 2.1, .19, 3)
    for q, d in ends:
        for i in range(34 if lod == 0 else 11):
            u = 1 - 2 * (i + .5) / (34 if lod == 0 else 11); a = i * 2.4; w = math.sqrt(max(1 - u * u, 0)); x = unit(np.cross(d, V(.3, .2, 1))); e = d * (u * .8 + .32) + (x * math.cos(a) + np.cross(d, x) * math.sin(a)) * w; blade(m, q + d * .05, e, g.uniform(.34, .48) * (1 if lod == 0 else 1.25), .05 if lod == 0 else .13, g.random())
    return m


def saguaro(seed, lod):
    """ribbed green columns with upturned arms"""
    g = np.random.default_rng(seed); m = M(); ribs = 14
    def column(P, r, cap=True):
        P = [np.array(p, float) for p in P]; sd = ribs * 2 if lod == 0 else 9; v, n, uv, c, f = [], [], [], [], []; rr = [r * .82] + [r] * (len(P) - 2) + [r * .93]
        if cap: t = unit(P[-1] - P[-2]); P += [P[-1] + t * r * .55, P[-1] + t * r * .92]; rr += [r * .66, .012]
        x = unit(np.cross(unit(P[1] - P[0]), V(.2, .1, 1))); L = 0.
        for i, p in enumerate(P):
            t = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]); x = unit(x - t * np.dot(x, t)); y = np.cross(t, x); L += np.linalg.norm(p - P[i - 1]) if i else 0
            for j in range(sd + 1): a = 2 * math.pi * j / sd; e = j % 2 == 0 or lod > 0; d = x * math.cos(a) + y * math.sin(a); v.append(p + d * rr[i] * (1 if e else .84)); n.append(unit(d + t * (.0 if i < len(P) - 2 else .9))); uv.append((j / sd * 2, .3 + L * .03)); c.append((0, 1.0 if e else .48, 0))
        w = sd + 1
        for i in range(len(P) - 1):
            for j in range(sd): f.append((i*w+j, i*w+j+1, (i+1)*w+j+1, (i+1)*w+j))
        m.add(v, n, uv, c, f, 0)
        for i in range(8 if lod == 0 else 2): a = i * .785; blade(m, P[-1] - unit(P[-1] - P[-2]) * .06, V(math.cos(a), .9, math.sin(a)), .10, .07, 1.0)      # the crown of buds
    H = 5.6; column([(0, -.3, 0), (0, .8, 0), (.03, 2.8, 0), (0, H, 0)], .24)
    for a, y, o, h in [(.4, 2.1, .85, 2.0), (3.3, 2.7, .75, 1.5), (1.9, 3.2, .62, 1.0)]: d = V(math.cos(a), 0, math.sin(a)); column([V(0, y, 0) + d * .1, V(0, y + .02, 0) + d * o * .7, V(0, y + .22, 0) + d * o, V(0, y + .6, 0) + d * o * 1.03, V(0, y + h, 0) + d * o * 1.03], .155)
    return m


def T(lod):
    return [(redwood(62, 1.75, 5, lod, .36, 5.6, 190, 2.1), 'bpine', 'pine'), (redwood(46, .85, 9, lod, .30, 4.6, 150, 1.8), 'bpine', 'pine'), (redwood(21, .30, 14, lod, .10, 3.3, 120, 1.15), 'bpine', 'pine'),
            (juniper(3, lod), 'boak', 'pine'), (joshua(11, lod), 'boak', 'banana'), (saguaro(2, lod), 'bbam', 'banana')]


reset(); mats = {k: leafmat(k, P + f) for k, f in dict(pine='leaf_pine.png', banana='leaf_banana.png', bpine='bark_pine.jpg', boak='bark_oak.jpg', bbam='bark_bamboo.jpg').items()}; objs = []
for lod in (0, 1):
    for i, (m, a, b) in enumerate(T(lod)): objs.append(m.obj(f'tree{i}_l{lod}', [mats[a], mats[b]]))
extra = [bush(4, .75, 70, .42).obj('bush0', [bpy.data.materials.new('leaf')]), bush(2, 1.1, 80, .7).obj('bush1', [bpy.data.materials['leaf']])]
export(P + 'west.glb')
for o in extra: o.hide_render = True
for k, c in dict(bpine=(1.45, .80, .62), bbam=(.62, .74, .52), boak=(1.0, .86, .70)).items():       # the same tints as in world.gd
    nt = mats[k].node_tree; b = nt.nodes['Principled BSDF']; t = b.inputs['Base Color'].links[0].from_socket; x = nt.nodes.new('ShaderNodeVectorMath'); x.operation = 'MULTIPLY'; x.inputs[1].default_value = c; nt.links.new(t, x.inputs[0]); nt.links.new(x.outputs[0], b.inputs['Base Color'])
s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = 24; s.cycles.use_denoising = False; s.render.film_transparent = True; s.view_settings.view_transform = 'Standard'; s.cycles.transparent_max_bounces = 32; s.cycles.max_bounces = 6
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.data.type = 'ORTHO'; cam.rotation_euler = (math.pi / 2, 0, 0); s.render.resolution_x = s.render.resolution_y = 512; sizes = []
for i in range(6):
    for o in objs: o.hide_render = o.name != f'tree{i}_l0'
    o = bpy.data.objects[f'tree{i}_l0']; bb = [c[:] for c in o.bound_box]; k = max(max(c[2] for c in bb), 2 * max(abs(c[0]) for c in bb)) * 1.03; sizes.append(round(k, 3)); cam.data.ortho_scale = k; cam.location = (0, -90, k / 2 - .02 * k); cam.data.clip_end = 300; s.render.filepath = P + f'_wb{i}.png'; bpy.ops.render.render(write_still=True)
print('## SIZES', sizes)
