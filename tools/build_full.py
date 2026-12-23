"""Turns a downloaded car that already has its own textures, cabin and wheels into a game vehicle.
  blender -b --disable-autoexec --python build_full.py -- <id> <raw.glb> <out dir> [preview prefix]
Output nodes: Body, Wheel_FL/FR/RL/RR, Brake_FL.. (calipers: they steer but do not spin), Steering_Wheel. Forward is glTF +Z (Blender -Y).
Materials called In_* belong to the cabin; split_inside.py puts them into nodes of their own. Prints the numbers the game needs."""
import bpy, math, os, re, sys
import numpy as np
from mathutils import Matrix, Vector
ID, SRC, OUT = sys.argv[sys.argv.index('--') + 1:][:3]; PV = (sys.argv[sys.argv.index('--') + 4:] or [None])[0]
# L: real length, m; tyre: material on the tyres; brake: calipers; inside: cabin; names: pattern -> name the game knows; faces: how many triangles are left
C = dict(
    m4=dict(L=4.69, tyre='^Scene_-_Root', brake='^amdb11_caliper', inside='^ARm4_(interior|color_interior|INT|int_|rgb|alcnt|crystal)|etk_gauges|etkc_screen', drop='engine', names=[('^ARm4_main$', 'Paint'), ('^ARm4_glass(_tinted)?$', 'Glass'), ('glass_head_tinted', 'Lens_Tail'), ('runninglight|lowbeam|highbeam', 'LED'), ('Light_D', 'Lens_Clear'), ('^mirror', 'Chrome')], colors={'LED': (.9, .93, 1)}),
    runner06=dict(L=4.80, tyre='^Tyres', names=[('^Main_Paint', 'Paint'), ('^Glass', 'Glass'), ('^Tail_Lights', 'Lens_Tail'), ('^Chrome|^Mirrors', 'Chrome')], colors={'Paint': (.40, .012, .010)}),
    hummer=dict(L=5.0, tyre='^tire', inside='Leather|Fabric|Cerpet|floor_F|^seat|stitches|Gold|SW_|Airbag|[Ss]creen|Speaker|Sepaker|Star_Black|SQ_Plas|LineP_', names=[('^CarPaint', 'Paint'), ('^Windows1|^D_glass', 'Glass'), ('^Light_glass1', 'Lens_Clear'), ('^red_glass', 'Lens_Tail'), ('^Light_Cold', 'LED'), ('^Chrome1', 'Chrome')]),
    jeep41=dict(L=4.33, tyre='^tyre$', brake='^calliper', inside='^interior$|^blk_mat_1$|^nrm_tex', drop='^Shadow', names=[('^bodypaint_A', 'Paint'), ('^Back_Glass', 'Glass'), ('^Outer_glass|^Glass$|^light_gls|^White_Glass', 'Lens_Clear'), ('^Red_Glass', 'Lens_Tail')]),
    lc250=dict(L=4.925, faces=380000, tyre='^(side_)?tire', inside='Cuero|^floor|^seatb|^display|^roof$|^red_plastic|^gray_plastic', names=[('^CarPaint$', 'Paint'), ('^Window|^Dark_glass', 'Glass'), ('^Light_glass', 'Lens_Clear'), ('^red_glasss', 'Lens_Tail'), ('^mirror', 'Chrome')]),
    lc300vx=dict(L=4.985, tyre='Suspension_B1', inside='Cabin|Dashboard', drop='Engine', names=[('1350010001', 'Paint'), ('Glass_011', 'Glass'), ('Glass_Light', 'Lens_Clear'), ('^phong1', 'Lens_Tail'), ('Mirror', 'Chrome')]),
    porsche=dict(L=4.573, tyre='Wheel1A', brake='Callipers', inside='Interior', names=[('Paint_', 'Paint'), ('Window', 'Glass'), ('^RED_GLASS', 'Lens_Tail')]),
    mustang=dict(L=4.82, tyre='Wheel1A', brake='Callipers|phong4', inside='Interior|in_emiss', names=[('2024Paint', 'Paint'), ('2024Window', 'Glass'), ('red_glass', 'Lens_Tail'), ('orange_glass', 'Lens_Clear'), ('mirror', 'Chrome')]),
    cobra=dict(L=3.96, tyre='Wheel2A', brake='CaliperB', inside='Interior', drop='Engine0BEngine', names=[('OEMPaint', 'Paint'), ('GlassMtl', 'Glass'), ('GlassRed', 'Lens_Tail'), ('GlassAmber', 'Lens_Clear')]))[ID]
