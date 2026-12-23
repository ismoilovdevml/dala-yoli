"""The tuned Jeep: takes the finished Wrangler and bolts expedition and rock gear onto its body.
  blender -b --python build_rubicon.py -- <cars dir> <out dir> [preview prefix]"""
import bpy, math, sys, os
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
IN, OUT, PV = (sys.argv[sys.argv.index('--') + 1:] + [None])[:3]
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{IN}/wrangler.glb'); B = bpy.data.objects['Body']; parts = []
def mat(n, c, r=.6, m=0):
    q = bpy.data.materials.new(n); q.use_nodes = True; b = q.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = r; b.inputs['Metallic'].default_value = m; return q
BLK, STEEL, ROPE, RED, LED, CAN, WOOD = mat('Tube_Black', (.016, .016, .018), .45, .4), mat('Alu', (.45, .45, .47), .35, .9), mat('Rope', (.05, .16, .30), .9), mat('Hook', (.50, .02, .012), .4), mat('LED', (.9, .9, .85), .1), mat('Jerry', (.36, .03, .018), .5), mat('Handle', (.10, .10, .11), .7)
def add(o, m): o.data.materials.clear(); o.data.materials.append(m); parts.append(o); return o
def cube(c, d, m, rot=(0, 0, 0), bev=.01):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.object; o.scale = d; bpy.ops.object.transform_apply(location=False, rotation=False); b = o.modifiers.new('b', 'BEVEL'); b.width = min(bev, min(d) * .4); b.segments = 2; bpy.ops.object.modifier_apply(modifier='b'); return add(o, m)
def cyl(a, b, r, m, n=24):
    a, b = Vector(a), Vector(b); bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=(b - a).length, location=(a + b) / 2, vertices=n); o = bpy.context.object; o.rotation_euler = (b - a).to_track_quat('Z', 'Y').to_euler(); bpy.ops.object.shade_smooth_by_angle(angle=.7); return add(o, m)
