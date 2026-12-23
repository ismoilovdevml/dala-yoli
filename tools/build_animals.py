"""Models, rigs and animates the bear, the fox, the eagle, the whale, sheep and cattle from scratch (no downloaded parts).
  blender -b --factory-startup --python build_animals.py -- <outdir> [name ...]
Bodies are smooth unions of round cones turned into quads. Feet are solved with two-bone IK, so they do not slide at the clip's own speed.
Game axes in this file: x left, y up, z forward. UV and UV2.x carry the rest position for the fur shader; colour alpha is the length of the fur."""
import bpy, sys, os, math
import numpy as np, openvdb
from mathutils import Matrix, Vector
args = sys.argv[sys.argv.index('--') + 1:]; OUT = args[0]; ONLY = args[1:]
FPS = 30
V = lambda *a: np.array(a, float)
sstep = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
B = lambda p: Vector((p[0], -p[2], p[1]))  # game -> Blender


def cone(P, a, b, ra, rb, sq=(1, 1, 1)):  # distance to a round cone, optionally squashed
    s = V(*sq); P = P / s; a = a / s; b = b / s; ab = b - a; L = max((ab ** 2).sum(), 1e-9)
    t = np.clip(((P - a) @ ab) / L, 0, 1); return (np.linalg.norm(P - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)) * s.min()


def smin(a, b, k): h = np.maximum(k - abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * .25


class Beast:
    def __init__(s, name, voxel, faces): s.name, s.vox, s.faces, s.parts, s.bones, s.extra = name, voxel, faces, [], {}, []
    def bone(s, n, at, parent=None): s.bones[n] = (V(*at), parent)
    def part(s, bone, a, b, ra, rb, k=.1, sq=(1, 1, 1), both=False):
        s.parts.append((bone, V(*a), V(*b), ra, rb, k, sq))
        if both: s.parts.append((bone.replace('L', 'R'), V(-a[0], *a[1:]), V(-b[0], *b[1:]), ra, rb, k, sq))
    def field(s, P):
        d = None
        for _, a, b, ra, rb, k, sq in s.parts: q = cone(P, a, b, ra, rb, sq); d = q if d is None else smin(d, q, k)
        return d
    def skin(s):
        pts = np.array([p for q in s.parts for p in (q[1], q[2])]); r = max(max(q[3], q[4]) for q in s.parts); lo = pts.min(0) - r - 3 * s.vox; hi = pts.max(0) + r + 3 * s.vox
        n = np.ceil((hi - lo) / s.vox).astype(int); P = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * s.vox for i in range(3)], indexing='ij'), -1)
        g = openvdb.FloatGrid(1.0); g.copyFromArray(s.field(P).astype(np.float32)); pt, quads = g.convertToQuads(0.0); pt = pt * s.vox + lo
        me = bpy.data.meshes.new(s.name); me.from_pydata([B(p) for p in pt], [], quads.tolist()); me.update(); o = bpy.data.objects.new(s.name, me); bpy.context.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        import bmesh
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        m = o.modifiers.new('s', 'SMOOTH'); m.factor = .5; m.iterations = 3; bpy.ops.object.modifier_apply(modifier='s')
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, s.faces / (2 * len(quads))); bpy.ops.object.modifier_apply(modifier='d'); return o
    def weights(s, P, soft):
        names = list(s.bones); W = np.zeros((len(P), len(names))); D = np.full((len(P), len(names)), 9.)
        for bone, a, b, ra, rb, _, sq in s.parts: i = names.index(bone); D[:, i] = np.minimum(D[:, i], cone(P, a, b, ra, rb, sq))
        W = np.exp(-(D - D.min(1, keepdims=True)) / soft); W[W < np.sort(W, 1)[:, -4:-3]] = 0; return names, W / W.sum(1, keepdims=True)
    def paint(s, o, colour):  # per vertex: rest position into the UVs, colour, fur length
        me = o.data; P = np.array([(v.co.x, v.co.z, -v.co.y) for v in me.vertices]); N = np.array([(v.normal.x, v.normal.z, -v.normal.y) for v in me.vertices]); C = np.clip(colour(P, N), 0, 1); C[:, :3] = np.sqrt(C[:, :3])  # the game keeps 8 bits per channel, so dark coats are stored as roots
        li = np.array([l.vertex_index for l in me.loops]); u = me.uv_layers.new(name='a'); u.data.foreach_set('uv', P[li][:, :2].ravel()); u = me.uv_layers.new(name='b'); u.data.foreach_set('uv', np.stack([P[li][:, 2], P[li][:, 2] * 0], 1).ravel())
        c = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); c.data.foreach_set('color', C.ravel()); me.color_attributes.active_color = c; me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    def rig(s, objs, soft):
        ad = bpy.data.armatures.new('rig'); s.arm = bpy.data.objects.new('rig', ad); bpy.context.collection.objects.link(s.arm); bpy.context.view_layer.objects.active = s.arm; bpy.ops.object.mode_set(mode='EDIT')
        for n, (at, par) in s.bones.items():  # every bone keeps the axes of the world, which keeps the maths simple
            e = ad.edit_bones.new(n); e.head = B(at); e.tail = e.head + Vector((0, .1, 0)); e.roll = 0
            if par: e.parent = ad.edit_bones[par]
        bpy.ops.object.mode_set(mode='OBJECT')
        for o, only in objs:
            if only: g = o.vertex_groups.new(name=only); g.add(range(len(o.data.vertices)), 1, 'REPLACE')
            else:
                P = np.array([(v.co.x, v.co.z, -v.co.y) for v in o.data.vertices]); names, W = s.weights(P, soft)
                for i, n in enumerate(names):
                    g = o.vertex_groups.new(name=n)
                    for j in np.nonzero(W[:, i] > .004)[0]: g.add([int(j)], float(W[j, i]), 'REPLACE')
            o.parent = s.arm; o.modifiers.new('rig', 'ARMATURE').object = s.arm
        for p in s.arm.pose.bones: p.rotation_mode = 'QUATERNION'
    def clip(s, name, sec, pose, n=None):
        """pose(phase 0..1) -> {bone: (pitch up, yaw left, roll, (x, y, z) shift)}, angles in radians"""
        n = n or max(8, round(sec * FPS)); act = bpy.data.actions.new(name); s.arm.animation_data_create(); s.arm.animation_data.action = act
        for f in range(n + 1):
            q = pose((f / n) % 1.0)
            for b in s.arm.pose.bones:
                r = q.get(b.name, (0, 0, 0, (0, 0, 0))); R = Matrix.Rotation(r[1], 4, 'Z') @ Matrix.Rotation(-r[0], 4, 'X') @ Matrix.Rotation(-r[2], 4, 'Y')
                b.rotation_quaternion = R.to_quaternion(); b.location = B(r[3]) if len(r) > 3 else (0, 0, 0); b.keyframe_insert('rotation_quaternion', frame=1 + f * sec * FPS / n); 
                if b.parent is None: b.keyframe_insert('location', frame=1 + f * sec * FPS / n)
        act.use_fake_user = True; act.use_frame_range = True; act.frame_start = 1; act.frame_end = 1 + sec * FPS; s.arm.animation_data.action = None
        for b in s.arm.pose.bones: b.rotation_quaternion = (1, 0, 0, 0); b.location = (0, 0, 0)
    def save(s):
        for m in bpy.data.materials: m.use_backface_culling = False
        bpy.context.scene.render.fps = FPS
        bpy.ops.export_scene.gltf(filepath=f'{OUT}/{s.name}.glb', export_format='GLB', export_animation_mode='ACTIONS', export_yup=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_materials='EXPORT', export_optimize_animation_size=True, export_force_sampling=True)
        print('##', s.name, sum(len(o.data.loop_triangles) or len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH'), 'faces', os.path.getsize(f'{OUT}/{s.name}.glb') // 1024, 'KB', [a.name for a in bpy.data.actions])


def seat(s, at, way, r, deep=.35):  # push an eye out along way until it sits in the skin
    at, way = V(*at), V(*way) / np.linalg.norm(way)
    for _ in range(400):
        if s.field(at[None])[0] > -r * deep: break
        at = at + way * r * .05
    return at


def material(name): m = bpy.data.materials.get(name) or bpy.data.materials.new(name); return m


def ball(name, at, r, sq=(1, 1, 1), mat='eye'):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=9, radius=1, location=(0, 0, 0)); o = bpy.context.object; o.name = name
    for v in o.data.vertices: p = V(v.co.x, v.co.z, -v.co.y) * r * V(*sq) + V(*at); v.co = B(p)
    o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons)); o.data.materials.append(material(mat)); return o