FACES = C.get('faces', 300000); LOOSE = {'Glass': (.02, .025, .03), 'Lens_Clear': (.9, .92, .95), 'Lens_Tail': (.45, .01, .01)}
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=SRC)
ms = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons)]
# ---- colours kept in the vertices go into the material, everything else hangs straight on its texture
tint = {}
for o in ms:
    a = o.data.color_attributes
    if len(a):
        v = np.empty(len(a[0].data) * 4, 'f'); a[0].data.foreach_get('color', v); v = v.reshape(-1, 4)[:, :3]; dom = a[0].domain; mi = np.empty(len(o.data.polygons), int); o.data.polygons.foreach_get('material_index', mi)
        if dom == 'CORNER': n = np.empty(len(o.data.polygons), int); o.data.polygons.foreach_get('loop_total', n); f = np.repeat(mi, n)
        else: f = np.zeros(len(v), int) + mi[0]
        for i, m in enumerate(o.data.materials):
            q = v[f == i]
            if m and len(q): t = tint.setdefault(m.name, [np.zeros(3), 0]); t[0] += q.sum(0); t[1] += len(q)
def kind(n):
    if re.search(C.get('inside', '^$'), n): return 'In_' + re.sub(r'\W', '_', n)[-24:]
    return next((k for p, k in C['names'] if re.search(p, n)), 'Tyre' if n and re.search('^(Tyres|Scene_-_Root)', n) else 'Trim_' + re.sub(r'\W', '_', n)[-28:])
for m in list(bpy.data.materials):
    if not m.use_nodes: continue
    raw = m.name; b = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None); k = kind(raw)
    if b is None: m.name = k; continue
    link = b.inputs['Base Color'].links; tex = None
    if link and (raw in tint or not any(n.type == 'TEX_IMAGE' for n in m.node_tree.nodes)):
        todo = [link[0].from_node]
        while todo:
            n = todo.pop()
            if n.type == 'TEX_IMAGE' and tex is None: tex = n
            todo += [l.from_node for i in n.inputs for l in i.links]
        fac = [i.default_value[:3] for n in m.node_tree.nodes if n.type == 'MIX' for i in n.inputs if i.type == 'RGBA' and not i.links]
        m.node_tree.links.remove(link[0])
        if tex: m.node_tree.links.new(tex.outputs['Color'], b.inputs['Base Color'])
        c = tint[raw][0] / tint[raw][1] if raw in tint else np.ones(3); f = np.array(fac[0]) if fac and not tex else np.ones(3); b.inputs['Base Color'].default_value = (*np.clip(c * f, 0, 1), 1)
        if tex and c.min() < .8: print('KM note: tinted texture', raw, c.round(2))
    own = C.get('colors', {}).get(k) or LOOSE.get(k)
    if own:
        for l in list(b.inputs['Base Color'].links) + list(b.inputs['Alpha'].links): m.node_tree.links.remove(l)
        b.inputs['Base Color'].default_value = (*own, 1)
        if k in LOOSE: b.inputs['Alpha'].default_value = .4
    m['raw'] = raw; m.name = k
raw_of = lambda m: m.get('raw', m.name) if m else ''
# ---- one mesh in metres, standing on its tyres, nose to -Y
for o in ms:
    o.data = o.data.copy(); o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix(); o.modifiers.clear()
    for a in list(o.data.color_attributes): o.data.color_attributes.remove(a)
    for i, u in enumerate(list(o.data.uv_layers)):
        if i == 0: u.name = 'UVMap'
    while len(o.data.uv_layers) > 1: o.data.uv_layers.remove(o.data.uv_layers[-1])
for o in list(bpy.data.objects):
    if o not in ms or (C.get('drop') and all(re.search(C['drop'], raw_of(m)) for m in o.data.materials)): bpy.data.objects.remove(o)
def only(a): bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in a]; bpy.context.view_layer.objects.active = a[0]
def pts(o): v = np.empty(len(o.data.vertices) * 3, 'f'); o.data.vertices.foreach_get('co', v); return v.reshape(-1, 3)
ms = list(bpy.data.objects); only(ms); bpy.ops.object.join(); car = bpy.context.object
P = pts(car); lo, hi = P.min(0), P.max(0); s = C['L'] / (hi[1] - lo[1]); car.data.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])))
only([car]); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT'); ms = list(bpy.data.objects)
name = lambda o: o.data.materials[o.data.polygons[0].material_index].name
count = lambda o: len(o.data.polygons)
big = [o for o in ms if not name(o).startswith(('Paint', 'Glass', 'Lens', 'LED')) and count(o) > 6000]; rest = sum(map(count, ms)) - sum(map(count, big)); have = sum(map(count, big)); room = max(FACES - rest, 90000)
lim = 0
if have > room: # the heaviest materials give most: everything above one common size is cut down to it, softly
    a, b_ = .1, 1.0
    for _ in range(40): p = (a + b_) / 2; t = sum(count(o) ** p * 6000 ** (1 - p) for o in big); a, b_ = (p, b_) if t < room else (a, p)
    lim = a
    for o in big:
        r = (count(o) ** lim * 6000 ** (1 - lim)) / count(o); only([o]); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0001); bpy.ops.object.mode_set(mode='OBJECT'); d = o.modifiers.new('d', 'DECIMATE'); d.ratio = r; print('KM thinner', name(o), count(o), '-> x%.2f' % r); bpy.ops.object.modifier_apply(modifier='d')
        if o.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
