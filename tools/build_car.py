"""Turns a downloaded car body into a game vehicle: real scale, separate off-road wheels, expedition gear.
  blender -b --python build_car.py -- <id> <src dir> <game cars dir> [preview dir]
Output nodes match the other vehicles: Body, Wheel_FL/FR/RL/RR, Steering_Wheel. Forward is glTF +Z (Blender -Y)."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector, noise
A = sys.argv[sys.argv.index('--') + 1:]; ID, SRC, OUT = A[:3]; PV = A[3] if len(A) > 3 else None
def lc300_part(o, i, n, lo, hi):
    """Material class of one loose part of the LC300 (metres, nose at -y), None keeps the source material."""
    c = (lo + hi) / 2; d = hi - lo; k = int(o.split('_')[1].split('.')[0]) if '_' in o else -1
    front, rear = c[1] < -1.5, c[1] > 1.5
    if k == 13: # nose, grille, underside
        if i in (4, 7, 10): return 'Paint'
        if i in (3, 20): return 'Chrome'
        if i == 6: return 'Skid'
        if c[1] < -2.2 and .5 < c[2] < .86 and abs(c[0]) < .5 and d[2] < .09 and d[0] > .3: return 'Chrome'
        return 'Trim'
    if k == 12: return 'Paint' if i in (0, 1, 2, 3, 4, 10, 11) else 'Glass' if i == 7 else 'Alu' if i in (15, 16) else 'Trim'
    if k == 16: # tailgate
        if i == 0: return 'Paint'
        if i == 10: return 'Plate'
        if i == 11: return 'Lens_Red'
        if .83 < c[2] < 1.05 and abs(c[0]) > .36: return 'Chrome' if hi[2] < .92 else 'Lens_Red'
        return 'Chrome' if .9 < c[2] < 1.03 and abs(c[0]) < .3 else 'Trim'
    if k == 15: # lamp internals
        if front: return 'LED' if d.max() < .13 and c[2] > .3 else 'Chrome' if c[2] > .6 else 'Trim'
        return 'Lens_Red' if rear and c[2] > .7 else 'Trim'
    if k in (3, 4): return 'LED' if c[1] < 0 else 'LED_Red'
    if k in (20, 21) and front: return 'Lens_Clear'
    if k in (20, 21) and rear and c[2] < 1.05: return 'Lens_Tail'
    if k == 21: return 'Glass'
    if k in (17, 18, 19, 20): return 'Paint' if i == 0 or abs(c[0]) > .98 and d[2] > .12 else 'Trim'
    if k == 14: return 'Trim'


# length, width (no mirrors), tyre radius, wheelbase, front overhang: manufacturers' figures in metres
C = dict(
    lc200=dict(f='lc200', L=4.95, W=1.98, R=.395, wb=2.85, fo=.96, yaw=0, win=((-440, -5), (6, 952), (-2, 365)), paint=['body'], glass=['windows'], color=(.80, .80, .78), gear='rack bar boards bull snorkel slider',
        panels={'Material3': (2, 3, 5, 6, 7, 12, 13, 14, 15, 16, 17), 'Material3.001': (1, 2, 3, 5, 6, 7, 8, 11)}),
    lc300=dict(f='prado', L=4.98, W=1.98, R=.40, wb=2.85, fo=.955, yaw=180, paint=['PaintAll'], glass=['vehglass'], trim=(.03, .03, .032), color=(.10, .125, .15), gear='rack bar boards spare bull slider', split=lc300_part),
    runner4=dict(f='runner4', L=4.83, W=1.925, R=.39, wb=2.79, fo=.94, yaw=0, paint=['Magnetic'], glass=['black__spec'], color=(.17, .19, .13), gear='rack bar cans slider bull'),
    hilux=dict(f='hilux_srx', L=5.33, W=1.855, R=.39, wb=3.085, fo=.99, yaw=0, paint=['auto_7'], glass=['auto_8', 'auto_22'], color=(.30, .025, .015), gear='bar rack snorkel slider bull'),
    raptor=dict(f='raptor_c', L=5.59, W=2.19, R=.43, wb=3.40, fo=.98, yaw=0, paint=['Body'], notpaint=['Body_benne', 'Body_black'], glass=['Vitres'], color=(.012, .10, .30), drop=['Pneus', 'Jante', 'Jante_ecrou', 'Frein', 'Disk'], lamp=['Phare_optique', 'Phare_blanc'], gear='bar'),
    lc70=dict(f='lj70', L=4.07, W=1.69, R=.385, wb=2.31, fo=.80, yaw=0, paint=['Material.001'], glass=['Material.011', 'Material.008'], color=(.46, .36, .22), gear='bar slider snorkel'),
    tacoma=dict(f='tacoma', L=5.39, W=1.89, R=.40, wb=3.24, fo=.97, yaw=180, paint=['Mat_rancher..012'], glass=[], color=(.20, .235, .225), gear='bar rack cans slider'),
    def110=dict(f='def110', L=4.72, W=1.79, R=.40, wb=2.79, fo=.75, yaw=0, win=((-9, 9), (-12.6, 24.6), (-1, 16)), slack=0, axles=(-7.30, 15.73), ground=-4.04, drop=['Material.002', 'Material.024', 'rubber'], paint=['Material.005'], glass=['glass'], color=(.10, .135, .062), gear=''),
    bronco=dict(f='bronco', Rk=.50, L=4.81, W=1.94, R=.43, wb=2.95, fo=.80, yaw=0, paint=['Carbonized'], glass=['vitres'], color=(.42, .13, .02), gear='bar slider bull'),
    ranger=dict(f='ranger_raptor', L=5.40, W=2.03, R=.415, wb=3.22, fo=.94, yaw=-90, paint=['Material.003'], glass=['Glass'], color=(.02, .13, .38), gear='bar slider'),
    defender=dict(f='defender', L=5.02, W=2.0, R=.40, wb=3.02, fo=.85, yaw=0, paint=[], glass=[], color=None, gear='rack bar cans snorkel slider'),
    wrangler=dict(f='wrangler_c', L=4.22, W=1.87, R=.41, wb=2.42, fo=.72, yaw=0, paint=['aiCarPaint1'], glass=['phong1'], drop=['blinn18'], color=None, gear='bar slider'),
)[ID]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f"{SRC}/{C['f']}.glb")
ms = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) and o.data.materials and not o.data.materials[0].name.startswith('edge_')]
def box(o): P = np.array([o.matrix_world @ Vector(c) for c in o.bound_box]); return P.min(0), P.max(0)
if C.get('win'):
    keep = []
    for o in ms:
        lo, hi = box(o)
        if all(lo[i] >= C['win'][i][0] - C.get('slack', 6) and hi[i] <= C['win'][i][1] + C.get('slack', 12) for i in range(3)): keep.append(o)
    ms = keep
if C.get('drop'):    # display stands and similar
    ms = [o for o in ms if not o.data.materials[0].name in C['drop']]
if C.get('panels'):  # one material for everything: sort the loose parts into paint, glass and trim
    for o in ms:
        if o.name not in C['panels']: continue
        o.data = o.data.copy(); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.05); seen = set(); parts = []
        for f0 in bm.faces:
            if f0 in seen: continue
            st, part = [f0], []; seen.add(f0)
            while st:
                f = st.pop(); part.append(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g not in seen: seen.add(g); st.append(g)
            parts.append((sum(f.calc_area() for f in part), part))
        parts.sort(key=lambda x: -x[0]); o.data.materials.clear()
        for n in ('body_part', 'windows_part', 'trim_part'):
            m = bpy.data.materials.new(n); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.02, .02, .02, 1); o.data.materials.append(m)
        for i, (a, part) in enumerate(parts):
            z = [(o.matrix_world @ v.co).z for f in part for v in f.verts]
            for f in part: f.material_index = 0 if i in C['panels'][o.name] else 1 if a > 4000 and min(z) > 230 and max(z) < 346 else 2
        bm.to_mesh(o.data); bm.free()
KCOL = dict(Paint=C['color'], Chrome=(.72, .73, .75), Trim=(.022, .022, .024), Skid=(.33, .34, .35), Alu=(.5, .5, .52), Plate=(.75, .76, .74), Glass=(.02, .025, .03), LED=(.9, .9, .85), LED_Red=(.5, .02, .02), Lens_Red=(.35, .01, .01), Lens_Tail=(.45, .01, .01), Lens_Clear=(.9, .92, .95))
if C.get('split'):   # model ships without usable materials: decide part by part
    P = np.concatenate([np.array([(o.matrix_world @ v.co)[:] for v in o.data.vertices]) for o in ms]); Rz = Matrix.Rotation(math.radians(C['yaw']), 4, 'Z'); P = P @ np.array(Rz.to_3x3()).T
    lo, hi = np.percentile(P, .02, axis=0), np.percentile(P, 99.98, axis=0); s = C['L'] / (hi[1] - lo[1]); mid = (lo + hi) / 2; T0 = Matrix.Scale(s, 4) @ Matrix.Translation((-mid[0], -mid[1], -lo[2])) @ Rz
    for o in ms:
        o.data = o.data.copy(); T1 = T0 @ o.matrix_world; bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005 / (s * o.matrix_world.to_scale()[0])); seen = set(); parts = []
        for f0 in bm.faces:
            if f0 in seen: continue
            st, part = [f0], []; seen.add(f0)
            while st:
                f = st.pop(); part.append(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g not in seen: seen.add(g); st.append(g)
            parts.append((sum(f.calc_area() for f in part), part))
        parts.sort(key=lambda x: -x[0]); slot = {}
        for i, (a, part) in enumerate(parts):
            q = np.array([(T1 @ v.co)[:] for f in part for v in f.verts]); k = C['split'](o.name, i, len(part), q.min(0), q.max(0))
            if k is None: continue
            if k not in slot: m = bpy.data.materials.get('K:' + k) or bpy.data.materials.new('K:' + k); slot[k] = len(o.data.materials); o.data.materials.append(m)
            for f in part: f.material_index = slot[k]
        bm.to_mesh(o.data); bm.free()
for o in ms:
    o.data = o.data.copy(); o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
    for md in list(o.modifiers): o.modifiers.remove(md)
for o in list(bpy.data.objects):
    if o not in ms: bpy.data.objects.remove(o)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active = ms[0]; bpy.ops.object.join(); body = bpy.context.object; body.name = 'Body'; me = body.data
me.transform(Matrix.Rotation(math.radians(C['yaw']), 4, 'Z'))
co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
lo, hi = np.percentile(co, .02, axis=0), np.percentile(co, 99.98, axis=0); s = C['L'] / (hi[1] - lo[1]); lo[2] = C.get('ground', lo[2]); mid = (lo + hi) / 2
print('## scale', round(s, 5), 'dims', ((hi - lo) * s).round(2))
me.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-mid[0], -mid[1], -lo[2])))
R, wb, W = C['R'], C['wb'], C['W']; fy = -C['L'] / 2 + C['fo']; ax = [fy, fy + wb]
# find the real axles from what touches the ground, then drop the original wheels
co = (co - [mid[0], mid[1], lo[2]]) * s
if C.get('axles'): ax = [(a - mid[1]) * s for a in C['axles']]
elif ID != 'lc300':
    low = co[(co[:, 2] < .10) & (np.abs(co[:, 0]) > W * .28) & (np.abs(co[:, 0]) < W * .62)]
    for i, sg in enumerate((-1, 1)):
        q = low[low[:, 1] * sg > .6]
        if len(q) > 20: a = (np.percentile(q[:, 1], 1) + np.percentile(q[:, 1], 99)) / 2; print('## axle', i, 'spec', round(ax[i], 2), 'found', round(a, 2), 'n', len(q)); ax[i] = float(a)
    # tyre radius from the extent of rubber around the axle
bm = bmesh.new(); bm.from_mesh(me); kill = []
# bodies that come without tyres sit on their sills, so lift them to the right height
if ID == 'lc300': bmesh.ops.translate(bm, verts=bm.verts, vec=(0, 0, .27))
for f in bm.faces:
    c = f.calc_center_median()
    if abs(c.x) > W / 2 - .46 and min(math.hypot(c.y - a, c.z - R) for a in ax) < C.get('Rk', R + .035): kill.append(f)
print('## removed wheel faces', len(kill), 'of', len(bm.faces)); bmesh.ops.delete(bm, geom=kill, context='FACES'); bm.to_mesh(me); bm.free()

# ---- normals: free models mix panel orientations, which shows up as dark patches in the paint
bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bm.faces.ensure_lookup_table()
dup = {}; twins = []
for f in bm.faces:
    k = frozenset(v.index for v in f.verts)
    if k in dup: twins.append(f)
    else: dup[k] = f
bmesh.ops.delete(bm, geom=twins, context='FACES_ONLY'); bm.normal_update()
from mathutils.bvhtree import BVHTree
tree = BVHTree.FromBMesh(bm); flips = 0
for f in bm.faces:
    c, n = f.calc_center_median(), f.normal
    if n.length < .5: continue
    a = tree.ray_cast(c + n * .002, n, 6)[0] is None; b = tree.ray_cast(c - n * .002, -n, 6)[0] is None
    if a == b: # both sides open or both closed: panels face away from the middle of the car
        a = n.dot(c - Vector((0, max(-C['L'] / 2 + 1.0, min(C['L'] / 2 - 1.0, c.y)), .85))) >= 0; b = not a
    if b: f.normal_flip(); flips += 1
print('## twins', len(twins), 'flipped', flips, 'of', len(bm.faces)); bm.to_mesh(me); bm.free()
if me.has_custom_normals:
    bpy.context.view_layer.objects.active = body; bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); bpy.ops.mesh.customdata_custom_splitnormals_clear()

# ---- materials
def cls(m, i):
    n = m.name; b = next((x for x in (m.node_tree.nodes if m.node_tree else []) if x.type == 'BSDF_PRINCIPLED'), None); col = tuple(b.inputs['Base Color'].default_value[:3]) if b else (.5,) * 3; al = b.inputs['Alpha'].default_value if b else 1; tex = b and b.inputs['Base Color'].is_linked
    if n.startswith('K:'): k = n[2:].split('.')[0]; return k, KCOL[k], False
    if any(x in n for x in C.get('lamp', [])): return 'LED', (.9, .9, .85), False
    if any(p in n for p in C['paint']) and n not in C.get('notpaint', []): return 'Paint', C['color'] or col, tex
    if any(g in n for g in C['glass']) or .02 < al < .9 and max(col) < .16: return 'Glass', (.02, .025, .03), False
    if .02 < al < .9 and not (col[0] > .3 and col[1] < .3): return 'Lens_Clear', (.9, .92, .95), False
    if col[0] > .3 and col[1] < .24 and col[2] < .24: return 'Lens_Red', (.35, .01, .01), False
    return ('Chrome' if min(col) > .62 and not tex else 'Trim'), col, tex
seen = {}
for i, sl in enumerate(body.material_slots):
    m = sl.material; k, col, tex = cls(m, i); q = m
    if C.get('trim') and k in ('Trim', 'Chrome') and not m.name.startswith('K:'): k, col = ('LED', (.9, .9, .85)) if 'emissive' in m.name else ('Trim', C['trim'])
    if not tex: # flat colour: share one clean material per class and shade
        key = (k, tuple(round(c, 1) for c in col)); q = seen.get(key)
        if q is None:
            q = seen[key] = bpy.data.materials.new(f'{k}_{len(seen)}' if k not in ('Glass', 'Lens_Red', 'Lens_Clear', 'Lens_Tail', 'LED', 'LED_Red') else k); q.use_nodes = True; b = q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*col, 1)
            b.inputs['Metallic'].default_value = {'Paint': .3, 'Chrome': .85}.get(k, 0); b.inputs['Roughness'].default_value = {'Paint': .35, 'Chrome': .28, 'Glass': .04, 'Lens_Red': .2, 'Lens_Clear': .03}.get(k, .62)
            if k in ('Glass', 'Lens_Clear', 'Lens_Tail'): b.inputs['Alpha'].default_value = dict(Glass=.45, Lens_Clear=.16, Lens_Tail=.5)[k]
    else: m.name = k + '_tex_' + str(i)
    sl.material = q
n = len(me.polygons)
if n > 420000: # thin out everything except paint and glass
    vg = body.vertex_groups.new(name='d'); pi = {i for i, sl in enumerate(body.material_slots) if sl.material.name.startswith(('Paint', 'Glass'))}; keep = set(); [keep.update(p.vertices) for p in me.polygons if p.material_index in pi]
    vg.add([v.index for v in me.vertices if v.index not in keep], 1, 'REPLACE'); d = body.modifiers.new('d', 'DECIMATE'); d.ratio = max(.12, 380000 / n); d.vertex_group = 'd'; bpy.context.view_layer.objects.active = body; bpy.ops.object.modifier_apply(modifier='d'); body.vertex_groups.clear()
bpy.ops.object.select_all(action='DESELECT'); body.select_set(True); bpy.context.view_layer.objects.active = body
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(33)); wn = body.modifiers.new('w', 'WEIGHTED_NORMAL'); wn.keep_sharp = True; wn.weight = 60; bpy.ops.object.modifier_apply(modifier='w')
print('## polys', n, '->', len(me.polygons))

# ---- gear
def mat(n, c, r=.6, mt=0, e=0):
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = r; b.inputs['Metallic'].default_value = mt; return m
BLK, ALU, ORG, LED, GRN = mat('Tube_Black', (.018, .018, .02), .5, .3), mat('Alu', (.5, .5, .52), .4, .9), mat('Board_Orange', (.62, .15, .01), .6), mat('LED', (.9, .9, .85), .1), mat('Jerry_Green', (.05, .075, .03), .6); parts = []
def add(o, m): o.data.materials.clear(); o.data.materials.append(m); parts.append(o); return o
def cube(c, d, m, rot=(0, 0, 0), bev=.008):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.object; o.scale = d; bpy.ops.object.transform_apply(location=False, rotation=False)
    b = o.modifiers.new('b', 'BEVEL'); b.width = min(bev, min(d) * .4); b.segments = 2; bpy.ops.object.modifier_apply(modifier='b'); return add(o, m)
def tube(pts, r, m, cyc=False):
    cu = bpy.data.curves.new('t', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 4; sp = cu.splines.new('POLY'); P = [Vector(p) for p in pts]; Q = [P[0]]
    for i in range(1, len(P) - 1): # round the corners
        a, b, c = P[i - 1], P[i], P[i + 1]; k = min(.09, (a - b).length * .45, (c - b).length * .45); p, q = b + (a - b).normalized() * k, b + (c - b).normalized() * k
        Q += [p.lerp(b, t).lerp(b.lerp(q, t), t) for t in (0, .25, .5, .75, 1)]
    Q.append(P[-1]); sp.points.add(len(Q) - 1); [setattr(sp.points[i], 'co', (*q, 1)) for i, q in enumerate(Q)]
    o = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(o); bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.convert(target='MESH'); return add(bpy.context.object, m)
T = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons]); down = lambda x, y: (T.ray_cast(Vector((x, y, 4)), Vector((0, 0, -1)))[0] or Vector((0, 0, 0))).z
ys = np.arange(-C['L'] / 2, C['L'] / 2, .04); zs = np.array([down(.25, y) for y in ys]); H = zs.max(); roof = ys[zs > H - .10]; y0, y1 = roof.min() + .12, roof.max() - .08; RW = min(.60, W * .32); zr = H + .09; G = C['gear'].split(); print('## roof', round(H, 2), round(y0, 2), round(y1, 2))
if 'rack' in G:
    tube([(-RW, y0, zr), (RW, y0, zr), (RW, y1, zr), (-RW, y1, zr), (-RW, y0, zr), (-RW + .1, y0, zr)], .02, BLK); tube([(-RW, y0 + .1, zr + .09), (-RW, y1, zr + .09), (RW, y1, zr + .09), (RW, y0 + .1, zr + .09)], .014, BLK)
    for y in np.arange(y0 + .1, y1, .17): cube((0, y, zr), (RW * 2, .075, .016), BLK)
    for y in np.linspace(y0 + .1, y1 - .1, 4):
        for sx in (-1, 1): cube((sx * RW, y, H + .03), (.03, .06, .14), BLK); cube((sx * RW, y, zr + .045), (.02, .02, .09), BLK)
if 'bar' in G:
    by = y0 - .02 if 'rack' in G else roof.min() + .05; bz = zr + .04 if 'rack' in G else down(0, by) + .07; bw = RW * 1.7
    cube((0, by, bz), (bw, .06, .075), BLK); nled = 14
    for i in range(nled): cube(((i - (nled - 1) / 2) * bw / nled * .97, by - .031, bz), (bw / nled * .82, .012, .052), LED, bev=.003)
    if 'rack' not in G: [cube((sx * bw * .45, by + .02, bz - .05), (.03, .04, .08), BLK) for sx in (-1, 1)]
if 'boards' in G:
    for sx in (-1, 1):
        cube((sx * (RW - .16), (y0 + y1) / 2 + .25, zr + .055), (.30, 1.12, .035), ORG, (0, sx * .10, 0)); [cube((sx * (RW - .16), (y0 + y1) / 2 + .25 + k * .13, zr + .078), (.24, .05, .02), ORG, (0, sx * .10, 0)) for k in range(-4, 5)]
if 'cans' in G:
    for i in range(3): cube((-RW + .22 + i * .19, y1 - .28, zr + .19), (.165, .35, .30), GRN, bev=.03); cube((-RW + .22 + i * .19, y1 - .28, zr + .35), (.03, .2, .02), GRN)
    cube((RW - .30, y1 - .62, zr + .14), (.52, .78, .22), BLK, bev=.03); cube((0, y0 + .55, zr + .13), (.95, .62, .19), mat('Canvas', (.17, .16, .12), .9), bev=.05)
if 'slider' in G:
    for sx in (-1, 1):
        x = sx * (W / 2 - .02); a, b = ax[0] + R + .22, ax[1] - R - .22; tube([(x - sx * .22, a - .02, .50), (x, a + .08, .47), (x, b - .08, .47), (x - sx * .22, b + .02, .50)], .032, BLK); tube([(x - sx * .13, a + .06, .50), (x - sx * .13, b - .06, .50)], .025, BLK)
        for y in np.linspace(a + .12, b - .12, 5): cube((x - sx * .06, y, .487), (.13, .03, .03), BLK)
if 'bull' in G:
    fr = lambda x, z: (T.ray_cast(Vector((x, -5, z)), Vector((0, 1, 0)))[0] or Vector((0, -C['L'] / 2, 0))).y
    w = .46; zt = 1.02; yb, yt = fr(w, .62) - .07, min(fr(w, zt), fr(0, zt), fr(w, .85)) - .07; tube([(-w - .04, yb + .10, .42), (-w, yb, .52), (-w, yt, zt), (w, yt, zt), (w, yb, .52), (w + .04, yb + .10, .42)], .035, BLK); tube([(-w, (yb + yt) / 2, .77), (w, (yb + yt) / 2, .77)], .024, BLK)
    cube((0, yb + .04, .47), (1.0, .10, .13), BLK, bev=.02); cube((0, yb - .025, .47), (.26, .04, .075), ALU, bev=.01)
    for sx in (-1, 1): # round driving lights
        bpy.ops.mesh.primitive_cylinder_add(radius=.095, depth=.07, location=(sx * .24, yt - .045, zt - .13), rotation=(math.pi / 2, 0, 0), vertices=28); add(bpy.context.object, BLK); bpy.ops.mesh.primitive_cylinder_add(radius=.083, depth=.012, location=(sx * .24, yt - .083, zt - .13), rotation=(math.pi / 2, 0, 0), vertices=28); add(bpy.context.object, LED)
if 'snorkel' in G:
    side = lambda y, z: (T.ray_cast(Vector((-3, y, z)), Vector((1, 0, 0)))[0] or Vector((-W / 2, 0, 0))).x; pyl = next(y for y, z in zip(ys, zs) if z > H - .12); hood = pyl - .85; zb = 1.02
    tube([(side(hood, zb) - .02, hood, zb), (side(hood + .35, zb + .03) - .045, hood + .35, zb + .04), (side(hood + .45, zb + .1) - .045, hood + .5, zb + .14), (min(side(pyl, H - .2), side(pyl, H - .3)) - .05, pyl - .02, H - .05), (side(pyl, H - .2) - .05, pyl - .02, H + .12)], .040, BLK); cube((side(pyl, H - .2) - .05, pyl - .04, H + .19), (.12, .15, .13), BLK, bev=.03)

# ---- wheels and steering wheel borrowed from the separate-wheel 4x4 set
def steal(names):
    old = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{OUT}/expedition-4x4.glb'); new = [o for o in bpy.data.objects if o not in old]; r = {}
    for n in names:
        o = next(q for q in new if q.name.split('.')[0] == n); g = [q for q in [o] + list(o.children_recursive) if q.type == 'MESH']; bpy.ops.object.select_all(action='DESELECT'); M = o.matrix_world.copy()
        for q in g: q.data = q.data.copy(); q.data.transform(Matrix.Translation(-M.translation) @ q.matrix_world)
        for q in g: q.parent = None; q.matrix_world = Matrix(); q.select_set(True)
        bpy.context.view_layer.objects.active = g[0]
        if len(g) > 1: bpy.ops.object.join()
        r[n] = bpy.context.view_layer.objects.active; new = [q for q in new if q.name in bpy.data.objects]
    for q in list(bpy.data.objects):
        if q not in old and q not in r.values(): bpy.data.objects.remove(q)
    return r
wh = steal(['Wheel_FL', 'Wheel_FR', 'Wheel_RL', 'Wheel_RR', 'Steering_Wheel'])
if 'spare' in G:
    sp = wh['Wheel_FL'].copy(); sp.data = sp.data.copy(); sp.data.transform(Matrix.Translation((0, y1 - .52, zr + .15)) @ Matrix.Rotation(math.pi / 2, 4, 'Y')); bpy.context.scene.collection.objects.link(sp); parts.append(sp)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in parts + [body]]; bpy.context.view_layer.objects.active = body; bpy.ops.object.join(); body = bpy.context.object; body.name = body.data.name = 'Body'
for n, o in wh.items():
    o.name = n
    if n == 'Steering_Wheel': o.location = (.38, y0 - .12 - .28, H - .72); continue # hidden behind tinted glass; keeps the node contract
    k = R / .41; o.data.transform(Matrix.Scale(k, 4)); o.name = n; o.location = ((1 if n[-1] == 'L' else -1) * (W / 2 - .165), ax[0 if n[6] == 'F' else 1], R)
bpy.data.objects.remove(wh['Steering_Wheel']); e = bpy.data.objects.new('Steering_Wheel', None); bpy.context.scene.collection.objects.link(e); e.location = (.38, y0 - .3, H - .7)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=f'{OUT}/{ID}.glb', export_format='GLB', export_image_format='JPEG', export_yup=True, export_tangents=False, export_vertex_color='NONE')
print('## saved', ID, os.path.getsize(f'{OUT}/{ID}.glb') // 1000, 'kB', 'materials', len(body.data.materials))
if PV:
    s = bpy.context.scene; w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.75, .85, 1, 1); l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 3.5; l.rotation_euler = (.8, .25, .6); s.collection.objects.link(l)
    bpy.ops.mesh.primitive_plane_add(size=60); s.render.engine = 'CYCLES'; s.cycles.samples = 14; s.render.resolution_x = 640; s.render.resolution_y = 400; cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(cam); s.camera = cam; cam.location = (3.9, -5.6, 2.4); cam.rotation_euler = (Vector((0, -.1, .95)) - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = 38; s.render.filepath = f'{PV}/{ID}.png'; bpy.ops.render.render(write_still=True)