def tube(pts, r, m):
    cu = bpy.data.curves.new('t', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = r; cu.bevel_resolution = 4; sp = cu.splines.new('POLY'); P = [Vector(p) for p in pts]; Q = [P[0]]
    for i in range(1, len(P) - 1):
        a, b, c = P[i - 1], P[i], P[i + 1]; k = min(.09, (a - b).length * .45, (c - b).length * .45); p, q = b + (a - b).normalized() * k, b + (c - b).normalized() * k; Q += [p.lerp(b, t).lerp(b.lerp(q, t), t) for t in (0, .25, .5, .75, 1)]
    Q.append(P[-1]); sp.points.add(len(Q) - 1); [setattr(sp.points[i], 'co', (*q, 1)) for i, q in enumerate(Q)]
    o = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(o); bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.convert(target='MESH'); return add(bpy.context.object, m)
M = B.matrix_world; V = [M @ v.co for v in B.data.vertices]; T = BVHTree.FromPolygons(V, [p.vertices[:] for p in B.data.polygons]); P = np.array([v[:] for v in V])
def fr(x, z): h = T.ray_cast(Vector((x, -5, z)), Vector((0, 1, 0)))[0]; return h.y if h else -1.9
def back(x, z): h = T.ray_cast(Vector((x, 5, z)), Vector((0, -1, 0)))[0]; return h.y if h else 1.9
def top(x, y): h = T.ray_cast(Vector((x, y, 4)), Vector((0, 0, -1)))[0]; return h.z if h else 0
def side(y, z): h = T.ray_cast(Vector((-3, y, z)), Vector((1, 0, 0)))[0]; return h.x if h else -.8
print('KM body', P.min(0).round(2), P.max(0).round(2), 'roof', [round(top(.3, y), 2) for y in np.arange(-.4, 1.8, .2)], 'hood', [round(top(.3, y), 2) for y in np.arange(-1.8, -.4, .2)])
# steel bumper with a winch, shackles and a hoop
f = min(fr(0, .62), fr(.4, .62)) - .02
cube((0, f - .09, .64), (1.46, .20, .20), BLK, bev=.03); [cube((s * .80, f - .02, .67), (.26, .20, .13), BLK, (0, 0, s * .42), .03) for s in (-1, 1)]; cube((0, f - .02, .50), (.86, .16, .10), STEEL, (.5, 0, 0), .02)
cyl((-.17, f - .12, .80), (.17, f - .12, .80), .055, ROPE); [cube((s * .24, f - .12, .80), (.13, .17, .16), BLK, bev=.03) for s in (-1, 1)]; cube((0, f - .205, .66), (.24, .025, .07), STEEL); cyl((0, f - .23, .66), (0, f - .23, .60), .022, RED, 12)
for s in (-1, 1): cyl((s * .52, f - .17, .62), (s * .52, f - .25, .62), .018, STEEL, 12); cube((s * .52, f - .25, .60), (.05, .045, .11), RED, bev=.02)
tube([(-.62, f - .06, .72), (-.50, f - .10, .98), (.50, f - .10, .98), (.62, f - .06, .72)], .027, BLK)
for x in (-.30, .30): cyl((x, f - .12, 1.08), (x, f - .05, 1.08), .10, BLK); cyl((x, f - .128, 1.08), (x, f - .12, 1.08), .087, LED); cube((x, f - .09, .995), (.05, .04, .03), BLK)
# lights on the windscreen posts, a rack with a bar of light, cans, a jack and boards
for s in (-1, 1): x = s * .80; cube((x, -.58, 1.34), (.09, .09, .09), BLK, bev=.015); cube((x, -.628, 1.34), (.075, .008, .075), LED, bev=.003)
r0, r1 = .10, 1.52; H = max(top(.3, y) for y in np.arange(.2, 1.4, .1)); z = H + .13; w = .60
for a in ((-w, r0), (w, r0)): tube([(a[0], r0, z), (a[0], r1, z)], .022, BLK); tube([(a[0], r0 + .05, z + .11), (a[0], r1, z + .11)], .016, BLK)
for y in np.arange(r0, r1 + .01, .158): cube((0, y, z), (2 * w, .06, .018), BLK)
for y in (r0 + .05, r1): tube([(-w, y, z + .11), (w, y, z + .11)], .016, BLK)
for y in np.linspace(r0 + .06, r1, 5): [cube((s * w, y, z + .055), (.02, .02, .11), BLK) for s in (-1, 1)]
for y in (r0 + .12, r1 - .1): [cube((s * (w - .02), y, H + .05), (.03, .06, .15), BLK) for s in (-1, 1)]
for i in range(16): cube(((i - 7.5) * .074, r0 - .055, z + .03), (.062, .012, .06), LED, bev=.003)
cube((0, r0 - .02, z + .03), (1.22, .06, .085), BLK)
for i in range(2): cube((-.36 + i * .20, 1.22, z + .19), (.17, .35, .33), CAN, bev=.03); cube((-.36 + i * .20, 1.22, z + .365), (.03, .2, .02), CAN)
cube((.26, 1.05, z + .13), (.56, .76, .22), BLK, bev=.03); [cube((.26, 1.05 + d, z + .245), (.57, .03, .012), CAN) for d in (-.22, .22)]
cube((-.02, .50, z + .045), (1.04, .30, .04), mat('Board_Orange', (.60, .16, .01)), bev=.012)
x = -w - .05; cube((x, .82, z + .04), (.02, 1.15, .035), RED); cube((x, .45, z + .05), (.07, .13, .09), RED); tube([(x, .42, z + .06), (x, .02 + .1, z + .10)], .014, WOOD)
# snorkel up the windscreen post, tall whip and rear work light
a = -1.05; x0 = side(a, 1.12); xp = -.80; tube([(x0 - .02, a, 1.13), (x0 - .06, a + .22, 1.17), (xp - .06, -.52, 1.26), (xp - .03, -.22, 1.74), (xp - .03, -.20, 1.96)], .040, BLK); cube((xp - .03, -.22, 2.02), (.12, .16, .13), BLK, bev=.03)
cyl((.74, 1.62, H + .1), (.74, 1.74, H + 1.0), .005, BLK, 8); cube((.74, 1.80, H + .93), (.004, .20, .12), CAN); cube((0, r1 + .03, z + .04), (.28, .04, .05), LED)
bpy.ops.object.select_all(action='DESELECT')
for o in parts + [B]: o.select_set(True)
bpy.context.view_layer.objects.active = B; bpy.ops.object.join(); B.name = 'Body'
bpy.ops.object.select_all(action='SELECT'); bpy.ops.export_scene.gltf(filepath=f'{OUT}/rubicon.glb', export_format='GLB', export_image_format='JPEG', export_yup=True, export_tangents=False, export_vertex_color='NONE'); print('KM saved', os.path.getsize(f'{OUT}/rubicon.glb') // 1000, 'kB front', round(f, 2), 'roof', round(H, 2))
if PV:
    s = bpy.context.scene; W = bpy.data.worlds.new('w'); s.world = W; W.use_nodes = True; W.node_tree.nodes['Background'].inputs[0].default_value = (.7, .8, .95, 1); l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'SUN')); l.data.energy = 3; l.rotation_euler = (.7, .3, .5); s.collection.objects.link(l); bpy.ops.mesh.primitive_plane_add(size=60)
    s.render.engine = 'BLENDER_EEVEE'; s.render.resolution_x = 800; s.render.resolution_y = 500; c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera = c; c.data.lens = 42
    for i, p in enumerate(((3.6, -5.0, 2.0), (-3.6, 5.2, 2.4))): c.location = p; c.rotation_euler = (Vector((0, 0, 1.05)) - c.location).to_track_quat('-Z', 'Y').to_euler(); s.render.filepath = f'{PV}_{i}.png'; bpy.ops.render.render(write_still=True)