# ---- wheels: found by the tyres, then every loose piece that lies wholly inside the drum of a wheel turns with it
T = np.concatenate([pts(o) for o in ms if re.search(C['tyre'], raw_of(bpy.data.materials[name(o)]))]); W = C['L'] and max(abs(T[:, 0])); T = T[abs(T[:, 0]) > W * .45]; hub = {} # a spare under the floor lies further in
for n, sx, sy in (('FL', 1, -1), ('FR', -1, -1), ('RL', 1, 1), ('RR', -1, 1)):
    q = T[(T[:, 0] * sx > 0) & (T[:, 1] * sy > 0)]; rim = q[abs(q[:, 0]) > W * .86]; u, w = rim.min(0), rim.max(0); q = q[(np.hypot(q[:, 1] - (u[1] + w[1]) / 2, q[:, 2] - (u[2] + w[2]) / 2) < (w[2] - u[2]) * .56) & (abs(q[:, 0]) > W * .66)]; a, b = q.min(0), q.max(0); hub[n] = ((a + b) / 2, (b[2] - a[2]) / 2, b[0] - a[0])
print('KM', ID, 'dims', ((hi - lo) * s).round(2), {k: (v[0].round(3).tolist(), round(float(v[1]), 3), round(float(v[2]), 3)) for k, v in hub.items()}, 'faces', sum(map(count, ms)))
def islands(o):
    v = pts(o); _, key = np.unique(np.round(v, 4), axis=0, return_inverse=True); key = key.ravel(); nl = len(o.data.loops); lv = np.empty(nl, int); o.data.loops.foreach_get('vertex_index', lv); lt = np.empty(count(o), int); o.data.polygons.foreach_get('loop_total', lt); ls = np.empty(count(o), int); o.data.polygons.foreach_get('loop_start', ls)
    lab = np.arange(key.max() + 1); face = np.repeat(np.arange(count(o)), lt); kv = key[lv]; first = kv[ls][face]
    while True: # labels sink along the edges of the faces until nothing changes
        low = np.full(count(o), 1 << 40); np.minimum.at(low, face, lab[kv]); new = lab.copy(); np.minimum.at(new, kv, low[face]); new = new[new]
        if (new == lab).all(): break
        lab = new
    fl = lab[first[ls]]; _, fl = np.unique(fl, return_inverse=True); n = fl.max() + 1; a = np.full((n, 3), 1e9); b = -a; w = v[lv]; np.minimum.at(a, fl[face], w); np.maximum.at(b, fl[face], w); return fl, a, b
parts = {}
def cut(o, sel, to): # moves faces into an object of their own
    if not sel.any(): return o
    if sel.all(): parts.setdefault(to, []).append(o); return None
    only([o]); before = set(bpy.data.objects); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_mode(type='FACE'); bpy.ops.mesh.select_all(action='DESELECT'); bpy.ops.object.mode_set(mode='OBJECT'); o.data.polygons.foreach_set('select', sel.astype(bool)); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.separate(type='SELECTED'); bpy.ops.object.mode_set(mode='OBJECT')
    parts.setdefault(to, []).append(next(q for q in bpy.data.objects if q not in before)); return o
H = (hi[2] - lo[2]) * s; mats = {}
def dress(o, n):
    if n not in mats: m = bpy.data.materials[name(o)].copy(); m.name = n; mats[n] = m
    o.data.materials.clear(); o.data.materials.append(mats[n]); o.data.polygons.foreach_set('material_index', np.zeros(count(o), int))