def claws(b, scale, spots):
    out = []
    for bone, c in spots:
        for i in range(5):
            x = (i - 2) * .030 * scale; a = V(c[0] + x, c[1], c[2] - abs(i - 2) * .008); bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=.0085, radius2=.001, depth=.065); o = bpy.context.object
            for v in o.data.vertices: t = v.co.z / .065 + .5; v.co = B(a + V(v.co.x, v.co.y - .030 * t * t, t * .062))
            o.data.materials.append(material('claw')); out.append((o, bone))
    return out


# ---- four-legged animals
class Quad(Beast):
    def leg(s, side, front, root, H, K, A, T):
        n = ('F' if front else 'H') + side; s.bone(n + '1', H, root); s.bone(n + '2', K, n + '1'); s.bone(n + '3', A, n + '2'); s.legs = getattr(s, 'legs', {}); s.legs[n] = [V(*p) for p in (H, K, A, T)]
    def ik(s, n, tgt, foot, root=(0, 0, 0, (0, 0, 0)), spine=0.):
        """angles that bring the ankle to tgt = (y, z) in the world, foot pitched by foot; root is (pitch,_,_,shift)"""
        H, K, A, _ = [p[[2, 1]] for p in s.legs[n]]; c = s.bones['root'][0][[2, 1]]; sh = V(root[3][2], root[3][1]); q = V(tgt[1], tgt[0]) - c - sh; ca, sa = math.cos(-root[0]), math.sin(-root[0]); q = V(ca * q[0] - sa * q[1], sa * q[0] + ca * q[1]) + c
        if n[0] == 'F' and spine: m = s.bones['chest'][0][[2, 1]]; q = q - m; ca, sa = math.cos(-spine), math.sin(-spine); q = V(ca * q[0] - sa * q[1], sa * q[0] + ca * q[1]) + m
        l1, l2 = np.linalg.norm(K - H), np.linalg.norm(A - K); v = q - H; d = min(max(np.linalg.norm(v), abs(l1 - l2) * 1.05), (l1 + l2) * .998); base = math.atan2(v[1], v[0]); u, w = K - H, A - H; bend = np.sign(w[0] * u[1] - w[1] * u[0])
        a1 = base + bend * math.acos(np.clip((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)); kn = H + l1 * V(math.cos(a1), math.sin(a1)); an = H + v / np.linalg.norm(v) * d
        wrap = lambda x: (x + math.pi) % (2 * math.pi) - math.pi; d1 = wrap(a1 - math.atan2(*(K - H)[::-1])); d2 = wrap(math.atan2(*(an - kn)[::-1]) - math.atan2(*(A - K)[::-1])) - d1
        return {n + '1': (d1, 0, 0), n + '2': (d2, 0, 0), n + '3': (foot - d1 - d2 - root[0] - (spine if n[0] == 'F' else 0), 0, 0)}
    def gait(s, stride, duty, lift, phase, root, spine=lambda p: 0., reach=0.):
        def pose(p):
            r = root(p); sp = spine(p); q = {'root': r, 'chest': (sp, 0, 0)}
            for n, f in phase.items():
                t = (p + f) % 1.0; A = s.legs[n][2]
                if t < duty: u = t / duty; z = stride * (.5 - u); y = 0.; pit = -.55 * sstep(.75, 1, u); y += lift * .30 * sstep(.75, 1, u)
                else: u = (t - duty) / (1 - duty); e = u * u * (3 - 2 * u); z = stride * (e - .5); y = lift * (math.sin(math.pi * u ** .8) + .30 * (1 - u) ** 2); pit = -.55 - .5 * math.sin(math.pi * min(u * 1.6, 1)) if u < .5 else -.55 * (1 - sstep(.5, .95, u)) + .18 * math.sin(math.pi * u)
                q.update(s.ik(n, (A[1] + y, A[2] + z + (reach if n[0] == 'F' else 0)), pit, r, sp))
            return q
        return pose
    def stand(s, root=(0, 0, 0, (0, 0, 0)), spine=0., **more):
        q = {'root': root, 'chest': (spine, 0, 0)}
        for n in s.legs: q.update(s.ik(n, s.legs[n][2][[1, 2]], 0, root, spine))
        q.update(more); return q


W = lambda p, k=1, f=0.: math.sin(2 * math.pi * (p * k + f))
LS = dict(HL=0., FL=.75, HR=.5, FR=.25)  # lateral walk


def bear():
    s = Quad('bear', .016, 11000); p = s.part
    s.bone('root', (0, .80, -.55)); s.bone('chest', (0, .82, .05), 'root'); s.bone('neck', (0, .90, .62), 'chest'); s.bone('head', (0, .95, .98), 'neck'); s.bone('tail', (0, .86, -.90), 'root')
    p('root', (0, .80, -.60), (0, .74, -.25), .30, .33, .2); p('chest', (0, .72, -.05), (0, .76, .40), .345, .325, .2); p('chest', (0, 1.0, .30), (0, .98, .50), .17, .17, .25)
    p('neck', (0, .88, .60), (0, .92, .90), .24, .185, .2); p('head', (0, .965, 1.00), (0, .965, 1.07), .180, .168, .1); p('head', (0, .895, 1.18), (0, .885, 1.345), .084, .066, .045); p('head', (0, .86, 1.12), (0, .845, 1.28), .070, .042, .05)
    p('headL'.replace('L', ''), (.105, .925, 1.03), (.090, .90, 1.09), .090, .075, .06); p('head', (-.105, .925, 1.03), (-.090, .90, 1.09), .090, .075, .06)
    for x in (1, -1): p('head', (x * .130, 1.105, .985), (x * .148, 1.145, .980), .054, .052, .03, (1, 1, .62))
    p('tail', (0, .86, -.88), (0, .80, -.95), .06, .04, .06)
    p('FL1', (.17, .82, .42), (.215, .50, .36), .165, .125, .13, both=True); p('FL2', (.215, .50, .36), (.200, .15, .42), .115, .083, .06, both=True); p('FL3', (.200, .085, .42), (.200, .062, .53), .084, .066, .05, (1.15, 1, 1), both=True)
    p('HL1', (.16, .78, -.58), (.205, .46, -.42), .215, .150, .13, both=True); p('HL2', (.205, .46, -.42), (.195, .17, -.62), .125, .078, .07, both=True); p('HL3', (.195, .085, -.62), (.195, .058, -.46), .074, .064, .05, (1.15, 1, 1), both=True)
    for x, k in ((1, 'L'), (-1, 'R')):
        s.leg(k, True, 'chest', (x * .18, .80, .42), (x * .215, .50, .36), (x * .20, .13, .42), (x * .2, .06, .53)); s.leg(k, False, 'root', (x * .17, .78, -.58), (x * .205, .46, -.42), (x * .195, .14, -.62), (x * .19, .06, -.46))
    o = s.skin()
    def colour(P, N):
        x, y, z = P.T; back = sstep(.55, 1.1, y); c = V(.040, .025, .016) + (V(.112, .070, .041) - V(.040, .025, .016)) * back[:, None]; leg = (1 - sstep(.2, .55, y))[:, None]; c = c * (1 - .55 * leg)
        face = (sstep(1.10, 1.24, z) * (1 - 0))[:, None]; c = c * (1 - face) + V(.125, .086, .056) * face; hump = (np.exp(-((z - .4) / .22) ** 2) * sstep(.95, 1.15, y))[:, None]; c = c + V(.045, .031, .019) * hump
        fur = .058 * (1 - .82 * sstep(1.02, 1.20, z)) * (1 - .6 * (1 - sstep(.08, .4, y))); fur = fur * np.where((y > 1.06) & (z > .93), .35, 1); fur = fur * sstep(.0, .05, y); return np.column_stack([c, fur * 10])
    s.paint(o, colour); o.data.materials.append(material('fur'))
    objs = [(o, None)] + [(ball('eye', seat(s, (x * .050, .985, 1.10), (x * .62, .22, .75), .0175), .0175), 'head') for x in (1, -1)] + [(ball('nose', (0, .910, 1.405), .036, (1, .75, .7), 'nose'), 'head')] + claws(s, 1.0, [(f'F{k}3', (x * .2, .045, .575)) for x, k in ((1, 'L'), (-1, 'R'))]) + claws(s, .9, [(f'H{k}3', (x * .195, .035, -.415)) for x, k in ((1, 'L'), (-1, 'R'))])
    s.rig(objs, .035)
    head = lambda p, a=0., b=0.: {'neck': (a, 0, 0), 'head': (b, 0, 0)}
    w = s.gait(.62, .64, .11, LS, lambda p: (.012 * W(p, 2), .03 * W(p), .035 * W(p, 1, .1), (.012 * W(p), -.03 + .012 * W(p, 2, .2), 0)))
    s.clip('walk', 1.15, lambda p: {**w(p), 'neck': (-.20 + .05 * W(p, 2, .1), -.05 * W(p), 0), 'head': (.02 + .03 * W(p, 2, .3), -.04 * W(p), 0)})
    r = s.gait(1.05, .34, .22, dict(HL=.0, HR=.90, FL=.48, FR=.38), lambda p: (.13 * W(p, 1, .30), 0, 0, (0, -.03 + .07 * W(p, 1, .05), 0)), lambda p: -.16 * W(p, 1, .08), .10)
    s.clip('run', .56, lambda p: {**r(p), 'neck': (-.12 - .10 * W(p, 1, .30), 0, 0), 'head': (.05 + .05 * W(p, 1, .2), 0, 0), 'tail': (.3, 0, 0)})
    br = lambda p: (0, 0, 0, (0, -.02 + .006 * W(p), 0))
    s.clip('idle', 4.0, lambda p: s.stand(br(p), 0., neck=(-.06 + .02 * W(p), .06 * W(p), 0), head=(-.02, .05 * W(p, 1, .1), 0)))
    s.clip('look', 5.0, lambda p: s.stand(br(p), .02, neck=(.14, .42 * W(p), 0), head=(.05 + .04 * W(p, 3), .32 * W(p, 1, -.03), .08 * W(p, 2))))
    s.clip('eat', 4.0, lambda p: s.stand((-.05, 0, 0, (0, -.05, 0)), -.12, neck=(-.72 + .05 * W(p, 2), .10 * W(p), 0), head=(-.02 + .10 * W(p, 4), .12 * W(p, 1, .1), .05 * W(p, 2))))
    def up(p):  # stands on its hind legs and sniffs the air
        q = s.stand((1.12 + .015 * W(p), .03 * W(p), 0, (0, .10, .14)), .10); q.update(neck=(-.42, .30 * W(p), 0), head=(-.48 + .06 * W(p, 5), .20 * W(p, 1, .06), 0))
        for k, f in (('L', 0), ('R', .3)): q[f'F{k}1'] = (-.95 + .05 * W(p, 2, f), 0, 0); q[f'F{k}2'] = (.75 + .05 * W(p, 2, f), 0, 0); q[f'F{k}3'] = (-.75, 0, 0)
        return q
    s.clip('up', 5.0, up); s.save(); print('KM speed bear walk %.2f run %.2f' % (.62 / (.64 * 1.15), 1.05 / (.34 * .56)))


def fox():
    s = Quad('fox', .0068, 9000); p = s.part
    s.bone('root', (0, .33, -.17)); s.bone('chest', (0, .34, .02), 'root'); s.bone('neck', (0, .37, .17), 'chest'); s.bone('head', (0, .465, .275), 'neck'); s.bone('tail1', (0, .345, -.24), 'root'); s.bone('tail2', (0, .30, -.36), 'tail1'); s.bone('tail3', (0, .235, -.49), 'tail2')
    p('root', (0, .325, -.18), (0, .325, -.05), .072, .068, .05); p('chest', (0, .322, 0), (0, .315, .13), .074, .084, .05); p('neck', (0, .345, .16), (0, .445, .255), .068, .050, .05)
    p('head', (0, .470, .285), (0, .468, .303), .056, .052, .03); p('head', (0, .450, .335), (0, .441, .416), .027, .0135, .022); p('head', (0, .440, .325), (0, .431, .395), .020, .009, .02)
    for x in (1, -1): p('head', (x * .030, .452, .300), (x * .024, .449, .325), .030, .022, .02); p('head', (x * .034, .500, .272), (x * .050, .578, .266), .036, .007, .012, (1, 1, .55))
    p('tail1', (0, .345, -.23), (0, .30, -.36), .026, .052, .03); p('tail2', (0, .30, -.36), (0, .235, -.49), .052, .056, .03); p('tail3', (0, .235, -.49), (0, .17, -.62), .056, .012, .03)
    p('FL1', (.040, .33, .125), (.050, .215, .095), .044, .027, .03, both=True); p('FL2', (.050, .215, .095), (.046, .045, .120), .0215, .0135, .012, both=True); p('FL3', (.046, .026, .120), (.046, .0165, .150), .0150, .0145, .01, both=True)
    p('HL1', (.038, .315, -.185), (.050, .205, -.125), .056, .034, .035, both=True); p('HL2', (.050, .205, -.125), (.047, .110, -.225), .028, .0155, .015, both=True); p('HL2', (.047, .110, -.225), (.047, .035, -.200), .0150, .0130, .01, both=True); p('HL3', (.047, .026, -.200), (.047, .0165, -.165), .0145, .0145, .01, both=True)
    for x, k in ((1, 'L'), (-1, 'R')):
        s.leg(k, True, 'chest', (x * .042, .33, .125), (x * .05, .215, .095), (x * .046, .035, .120), (x * .046, .016, .15)); s.leg(k, False, 'root', (x * .04, .315, -.185), (x * .05, .205, -.125), (x * .047, .035, -.200), (x * .047, .016, -.165))
    o = s.skin()
    def colour(P, N):
        x, y, z = P.T; red = V(.36, .122, .034); dark = V(.018, .014, .013); white = V(.72, .68, .62); c = np.tile(red, (len(P), 1)); c = c * (.72 + .5 * sstep(.22, .42, y))[:, None]
        mix = lambda c, k, w: c * (1 - w[:, None]) + k * w[:, None]
        c = mix(c, white, (1 - sstep(-.75, -.25, N[:, 1])) * sstep(.23, .27, y) * (z > -.2) * (z < .27)); c = mix(c, white, sstep(.15, .24, z) * (1 - sstep(.375, .425, y + .25 * np.maximum(z - .2, 0) * 0)) * sstep(.24, .29, y))
        c = mix(c, white, sstep(.27, .30, z) * (1 - sstep(.440, .452, y))); c = mix(c, dark, (1 - sstep(.13, .20, y)) * (z > -.3)); c = mix(c, dark, sstep(.525, .555, y) * (1 - sstep(.266, .276, z)) * .85)
        tail = z < -.25; c = mix(c, white, tail * (1 - sstep(-.575, -.535, z))); c = mix(c, red * .55, tail * sstep(-.56, -.5, z) * .5)
        fur = np.where(tail, .046 * sstep(-.655, -.55, z) * .8 + .008, .021); fur = np.where(y < .2, np.where(tail, fur, .006), fur); fur = np.where(z > .30, .006, fur); fur = np.where(y > .515, .005, fur); fur = np.where((z > .1) & (z < .24) & (y > .26), .028, fur); return np.column_stack([c, fur * 10])
    s.paint(o, colour); o.data.materials.append(material('fur'))
    s.rig([(o, None)] + [(ball('eye', seat(s, (x * .018, .472, .315), (x * .74, .22, .63), .0078), .0078), 'head') for x in (1, -1)] + [(ball('nose', (0, .4425, .4310), .0088, (1, .8, .8), 'nose'), 'head')], .012)
    sway = lambda p, a, b, f=0., k=1: {f'tail{i + 1}': (a / 3, b * W(p, k, f - i * .12), 0) for i in range(3)}
    w = s.gait(.36, .58, .055, LS, lambda p: (0, .03 * W(p), .03 * W(p, 1, .1), (0, -.008 + .004 * W(p, 2, .2), 0)))
    s.clip('walk', .62, lambda p: {**w(p), 'neck': (-.25 + .04 * W(p, 2), 0, 0), 'head': (.18, 0, 0), **sway(p, .25, .08)})
    r = s.gait(.60, .30, .10, dict(HL=.0, HR=.92, FL=.52, FR=.42), lambda p: (.15 * W(p, 1, .30), 0, 0, (0, .0 + .030 * W(p, 1, .05), 0)), lambda p: -.24 * W(p, 1, .08), .04)
    s.clip('run', .36, lambda p: {**r(p), 'neck': (-.35 - .10 * W(p, 1, .30), 0, 0), 'head': (.26 + .06 * W(p, 1, .25), 0, 0), 'tail1': (.40 + .2 * W(p, 1, .4), 0, 0), 'tail2': (.10 + .18 * W(p, 1, .25), 0, 0), 'tail3': (.05 + .15 * W(p, 1, .1), 0, 0)})
    br = lambda p: (0, 0, 0, (0, -.006 + .002 * W(p, 2), 0))
    s.clip('idle', 4.0, lambda p: s.stand(br(p), 0., neck=(0, .10 * W(p), 0), head=(0, .15 * W(p, 1, .06), .06 * W(p, 2)), **sway(p, 0, .10)))
    s.clip('look', 4.0, lambda p: s.stand(br(p), .04, neck=(.10, .50 * W(p), 0), head=(.02, .40 * W(p, 1, -.04), .20 * W(p, 2)), **sway(p, .1, .06)))
    s.clip('eat', 3.0, lambda p: s.stand((-.10, 0, 0, (0, -.03, 0)), -.20, neck=(-1.05 + .05 * W(p, 2), .12 * W(p), 0), head=(-.05 + .10 * W(p, 5), .10 * W(p, 1, .1), 0), **sway(p, .2, .12)))
    def sit(p):
        r = (.62, 0, 0, (0, -.165, -.03)); q = {'root': r, 'chest': (-.02, 0, 0)}
        for k, x in (('L', 1), ('R', -1)): q.update(s.ik(f'H{k}', (.035, -.085), 0, r)); q.update(s.ik(f'F{k}', (.035, .060), 0, r, -.02))
        q.update(neck=(-.30, .30 * W(p), 0), head=(-.28, .22 * W(p, 1, .08), .08 * W(p, 2)), tail1=(-.25, .55, 0), tail2=(-.10, .6 + .05 * W(p, 2), 0), tail3=(.1, .5 + .08 * W(p, 2, .2), 0)); return q
    s.clip('sit', 5.0, sit); s.save(); print('KM speed fox walk %.2f run %.2f' % (.36 / (.58 * .62), .60 / (.30 * .36)))


# ---- eagle: a white-headed eagle, 2.1 m across
def eagle():
    s = Beast('eagle', .0075, 3200); p = s.part
    s.bone('root', (0, 0, 0)); s.bone('head', (0, .03, .24), 'root'); s.bone('tail', (0, 0, -.24), 'root')
    for x, k in ((1, 'L'), (-1, 'R')): s.bone(f'W{k}1', (x * .07, .045, .06), 'root'); s.bone(f'W{k}2', (x * .42, .055, .09), f'W{k}1'); s.bone(f'W{k}3', (x * .72, .055, .05), f'W{k}2')
    p('root', (0, 0, .10), (0, 0, -.12), .090, .070, .06); p('root', (0, 0, -.12), (0, .005, -.27), .066, .026, .06); p('head', (0, .02, .18), (0, .04, .30), .060, .048, .05); p('head', (0, .043, .31), (0, .040, .325), .044, .040, .02)
    o = s.skin()
    def colour(P, N): x, y, z = P.T; w = sstep(.19, .225, z + .01 * np.sin(x * 160)); w = np.maximum(w, 1 - sstep(-.26, -.22, z)); return np.column_stack([V(.045, .028, .017) + (V(.80, .78, .72) - V(.045, .028, .017)) * w[:, None], np.full(len(P), .0)])
    s.paint(o, colour); o.data.materials.append(material('feather')); vs, fs, cs, gs = [], [], [], []
    def quad(pts, col, bone):  # a feather: a cambered strip from root to tip
        i = len(vs); vs.extend(pts); cs.extend(col); gs.extend(bone); n = len(pts) // 3
        for j in range(n - 1):
            for k in (0, 1): fs.append((i + j * 3 + k, i + j * 3 + k + 1, i + j * 3 + k + 4, i + j * 3 + k + 3))
    def feather(a, b, w, col, tip, bone, drop=.0, seg=6):
        a, b = V(*a), V(*b); d = b - a; side = np.cross(d, V(0, 1, 0)); side /= np.linalg.norm(side); P, C = [], []
        for j in range(seg):
            t = j / (seg - 1); ww = w * (.72 + .5 * t) * (1 if t < .8 else math.sqrt(max(1 - ((t - .8) / .2) ** 2 * .93, 0))); m = a + d * t + V(0, drop * t * t, 0)
            for k in (-1, 0, 1): P.append(m + side * ww * k * .5 + V(0, .006 * (k == 0), 0)); C.append(np.append(np.array(col) * (1 - t) + np.array(tip) * t, 0) * (.85 if k else 1.))
        quad(P, C, [bone] * len(P))
    g = np.random.default_rng(3); dk = V(.034, .021, .013); lt = V(.085, .054, .033); wh = V(.80, .78, .73)
    for x, k in ((1, 'L'), (-1, 'R')):
        front = lambda u: V(x * u, .055 + .012 * math.sin(u * 3), .10 + .045 * math.sin(min(u / .45, 1) * math.pi * .5) - .16 * max(u - .62, 0) ** 1.4)
        bone = lambda u: f'W{k}1' if u < .42 else (f'W{k}2' if u < .72 else f'W{k}3')
        for i in range(20): u = .09 + i * .0315; f = front(u); L = .345 - .05 * abs(u - .3); feather(f + V(0, -.004, -.05), f + V(x * .03 * (u / .7) ** 2, -.004, -L), .050, dk * g.uniform(.85, 1.2), dk * .7, bone(u))  # secondaries
        for i in range(8): e = i / 7; a = math.radians(98 - 92 * e ** .9); L = .30 + .11 * math.sin(math.pi * (.2 + .65 * e)); f = front(.70 + .035 * e); feather(f + V(0, 0, -.035), f + V(x * L * math.cos(math.radians(90) - math.radians(90) + 0) * math.sin(math.radians(90 * e ** .8)) , 0, -L * math.cos(math.radians(82 * e ** .8))), .046 - .008 * e, dk, dk * .55, f'W{k}3', .055 * e)  # fingered primaries
        for row, (off, L, ww) in enumerate(((.012, .16, .05), (.020, .095, .045))):  # coverts, two rows
            for i in range(22): u = .07 + i * .0315; f = front(u); feather(f + V(0, off * .6, .0), f + V(0, off * .3, -L), ww, lt * g.uniform(.7, 1.15), dk * 1.4, bone(u), 0, 4)
        n = 26; lead = [front(.05 + .72 * i / (n - 1)) for i in range(n)]  # rounded leading edge
        for i in range(n - 1):
            b0, b1 = bone(.05 + .72 * i / (n - 1)), bone(.05 + .72 * (i + 1) / (n - 1)); P = []; r0 = .021 * (1 - .55 * i / n)
            for q in (lead[i], lead[i + 1]): P += [q + V(0, r0, -.055), q + V(0, r0 * .5, .008), q + V(0, -r0 * .6, -.05)]
            quad(P, [np.append(lt * .8, 0)] * 6, [b0] * 3 + [b1] * 3)
    for i in range(9): a = (i - 4) * .125; feather((math.sin(a) * .02, .012 - abs(i - 4) * .0015, -.23), (math.sin(a) * .27, .0, -.23 - .27 * math.cos(a)), .058, wh * .95, wh * .9, 'tail')
    me = bpy.data.meshes.new('wings'); me.from_pydata([B(v) for v in vs], [], fs); me.update(); wo = bpy.data.objects.new('wings', me); bpy.context.collection.objects.link(wo); cs = np.array(cs); s.paint(wo, lambda P, N: cs); me.materials.append(material('feather'))
    objs = [(o, None), (ball('eyeL', (.030, .056, .335), .0085, mat='eyey'), 'head'), (ball('eyeR', (-.030, .056, .335), .0085, mat='eyey'), 'head'), (ball('beak', (0, .036, .365), .022, (.62, .85, 1.5), 'beak'), 'head'), (ball('hook', (0, .021, .391), .012, (.6, 1.3, .7), 'beak'), 'head')]
    for x in (1, -1): objs.append((ball('foot', (x * .035, -.055, -.18), .018, (.8, .8, 2.4), 'beak'), 'root'))
    s.rig(objs, .02)
    for b in s.bones: wo.vertex_groups.new(name=b)
    ends = {'1': (.07, .42), '2': (.42, .72), '3': (.72, 9)}
    for i, b in enumerate(gs):  # blend across the joints so that the wing bends instead of folding
        u = abs(vs[i][0]); w = {b: 1.}
        if b[0] == 'W':
            k = b[:2]; h = sstep(.32, .52, u); t = sstep(.64, .80, u); w = {k + '1': 1 - h, k + '2': h * (1 - t), k + '3': h * t}
        for n, v in w.items():
            if v > .004: wo.vertex_groups[n].add([i], float(v), 'REPLACE')
    wo.parent = s.arm; wo.modifiers.new('rig', 'ARMATURE').object = s.arm
    def wing(a, b, c, tw=0.): return {f'W{k}{i + 1}': (tw if i == 0 else 0, 0, -x * v) for x, k in ((1, 'L'), (-1, 'R')) for i, v in enumerate((a, b, c))}
    s.clip('soar', 5.0, lambda p: {**wing(.09 + .015 * W(p), .02 + .015 * W(p, 2), .10 + .03 * W(p, 3)), 'tail': (.03 * W(p), .05 * W(p, 1, .2), .10 * W(p, 1, .1)), 'head': (-.16, .35 * W(p), 0)})
    s.clip('flap', .62, lambda p: {**wing(.10 + .55 * W(p), .02 + .32 * W(p, 1, -.12), .05 + .38 * W(p, 1, -.22), -.10 * W(p, 1, .25)), 'root': (0, 0, 0, (0, -.05 * W(p, 1, -.02), 0)), 'head': (-.08, 0, 0), 'tail': (.06 * W(p, 1, .2), 0, 0)})
    s.save()


# ---- humpback whale, 13 m
def whale():
    s = Beast('whale', .085, 9000); p = s.part
    zs = [2.6, .4, -1.8, -3.8, -5.4]; names = ['root', 'b1', 'b2', 'b3', 'fluke']; s.bone('root', (0, 0, 1.2)); s.bone('head', (0, 0, 2.6), 'root')
    for i in range(1, 5): s.bone(names[i], (0, 0, zs[i]), names[i - 1])
    for x, k in ((1, 'L'), (-1, 'R')): s.bone(f'P{k}1', (x * 1.15, -.55, 2.3), 'root'); s.bone(f'P{k}2', (x * 2.5, -.95, 1.7), f'P{k}1')
    p('head', (0, -.05, 5.55), (0, -.05, 3.2), .30, 1.20, .5, (1.02, .88, 1)); p('head', (0, -.55, 5.35), (0, -.45, 3.0), .42, 1.12, .4, (1.05, .85, 1)); p('root', (0, 0, 3.0), (0, 0, .8), 1.32, 1.42, .5, (1.02, 1, 1)); p('b1', (0, 0, .4), (0, .03, -1.6), 1.38, 1.06, .5); p('b2', (0, .03, -1.8), (0, .08, -3.6), 1.02, .60, .4, (.92, 1, 1)); p('b3', (0, .08, -3.8), (0, .08, -5.3), .56, .27, .3, (.75, 1, 1))
    p('b2', (0, .98, -1.75), (0, 1.12, -2.35), .22, .07, .5, (.4, 1, 1))
    for i in range(5): z = -2.9 - i * .45; p('b3' if z < -3.7 else 'b2', (0, .72 - i * .11, z), (0, .76 - i * .11, z - .1), .10, .06, .2, (.5, 1, 1))
    p('fluke', (0, .08, -5.35), (.95, .06, -5.95), .30, .20, .25, (1, .30, 1)); p('fluke', (0, .08, -5.35), (-.95, .06, -5.95), .30, .20, .25, (1, .30, 1))
    for x in (1, -1): p('fluke', (x * .8, .06, -5.85), (x * 1.95, .06, -6.55), .28, .05, .2, (1, .26, 1)); p('fluke', (x * .35, .06, -5.7), (x * 1.1, .06, -6.2), .24, .16, .2, (1, .26, 1))
    p('PL1', (1.05, -.55, 2.4), (2.5, -.95, 1.7), .40, .34, .25, (1, .38, 1), both=True); p('PL2', (2.5, -.95, 1.7), (3.75, -1.15, .75), .34, .11, .2, (1, .34, 1), both=True)
    g = np.random.default_rng(5)
    for i in range(26): z = g.uniform(4.1, 5.75); a = g.uniform(-1.1, 1.1); r = .43 + (5.55 - z) * .33; y = -.08 + r * .88 * math.cos(a); x = r * math.sin(a); p('head', (x, y, z), (x, y, z), .055, .055, .05)  # knobs on the snout
    o = s.skin()
    def colour(P, N):
        x, y, z = P.T; n = np.sin(x * 3.1 + z * 1.7) * np.sin(z * 2.3 + y * 4) * .5; belly = (1 - sstep(-1.05, -.62, y + n * .22)) * sstep(-3.2, -1.2, z) * (abs(x) < 1.25); c = np.tile(V(.030, .036, .043), (len(P), 1)); c = c * (1 + .5 * n)[:, None]
        pec = (abs(x) > 1.62) & (z > -1); w = np.maximum(belly * .8, np.where(pec, np.where(N[:, 1] < 0, .95, .25 + .4 * (n > .1)), 0)); under = (z < -5.45) & (N[:, 1] < -.2) & (abs(x) > .3); w = np.where(under, .8 - .5 * (n > .2), w); c = c * (1 - w[:, None]) + V(.62, .65, .66) * w[:, None]
        throat = sstep(.6, 1.6, z) * (1 - sstep(-.70, -.45, y)) * (abs(x) < 1.35); return np.column_stack([c, throat])  # alpha: throat grooves
    s.paint(o, colour); o.data.materials.append(material('whale')); s.rig([(o, None)] + [(ball('eye', seat(s, (x * .7, -.62, 3.6), (x, 0, 0), .06), .06), 'head') for x in (1, -1)], .28)
    def swim(p, k=1.): return {n: (k * a * W(p, 1, -f), 0, 0) for n, a, f in (('head', .03, -.15), ('b1', .05, .05), ('b2', .10, .15), ('b3', .17, .25), ('fluke', .30, .38))} | {f'P{q}1': (.06 * W(p, 1, .2), 0, -x * (.12 * W(p) - .25)) for x, q in ((1, 'L'), (-1, 'R'))}
    s.clip('swim', 5.0, swim); s.clip('dive', 5.0, lambda p: {**swim(p, .4), 'head': (-.16, 0, 0), 'b1': (.16, 0, 0), 'b2': (.20, 0, 0), 'b3': (.22 + .05 * W(p), 0, 0), 'fluke': (-.35 + .1 * W(p), 0, 0)})
    s.clip('breach', 3.0, lambda p: {'head': (.10, 0, 0), 'b1': (-.10, 0, 0), 'b2': (-.12, 0, 0), 'b3': (-.12 + .1 * W(p), 0, 0), 'fluke': (.2 * W(p), 0, 0), 'PL1': (0, 0, -.75 - .15 * W(p)), 'PR1': (0, 0, .75 + .15 * W(p)), 'PL2': (0, 0, -.25), 'PR2': (0, 0, .25)}); s.save()


def farm(name, k, vox, faces, belly, wool, horns, colour, coat):
    """sheep and cattle share one build: a barrel on straight legs. k: height at the shoulder, m; lengths below are in shares of it"""
    s = Quad(name, vox, faces); q = lambda *a: tuple(c * k for c in a); p = lambda b, a, c, ra, rb, m=.08, sq=(1, 1, 1), both=False: s.part(b, q(*a), q(*c), ra * k, rb * k, m * k, sq, both)
    s.bone('root', q(0, .80, -.50)); s.bone('chest', q(0, .80, .05), 'root'); s.bone('neck', q(0, .86, .42), 'chest'); s.bone('head', q(0, 1.02, .72), 'neck'); s.bone('tail1', q(0, .90, -.72), 'root'); s.bone('tail2', q(0, .66, -.77), 'tail1')
    p('root', (0, .74, -.50), (0, .70, -.12), belly * .92, belly, .16, (.86, 1, 1)); p('chest', (0, .69, 0), (0, .72, .36), belly, belly * .86, .16, (.84, 1, 1)); p('root', (0, .90, -.62), (0, .92, -.3), .10, .10, .2); p('chest', (0, .92, .22), (0, .93, .36), .10, .10, .2)
    p('neck', (0, .82, .42), (0, 1.00, .70), belly * .62, .135, .14, (.72, 1, 1)); p('head', (0, 1.04, .74), (0, 1.00, .82), .125, .118, .06, (.9, 1, 1)); p('head', (0, .98, .84), (0, .87, 1.03), .098, .072, .06, (.95, 1, 1)); p('head', (0, .87, 1.03), (0, .85, 1.06), .074, .068, .03, (1.12, .9, 1))
    for x in (1, -1): p('head', (x * .10, 1.06, .72), (x * .25, 1.02, .69), .040, .022, .03, (1, .8, .55))
    p('tail1', (0, .89, -.73), (0, .66, -.78), .035, .022, .04); p('tail2', (0, .66, -.78), (0, .40 if not wool else .55, -.78), .020, .040, .03)
    p('FL1', (.12, .72, .30), (.135, .42, .27), .115, .062, .09, both=True); p('FL2', (.135, .42, .27), (.135, .10, .29), .050, .034, .03, both=True); p('FL3', (.135, .055, .30), (.135, .030, .325), .042, .040, .02, both=True)
    p('HL1', (.12, .74, -.54), (.145, .48, -.46), .165, .085, .10, both=True); p('HL2', (.145, .48, -.46), (.14, .32, -.60), .070, .046, .05, both=True); p('HL2', (.14, .32, -.60), (.14, .10, -.56), .042, .034, .03, both=True); p('HL3', (.14, .055, -.55), (.14, .030, -.525), .042, .040, .02, both=True)
    if not wool: p('root', (0, .47, -.42), (0, .45, -.36), .085, .075, .07)   # udder
    for x, n in ((1, 'L'), (-1, 'R')): s.leg(n, True, 'chest', q(x * .12, .74, .30), q(x * .135, .42, .27), q(x * .135, .08, .295), q(x * .135, .03, .325)); s.leg(n, False, 'root', q(x * .12, .74, -.54), q(x * .145, .48, -.46), q(x * .14, .08, -.555), q(x * .14, .03, -.525))
    o = s.skin(); s.paint(o, lambda P, N: np.column_stack([colour(P / k), coat(P / k, N) * 10])); o.data.materials.append(material('fur')); objs = [(o, None)]
    for x in (1, -1):
        objs.append((ball('eye', seat(s, q(x * .06, 1.02, .87), (x * .85, .15, .35), .017 * k), .017 * k), 'head')); path = [q(x * a, b, c) for a, b, c in horns]
        for i in range(len(path) - 1):
            a, b = V(*path[i]), V(*path[i + 1]); bpy.ops.mesh.primitive_cone_add(vertices=8, radius1=(.034 - .026 * i / (len(path) - 1)) * k, radius2=(.034 - .026 * (i + 1) / (len(path) - 1)) * k, depth=1); h = bpy.context.object; z = (b - a); L = np.linalg.norm(z); z = z / L; u = np.cross(z, V(0, 0, 1)); u = u / np.linalg.norm(u); w = np.cross(z, u)
            for v in h.data.vertices: v.co = B((a + b) / 2 + u * v.co.x + w * v.co.y + z * v.co.z * L * 1.06)
            h.data.materials.append(material('horn')); objs.append((h, 'head'))
    objs.append((ball('nose', q(0, .875, 1.085), .040 * k, (1.25, .75, .6), 'nose'), 'head')); s.rig(objs, .03 * k)
    tail = lambda p, a=.12: {'tail1': (0, a * W(p, 2), 0), 'tail2': (0, a * 1.6 * W(p, 2, -.1), 0)}; st = .46 * k
    w = s.gait(st, .66, .07 * k, LS, lambda p: (0, .02 * W(p), .02 * W(p, 1, .1), (0, -.02 * k + .006 * k * W(p, 2, .2), 0))); s.clip('walk', 1.0 if k < 1 else 1.35, lambda p: {**w(p), 'neck': (-.10 + .05 * W(p, 2, .1), 0, 0), 'head': (.02, 0, 0), **tail(p)})
    r = s.gait(.62 * k, .42, .13 * k, dict(HL=0., FR=.0, HR=.5, FL=.5), lambda p: (.03 * W(p, 2), 0, 0, (0, -.03 * k + .03 * k * W(p, 2, .1), 0))); s.clip('run', .46 if k < 1 else .62, lambda p: {**r(p), 'neck': (.05 + .06 * W(p, 2), 0, 0), 'head': (.05, 0, 0), **tail(p, .3)})
    br = lambda p: (0, 0, 0, (0, -.018 * k + .004 * k * W(p, 2), 0))
    s.clip('idle', 5.0, lambda p: s.stand(br(p), 0., neck=(-.06, .10 * W(p), 0), head=(-.05 + .03 * W(p, 7), .10 * W(p, 1, .1), .05 * W(p, 2)), **tail(p)))
    s.clip('look', 5.0, lambda p: s.stand(br(p), .02, neck=(.10, .40 * W(p), 0), head=(.03, .35 * W(p, 1, -.03), .05 * W(p, 2)), **tail(p)))
    s.clip('eat', 4.0, lambda p: s.stand((-.03, 0, 0, (0, -.03 * k, 0)), -.10, neck=(-1.12 + .04 * W(p, 2), .10 * W(p), 0), head=(-.10 + .10 * W(p, 5), .08 * W(p, 1, .1), 0), **tail(p))); s.save(); print('KM speed', name, 'walk %.2f run %.2f' % (st / (.66 * (1.0 if k < 1 else 1.35)), .62 * k / (.42 * (.46 if k < 1 else .62))))


def patches(P, seed, size):
    g = np.random.default_rng(seed); f = np.zeros(len(P))
    for _ in range(9): d = g.normal(size=3); d /= np.linalg.norm(d); f += np.sin(P @ d * g.uniform(.7, 1.5) * size + g.uniform(0, 6))
    return f / 3


def mixw(c, k, w): return c * (1 - w[:, None]) + k * w[:, None]


def sheep():
    bare = lambda P: np.maximum(sstep(.70, .77, P[:, 2]), np.maximum(1 - sstep(.36, .44, P[:, 1]), sstep(.14, .17, abs(P[:, 0])) * (P[:, 2] > .6))) * (P[:, 2] > -.70)
    col = lambda P: mixw(np.tile(V(.62, .57, .47), (len(P), 1)) * (.80 + .2 * sstep(.45, .8, P[:, 1]))[:, None], V(.028, .025, .024), bare(P))
    farm('sheep', .70, .0125, 5200, .33, True, [(.06, 1.14, .72), (.15, 1.18, .66), (.22, 1.08, .60), (.23, .96, .68), (.24, .94, .78)], col, lambda P, N: .055 * (1 - bare(P)) + .004)


def cow():
    def col(P):
        w = sstep(-.05, .05, patches(P * V(1, 1, 1), 3, 5.0) - .18); w = np.maximum(w, 1 - sstep(.36, .42, P[:, 1])); w = np.maximum(w, (abs(P[:, 0]) < .045) * (P[:, 2] > .80) * 1.); c = mixw(np.tile(V(.020, .018, .018), (len(P), 1)), V(.66, .63, .57), w)
        pink = np.maximum(sstep(1.02, 1.06, P[:, 2]), (P[:, 1] < .47) * (abs(P[:, 0]) < .08) * (P[:, 2] < -.28) * (P[:, 2] > -.52) * (P[:, 1] > .33)); return mixw(c, V(.50, .27, .22), pink * .8)
    farm('cow', 1.38, .023, 5600, .31, False, [(.07, 1.14, .70), (.13, 1.20, .70), (.15, 1.26, .74)], col, lambda P, N: np.full(len(P), .012))


def highland():
    col = lambda P: mixw(np.tile(V(.34, .125, .036), (len(P), 1)) * (.72 + .45 * sstep(.35, .95, P[:, 1]))[:, None], V(.46, .23, .10), sstep(.95, 1.03, P[:, 2]))
    farm('highland', 1.18, .020, 5600, .34, False, [(.07, 1.12, .70), (.22, 1.10, .71), (.36, 1.13, .75), (.45, 1.24, .78), (.49, 1.36, .75)], col, lambda P, N: .10 * (1 - .75 * sstep(.90, 1.02, P[:, 2])) * sstep(.05, .30, P[:, 1]) + .006)


for f in (bear, fox, eagle, whale, sheep, cow, highland):
    if ONLY and f.__name__ not in ONLY: continue
    bpy.ops.wm.read_factory_settings(use_empty=True); f()
