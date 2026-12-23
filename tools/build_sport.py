"""Turns a downloaded road car into a game vehicle and keeps its own wheels: real scale, four separate wheels, clean materials, a plain cabin.
  blender -b --disable-autoexec --python build_sport.py -- <id> <raw.glb> <out dir> [preview prefix]
Output nodes: Body, Wheel_FL/FR/RL/RR, Steering_Wheel. Forward is glTF +Z (Blender -Y). Prints the numbers the game needs."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector
ID, SRC, OUT = sys.argv[sys.argv.index('--') + 1:][:3]; PV = (sys.argv[sys.argv.index('--') + 4:] or [None])[0]
# length in metres, wheel radius, turn about z; wheel: materials that turn; kinds: material -> class
C = dict(
    challenger=dict(L=5.02, R=.355, yaw=0, wheel=['RIMS_BLACK', 'Tire', 'Material.012', 'visse.001', 'plaquette_de_frein.001', 'Material'], color=(.62, .10, .008), cabin=True,
        kinds={'Carosserie': 'Paint', 'Material.001': 'Glass', 'Glace': 'Lens_Clear', 'Material.003': 'LED', 'Light_RED': 'LED_Halo', 'Material.006': 'Lens_Red', 'Material.015': 'Lens_Red', 'Material.004': 'Lens_Red', 'Chrom': 'Chrome', 'Miror': 'Chrome', 'Tire': 'Tyre'}),
    huracan=dict(L=4.46, R=.345, yaw=0, wheel=['RIMS_BLACK', 'RIMS_WHITE', 'Tire', 'visse.001', 'plaquette_de_frein.001'], color=(.10, .30, .012), drop=['Toit', 'Material.013'], cabin=True, faces=230000,
        kinds={'Carrosserie': 'Paint', 'window': 'Glass', 'Vitres': 'Glass', 'f_light1': 'Chrome', 'f_light2': 'LED', 'f_light3': 'LED', 'Head': 'Lens_Clear', 'r_light0': 'Lens_Red', 'r_light2': 'Lens_Red', 'r_light3': 'Lens_Red', 'r_light4': 'Lens_Red', 'Miroir': 'Chrome', 'Chrome': 'Trim', 'CHrom': 'Chrome', 'Tire': 'Tyre'}))[ID]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=SRC)
LOOK = dict(Paint=(C['color'], .3, .3, 1), Glass=((.02, .025, .03), 0, .04, .5), Lens_Clear=((.9, .92, .95), 0, .03, .16), LED=((.9, .9, .85), 0, .1, 1), LED_Halo=((.9, .9, .85), 0, .1, 1), Lens_Red=((.35, .01, .01), 0, .2, 1), Chrome=((.7, .71, .73), .9, .2, 1), Trim=((.022, .022, .024), .1, .5, 1), Tyre=((.025, .025, .026), 0, .92, 1), Cabin=((.02, .02, .022), 0, .8, 1), Seat=((.05, .045, .042), 0, .7, 1))
def look(k):
    n = 'LED' if k == 'LED_Halo' else k; m = bpy.data.materials.get('K' + n)
    if m is None:
        c, mt, r, a = LOOK[k]; m = bpy.data.materials.new('K' + n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = mt; b.inputs['Roughness'].default_value = r; b.inputs['Alpha'].default_value = a
    return m
def bake(o): o.data = o.data.copy(); o.data.transform(o.matrix_world); o.parent = None; o.matrix_world = Matrix()
def join(a, n):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in a]; bpy.context.view_layer.objects.active = a[0]
    if len(a) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = n; return o
ms = [o for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons)]; [bake(o) for o in ms]
for o in list(bpy.data.objects):
    if o not in ms or o.data.materials[0].name in C.get('drop', []): bpy.data.objects.remove(o)
ms = list(bpy.data.objects); rot = Matrix.Rotation(math.radians(C['yaw']), 4, 'Z'); [o.data.transform(rot) for o in ms]
co = lambda o: np.array([v.co[:] for v in o.data.vertices])
P = np.concatenate([co(o) for o in ms]); lo, hi = P.min(0), P.max(0); s = C['L'] / (hi[1] - lo[1]); T = Matrix.Scale(s, 4) @ Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2])); [o.data.transform(T) for o in ms]
turn = [o for o in ms if o.data.materials[0].name in C['wheel']]; body = [o for o in ms if o not in turn]
ty = np.concatenate([co(o) for o in turn if o.data.materials[0].name == 'Tire']); hub = {}
for n, sx, sy in (('FL', 1, -1), ('FR', -1, -1), ('RL', 1, 1), ('RR', -1, 1)): q = ty[(ty[:, 0] * sx > 0) & (ty[:, 1] * sy > 0)]; a, b = q.min(0), q.max(0); hub[n] = ((a + b) / 2, (b[2] - a[2]) / 2, b[0] - a[0])
print('KM', ID, 'dims', ((hi - lo) * s).round(2), {k: (v[0].round(3).tolist(), round(float(v[1]), 3), round(float(v[2]), 3)) for k, v in hub.items()})
def thin(o, faces, keep=()):
    n = len(o.data.polygons)
    if n <= faces: return
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = faces / n; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier='d')
def tidy(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0003); bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=.0001); bm.to_mesh(o.data); bm.free()
    if o.data.has_custom_normals: bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.mesh.customdata_custom_splitnormals_clear()
total = sum(len(o.data.polygons) for o in body); room = C.get('faces', 1e9) - sum(len(o.data.polygons) for o in body if C['kinds'].get(o.data.materials[0].name) in ('Paint', 'Glass')); rest = total - (C.get('faces', 1e9) - room)
for o in body:
    k = C['kinds'].get(o.data.materials[0].name, 'Trim'); tidy(o)
    if k not in ('Paint', 'Glass') and rest > room: thin(o, int(len(o.data.polygons) * room / rest))
for o in turn: tidy(o); n = len(o.data.polygons); thin(o, 14000)
for o in body + turn:
    for i, m in enumerate(o.data.materials): o.data.materials[i] = look(C['kinds'].get(m.name, 'Chrome' if m.name in ('RIMS_WHITE', 'Material.012', 'plaquette_de_frein.001', 'visse.001') else 'Trim'))
# ---- four wheels out of the joined ones, each around its own hub
w = join(turn, 'wheels'); made = []
for n, (c, r, _) in hub.items():
    o = w.copy(); o.data = w.data.copy(); bpy.context.scene.collection.objects.link(o); bm = bmesh.new(); bm.from_mesh(o.data); sx, sy = np.sign(c[0]), np.sign(c[1]); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().x * sx < 0 or f.calc_center_median().y * sy < 0], context='FACES'); bm.to_mesh(o.data); bm.free()
    o.data.transform(Matrix.Scale(C['R'] / r, 4) @ Matrix.Translation((-c[0], -c[1], -c[2]))); o.name = 'Wheel_' + n; o.location = (c[0], c[1], C['R']); made.append(o)
bpy.data.objects.remove(w)
lift = C['R'] - np.mean([v[1] for v in hub.values()]); [o.data.transform(Matrix.Translation((0, 0, lift))) for o in body]
G = np.concatenate([co(o) for o in body if o.data.materials[0].name == 'KGlass']); mid = G[np.abs(G[:, 0]) < .35]; mid = mid if len(mid) > 8 else G; F = mid[mid[:, 1] < np.median(G[:, 1])]; base = F[np.argmin(F[:, 1])]; top = F[np.argmax(F[:, 2])]
print('KM screen [%.2f, %.2f, %.2f, %.2f]' % (base[2], -base[1], top[2], -top[1]))
for k in ('KLED', 'KLens_Red'):
    q = np.concatenate([co(o) for o in body if o.data.materials[0].name == k]); q = q[q[:, 0] > .3]; print('KM lamp', k, 'left side min', q.min(0).round(2).tolist(), 'max', q.max(0).round(2).tolist())
extra = []
if C.get('cabin'): # the shells are empty: floor, dash and two seats behind the tinted glass
    y0, z0 = -base[1], base[2]; roof = G[:, 2].max()
    def cube(c, d, k, r=(0, 0, 0)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=r); o = bpy.context.object; o.scale = d; bpy.ops.object.transform_apply(location=False, rotation=True, scale=True); b = o.modifiers.new('b', 'BEVEL'); b.width = min(d) * .3; b.segments = 3; bpy.ops.object.modifier_apply(modifier='b'); o.data.materials.clear(); o.data.materials.append(look(k)); bake(o); extra.append(o)
    sy = float(top[1]) + .38
    cube((0, base[1] + .42, z0 - .12), (1.36, .5, .2), 'Cabin'); cube((0, sy - .1, .26), (1.4, 1.9, .06), 'Cabin'); cube((0, sy - .05, .42), (.22, 1.3, .22), 'Cabin')
    for sx in (-1, 1): cube((sx * .37, sy - .02, .40), (.48, .5, .16), 'Seat'); cube((sx * .37, sy + .30, .72), (.46, .14, .62), 'Seat', (-.24, 0, 0)); cube((sx * .37, sy + .41, min(1.08, roof - .12)), (.24, .09, .16), 'Seat', (-.2, 0, 0))
b = join(body + extra, 'Body')
for o in [b] + made: bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
for m in bpy.data.materials:
    if m.name.startswith('K'): m.name = m.name[1:]
e = bpy.data.objects.new('Steering_Wheel', None); bpy.context.scene.collection.objects.link(e); e.location = (.37, base[1] + .72, base[2] - .10)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=f'{OUT}/{ID}.glb', export_format='GLB', export_yup=True, export_tangents=False, export_vertex_color='NONE', use_selection=True)
print('KM saved', ID, os.path.getsize(f'{OUT}/{ID}.glb') // 1000, 'kB', 'body', len(b.data.polygons), 'wheel', len(made[0].data.polygons), [m.name for m in b.data.materials])
if PV:
    s = bpy.context.scene; W = bpy.data.worlds.new('w'); s.world = W; W.use_nodes = True; W.node_tree.nodes['Background'].inputs[0].default_value = (.7, .8, .95, 1); l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 3; l.rotation_euler = (.7, .3, .5); s.collection.objects.link(l); bpy.ops.mesh.primitive_plane_add(size=60)
    s.render.engine = 'BLENDER_EEVEE'; s.render.resolution_x = 800; s.render.resolution_y = 450; c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera = c; c.data.lens = 42
    for i, p in enumerate(((3.8, -5.2, 1.7), (3.6, 5.4, 1.9))): c.location = p; c.rotation_euler = (Vector((0, 0, .55)) - c.location).to_track_quat('-Z', 'Y').to_euler(); s.render.filepath = f'{PV}_{i}.png'; bpy.ops.render.render(write_still=True)