for o in ms:
    n = name(o); raw = raw_of(bpy.data.materials[n]); m = bpy.data.materials[n]; o.data.materials.clear(); o.data.materials.append(m); o.data.polygons.foreach_set('material_index', np.zeros(count(o), int)); stop = C.get('brake') and re.search(C['brake'], raw)
    for k, (c, r, w) in hub.items():
        if o is None: break
        fl, a, b = islands(o); mid = (a + b) / 2; far = np.hypot(np.maximum(abs(a[:, 1] - c[1]), abs(b[:, 1] - c[1])), 0) < r * 1.02; high = np.maximum(abs(a[:, 2] - c[2]), abs(b[:, 2] - c[2])) < r * 1.02
        side = (abs(mid[:, 0] - c[0]) < w * .5 + .02) & (b[:, 0] - a[:, 0] < w * 1.15 + .02); o = cut(o, (far & high & side)[fl], ('Brake_' if stop else 'Wheel_') + k)
    if o is None: continue
    if n.startswith('Glass'): # lamp covers share the material of the windows
        fl, a, b = islands(o); o = cut(o, ((b[:, 2] < H * .67) & (a[:, 1] > 0))[fl], 'rears')
        if o: fl, a, b = islands(o); o = cut(o, (b[:, 2] < H * .67)[fl], 'covers')
    elif n.startswith('LED'): fl, a, b = islands(o); o = cut(o, (a[:, 1] > 0)[fl], 'stops')
    elif n.startswith('Lens_Clear'): fl, a, b = islands(o); o = cut(o, (a[:, 1] > H * .5)[fl], 'rears')
    if o: parts.setdefault('Body', []).append(o)
for k, n in (('covers', 'Lens_Clear'), ('rears', 'Lens_Tail'), ('stops', 'LED_Red')):
    for o in parts.pop(k, []):
        rear = k != 'covers'; dress(o, n); m = o.data.materials[0]; b = next(q for q in m.node_tree.nodes if q.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (.45, .01, .01, 1) if rear else (.9, .92, .95, 1); parts['Body'].append(o)
made = {}
for k, a in parts.items(): only(a); (bpy.ops.object.join() if len(a) > 1 else None); o = bpy.context.object; o.name = k; o.data.name = k; made[k] = o
low = min(v[0][2] - v[1] for v in hub.values())
for k, o in made.items():
    if k == 'Body': o.data.transform(Matrix.Translation((0, 0, -low))); continue
    c, r, _ = hub[k[-2:]]; o.data.transform(Matrix.Translation((-c[0], -c[1], -c[2]))); o.location = (c[0], c[1], r)
B = made['Body']; ix = {m.name: i for i, m in enumerate(B.data.materials)}; v = pts(B); mi = np.empty(count(B), int); B.data.polygons.foreach_get('material_index', mi); lt = np.empty(count(B), int); B.data.polygons.foreach_get('loop_total', lt); lv = np.empty(len(B.data.loops), int); B.data.loops.foreach_get('vertex_index', lv); lm = np.repeat(mi, lt)
of = lambda p: v[lv[np.isin(lm, [i for n, i in ix.items() if n.startswith(p)])]]
G = of('Glass'); mid = G[abs(G[:, 0]) < .3]; F = mid[mid[:, 1] < np.median(G[:, 1])]; base = F[np.argmin(F[:, 1])]; roof = F[np.argmax(F[:, 2])]; print('KM screen %s [%.2f, %.2f, %.2f, %.2f]' % (ID, base[2], -base[1], roof[2], -roof[1]), 'body', count(B), 'wheel', {k: count(o) for k, o in made.items() if k != 'Body'})
for p in ('Lens_Clear', 'LED', 'Lens_Tail'):
    q = of(p); q = q[q[:, 0] > .2]
    for f, w in ((q[q[:, 1] < 0], 'front'), (q[q[:, 1] > 0], 'rear')):
        if len(f): print('KM lamp', ID, p, w, 'x %.2f..%.2f' % (f[:, 0].min(), f[:, 0].max()), 'height %.2f..%.2f' % (f[:, 2].min(), f[:, 2].max()), 'ahead %.2f..%.2f' % (-f[:, 1].max(), -f[:, 1].min()))
e = bpy.data.objects.new('Steering_Wheel', None); bpy.context.scene.collection.objects.link(e); e.location = (.37, base[1] + .72, base[2] - .10)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=f'{OUT}/{ID}.glb', export_format='GLB', export_yup=True, export_tangents=False, export_vertex_color='NONE', export_image_format='AUTO', use_selection=True)
print('KM saved', ID, os.path.getsize(f'{OUT}/{ID}.glb') // 1000, 'kB', [m.name for m in B.data.materials])
if PV:
    s = bpy.context.scene; W = bpy.data.worlds.new('w'); s.world = W; W.use_nodes = True; W.node_tree.nodes['Background'].inputs[0].default_value = (.35, .4, .48, 1); l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 2.5; l.rotation_euler = (.7, .3, .5); s.collection.objects.link(l); bpy.ops.mesh.primitive_plane_add(size=60)
    s.render.engine = 'BLENDER_EEVEE'; s.render.resolution_x = 800; s.render.resolution_y = 450; c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera = c; c.data.lens = 40
    for i, p in enumerate(((3.9, -5.3, 1.8), (3.7, 5.5, 2.0))): c.location = p; c.rotation_euler = (Vector((0, 0, .7)) - c.location).to_track_quat('-Z', 'Y').to_euler(); s.render.filepath = f'{PV}_{i}.png'; bpy.ops.render.render(write_still=True)
