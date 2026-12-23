"""Models three car interiors: a modern off-roader, a plain old one and a sports car.

Blender -b --disable-autoexec -P tools/build_cabin.py -- <truck|classic|sport> <out dir> [preview.png]

Everything is drawn in the axes of the game (x left, y up, z ahead, metres). The origin is the front edge of the dashboard
in the middle of the car. The file holds separate parts that the game puts in place: Dash, Shelf, Wheel, Column, Door, Seat, Console, Visor, Mirror.
Ambient occlusion is baked into the vertex colours.
"""
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector, Matrix

A = sys.argv[sys.argv.index("--") + 1:]; STYLE, OUT = A[0], A[1]; PREVIEW = A[2] if len(A) > 2 else ""
SPORT, OLD = STYLE == "sport", STYLE == "classic"
bpy.ops.wm.read_factory_settings(use_empty=True)
COL = {"soft": (.045, .045, .048, 1, .72), "mid": (.10, .098, .095, 1, .70), "accent": (.22, .09, .04, 1, .6), "trim": (.52, .53, .55, 1, .32), "gloss": (.008, .008, .009, 1, .12), "thread": (.62, .60, .56, 1, .7), "dark": (.012, .012, .013, 1, .6), "metal": (.75, .75, .76, 1, .2), "carpet": (.025, .025, .027, 1, .95), "mark": (.75, .78, .8, 1, .5), "red": (.6, .03, .02, 1, .4), "liner": (.42, .41, .39, 1, .9)}
MATS = {}
for n, c in COL.items():
    m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = c[:3] + (1,); b.inputs["Roughness"].default_value = c[4]; b.inputs["Metallic"].default_value = 1.0 if n in ("trim", "metal") else 0.0; MATS[n] = m
PARTS = {}; now = "Dash"


def part(n): global now; now = n


def B(p): return Vector((p[0], -p[2], p[1]))  # game axes to Blender


def add(verts, faces, mat, smooth=True, xf=None):
    """xf: 4x4 matrix in game axes."""
    v = [Vector(p) for p in verts]
    if xf is not None: v = [xf @ p for p in v]
    me = bpy.data.meshes.new(now); me.from_pydata([B(p) for p in v], [], faces); me.materials.append(MATS[mat])
    for f in me.polygons: f.use_smooth = smooth
    o = bpy.data.objects.new(now, me); bpy.context.scene.collection.objects.link(o); PARTS.setdefault(now, []).append(o); return o


def T(x, y, z, rx=0, ry=0, rz=0): return Matrix.Translation((x, y, z)) @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")


def fix(o, inward=None):
    """Normals outward for closed shapes."""
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); return o


def rbox(size, mat, xf, r=.004, seg=3, taper=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper and v.co.z < 0: v.co.x *= taper; v.co.y *= taper
    r = min(r, min(size) * .49)
    if r > 0: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r, segments=seg, profile=.5, affect="EDGES", clamp_overlap=True)
    bm.verts.ensure_lookup_table(); vs = [v.co.copy() for v in bm.verts]; fs = [[v.index for v in f.verts] for f in bm.faces]; bm.free()
    o = fix(add(vs, fs, mat, True, xf)); flat(o); return o


def flat(o, deg=35):  # crisp edges stay crisp
    me = o.data; bm = bmesh.new(); bm.from_mesh(me)
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(deg): e.smooth = False
    bm.to_mesh(me); bm.free()


def turned(prof, mat, xf, n=40, knurl=0, amp=0.0):
    prof = prof[:-1] if prof[-1][0] == 0 and len(prof) > 2 else prof
    """A shape turned on a lathe round z: prof is [(radius, z)], from the back to the front (towards the driver is -z)."""
    vs, fs = [], []
    for r, z in prof:
        for k in range(n):
            a = math.tau * k / n; q = r * (1 + (amp * math.cos(a * knurl) if knurl and r > prof[0][0] * .6 else 0)); vs.append((math.cos(a) * q, math.sin(a) * q, z))
    for i in range(len(prof) - 1):
        for k in range(n): fs.append([i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k])
    fs.append([k for k in range(n)][::-1]); fs.append([(len(prof) - 1) * n + k for k in range(n)]); o = fix(add(vs, fs, mat, True, xf)); flat(o); return o


def tube(path, rad, mat, xf=None, n=14, closed=False, squash=1.0):
    P = [Vector(p) for p in path]; m = len(P); vs, fs = [], []
    up = Vector((0, 0, 1))
    for i, p in enumerate(P):
        d = (P[(i + 1) % m] - P[i - 1]) if closed else (P[min(i + 1, m - 1)] - P[max(i - 1, 0)]); d.normalize(); u = up if abs(d.dot(up)) < .95 else Vector((0, 1, 0)); x = d.cross(u).normalized(); y = x.cross(d); r = rad(i / (m - 1)) if callable(rad) else rad
        for k in range(n): a = math.tau * k / n; vs.append(p + x * math.cos(a) * r + y * math.sin(a) * r * squash)
    for i in range(m if closed else m - 1):
        j = (i + 1) % m
        for k in range(n): fs.append([i * n + k, i * n + (k + 1) % n, j * n + (k + 1) % n, j * n + k])
    if not closed: fs.append(list(range(n))[::-1]); fs.append([(m - 1) * n + k for k in range(n)])
    return fix(add(vs, fs, mat, True, xf))


def grid(f, nu, nv, mat, xf=None, face=(0, 0, -1), closed_u=False):
    """f(u, v) in 0..1 gives a point. The front is turned towards `face`."""
    vs = [f(i / (nu - 1), j / (nv - 1)) for j in range(nv) for i in range(nu)]; fs = [[j * nu + i, j * nu + i + 1, (j + 1) * nu + i + 1, (j + 1) * nu + i] for j in range(nv - 1) for i in range(nu - 1)]
    o = add(vs, fs, mat, True, xf); s = sum((f_.normal * f_.area for f_ in o.data.polygons), Vector()); w = (xf.to_3x3() @ Vector(face)) if xf is not None else Vector(face)
    if s.dot(B(w)) < 0: o.data.flip_normals()
    return o


def stitches(path, nrm, gap=.0085, long=.0052, w=.0013, xf=None):
    P = [Vector(p) for p in path]; L = [0]
    for a, b in zip(P, P[1:]): L.append(L[-1] + (b - a).length)
    vs, fs = [], []; s = gap * .5; n0 = Vector(nrm) if not callable(nrm) else None; i = 0
    while s < L[-1] - gap * .5:
        while L[i + 1] < s: i += 1
        t = (s - L[i]) / (L[i + 1] - L[i]); p = P[i].lerp(P[i + 1], t); d = (P[i + 1] - P[i]).normalized(); n = (n0 or Vector(nrm(p))).normalized(); x = d.cross(n).normalized(); k = len(vs)
        for a, h in ((-1, 0), (-.6, 1), (.6, 1), (1, 0)):
            for e in (-1, 1): vs.append(p + d * long * .5 * a + x * w * .5 * e + n * (.0012 * h - .0002))
        for q in range(3): fs.append([k + q * 2, k + q * 2 + 1, k + q * 2 + 3, k + q * 2 + 2])
        s += gap
    o = add(vs, fs, "thread", True, xf); return o


def ss(a, b, x): t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)


def bump(x, c, w, e): return ss(c - w - e, c - w, x) * (1 - ss(c + w, c + w + e, x))


def curve(pts, n):
    """Catmull-Rom through points, evenly spaced in length."""
    P = np.array([pts[0]] + list(pts) + [pts[-1]], float); out = []
    for i in range(1, len(P) - 2):
        for t in np.linspace(0, 1, 24, endpoint=False): a, b, c, d = P[i - 1:i + 3]; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(P[-2]); out = np.array(out); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))]; q = np.linspace(0, s[-1], n); return np.stack([np.interp(q, s, out[:, k]) for k in range(out.shape[1])], 1)


HALF = .745
# ------------------------------------------------------------------ dashboard
part("Dash")
if SPORT: sec = [(.26, .000), (.16, .014), (.07, .014), (.018, .002), (.0, -.022), (.008, -.050), (.045, -.085), (.050, -.110), (.018, -.140), (.004, -.185), (.020, -.26), (.075, -.36), (.14, -.52)]
elif OLD: sec = [(.26, .004), (.12, .010), (.035, .010), (.006, .002), (.000, -.018), (.012, -.034), (.022, -.042), (.022, -.100), (.022, -.170), (.016, -.186), (-.004, -.200), (-.006, -.235), (.02, -.275), (.08, -.33), (.14, -.52)]
else: sec = [(.26, .006), (.15, .020), (.06, .020), (.014, .008), (-.002, -.016), (.006, -.040), (.030, -.056), (.032, -.066), (.030, -.120), (.022, -.132), (-.012, -.150), (-.024, -.195), (-.010, -.26), (.05, -.34), (.14, -.52)]
C = curve(sec, 110); NX = 170


def dash_z(x, t):
    z = -.030 * (abs(x) / HALF) ** 4                                                      # wraps round towards the doors
    if SPORT: z += -.045 * math.exp(-(x / .16) ** 2) * ss(.10, .5, t)
    return z


def dash(u, v):
    x = (u - .5) * 2 * HALF; i = v * (len(C) - 1); k = min(int(i), len(C) - 2); z, y = C[k] + (C[k + 1] - C[k]) * (i - k)
    z += dash_z(x, v); z += .075 * bump(x, .36, .170, .014) * ss(-.135, -.110, y) * (1 - ss(.03, .12, z)); return (x, y, z)  # room for the dials


grid(dash, NX, 110, "soft")
face_z = lambda x, y: float(np.interp(-y, -C[:, 1][20:], C[:, 0][20:])) + dash_z(x, .5)
# seam along the edge of the padded top
i0 = int(np.argmax(C[:, 1] < (.012 if not OLD else .008) * (C[:, 0] < .06) - (C[:, 0] >= .06))) or 40
edge = min(range(len(C)), key=lambda i: abs(C[i][0] - .030) + (0 if C[i][1] > -.005 else 9)); nz, ny = -(C[edge + 1][1] - C[edge - 1][1]), (C[edge + 1][0] - C[edge - 1][0]); nrm = Vector((0, -ny, nz)); nrm = nrm if nrm.y > 0 else -nrm
for off in (0, 3): stitches([(x, C[edge + off][1] + .0004, C[edge + off][0] + dash_z(x, edge / 110)) for x in np.linspace(-HALF + .02, HALF - .02, 120)], nrm)
if not OLD:  # lid of the glovebox
    box = [(-.245, -.168), (-.665, -.168), (-.665, -.325), (-.245, -.325)]; q = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(box, box[1:] + box[:1]) for t in np.linspace(0, 1, 14, endpoint=False)]
    tube([(x, y, face_z(x, y) - .0002) for x, y in q], .0011, "dark", None, 6, True)
yt = {"truck": -.093, "classic": -.106, "sport": -.098}[STYLE]
if not OLD:  # band of metal or lacquer across the car
    h = .046 if not SPORT else .020
    grid(lambda u, v: ((u - .5) * 2 * (HALF - .01), yt + (v - .5) * h, face_z((u - .5) * 2 * (HALF - .01), yt) - .004 - .004 * math.sqrt(max(1 - (2 * v - 1) ** 4, 0))), 160, 14, "trim")
else:  # painted steel panel with its screws
    grid(lambda u, v: ((u - .5) * 2 * (HALF - .012), yt + (v - .5) * .128, .0175 + dash_z((u - .5) * 2 * (HALF - .012), .5) - .0035 * min(1, 14 * min(v, 1 - v))), 160, 24, "accent")
    for x in (-.70, -.44, -.215, .125, .165, .58, .70):
        for y in (yt + .052, yt - .052): turned([(.0055, .002), (.0055, -.0015), (.004, -.003), (.0, -.003)], "metal", T(x, y, .013 + dash_z(x, .5)), 14)


def vent(x, y, w, h, tilt=-.14, ry=0.0):
    z = face_z(x, y) - .010; X = T(x, y, z, tilt, ry); t = .007
    for q in ((0, h / 2, w + t, t), (0, -h / 2, w + t, t)): rbox((q[2], q[3], .022), "gloss", X @ T(q[0], q[1], 0), .0028)
    for e in (-1, 1): rbox((t, h + t, .022), "gloss", X @ T(e * w / 2, 0, 0), .0028)
    rbox((w, h, .004), "dark", X @ T(0, 0, .016), 0); n = max(3, round(h / .012))
    for i in range(n): rbox((w - .004, .0028, .016), "mid", X @ T(0, (i + .5) / n * h - h / 2, .003, .35), .001, 2)
    for i in range(5): rbox((.0016, h - .004, .010), "dark", X @ T((i + .5) / 5 * w - w / 2, 0, .012), 0)
    rbox((.014, .010, .008), "trim", X @ T(0, 0, -.008), .003)


def round_vent(x, y, r):
    z = face_z(x, y) - .006; X = T(x, y, z, -.12); turned([(r + .006, .02), (r + .008, -.004), (r + .005, -.010), (r - .001, -.008), (r - .003, .012), (0, .012)], "trim" if SPORT else "gloss", X, 48); turned([(r - .003, .010), (r - .003, .011), (0, .011)], "dark", X, 32)
    for i in range(5): y1 = (i - 2) * r * .36; w = 2 * math.sqrt(max((r - .004) ** 2 - y1 ** 2, 0)); rbox((w, .0026, .012), "mid", X @ T(0, y1, .002, .3), .0008, 2)
    turned([(.006, .004), (.006, -.006), (.004, -.008), (0, -.008)], "trim", X, 20)


if OLD:
    for x in (.665, -.665): round_vent(x, -.105, .036)
elif SPORT:
    for x in (.655, -.655): round_vent(x, -.100, .040)
else:
    for x in (.655, -.655): vent(x, -.094, .100, .064)


def knob(X, r=.019, deep=.020, mark=True):
    turned([(r * 1.22, .003), (r * 1.22, -.003), (r * 1.12, -.005)], "gloss", X, 40); turned([(r, .0), (r, -deep * .75), (r * .93, -deep * .95), (r * .80, -deep), (0, -deep)], "trim" if not OLD else "dark", X, 72, 36, .025)
    turned([(r * .72, -deep * .9), (r * .72, -deep * 1.04), (0, -deep * 1.04)], "dark", X, 32)
    if mark: rbox((.0016, r * .5, .001), "mark", X @ T(0, r * .52, -deep * 1.05), 0)


def button(X, w=.024, h=.013, mark="mark"):
    rbox((w, h, .008), "dark", X, .0022); 
    if mark: rbox((w * .28, .0015, .0006), mark, X @ T(0, -h * .18, -.0042), 0); rbox((w * .14, .0015, .0006), mark, X @ T(0, h * .14, -.0042), 0)


# ------------------------------------------------------------------ centre stack
if OLD:
    X = T(-.03, yt + .014, .012, -.05); rbox((.196, .062, .016), "gloss", X, .004); rbox((.120, .030, .004), "dark", X @ T(0, .008, -.009), .002)  # radio; the game lights its window
    for e in (-1, 1): knob(X @ T(e * .080, .004, -.008), .0125, .016)
    for i in range(6): button(X @ T(-.050 + i * .020, -.020, -.008), .017, .010)
    for i, x in enumerate((-.105, -.03, .045)): knob(T(x, yt - .040, .010, -.05), .0165, .018)
    for i in range(4): X = T(-.30 - i * .034, yt + .030, .012, -.05); rbox((.018, .030, .008), "dark", X, .002); rbox((.012, .020, .006), "trim", X @ T(0, .0, -.005, .35), .002)  # rocker switches
    tube([(-.655 + .02, yt - .012, .010), (-.63, yt - .012, -.030), (-.55, yt - .012, -.040), (-.40, yt - .012, -.040), (-.32, yt - .012, -.030), (-.295, yt - .012, .010)], .0125, "dark", None, 16)  # grab bar
    for x in (-.635, -.295): turned([(.022, .004), (.022, -.004), (.018, -.007), (0, -.007)], "metal", T(x, yt - .012, .012), 24)
else:
    top = .010 if SPORT else .055; X = T(-.03 if not SPORT else 0, 0, 0)
    if not SPORT:
        S_ = X @ T(0, -.030, -.040, -.12); rbox((.292, .176, .020), "gloss", S_, .009, 4); rbox((.300, .184, .012), "trim", S_ @ T(0, 0, .006), .010, 4)
        for e in (-1, 1): knob(S_ @ T(e * .118, -.074, -.010), .0085, .012, False)
        rbox((.20, .16, .07), "soft", S_ @ T(0, -.005, .045), .02)
    def stack(u, v):  # flares out of the dash and runs down to the console
        w = (.158 if not SPORT else .128) + .020 * ss(.5, 1, v); a = (u - .5) * 2; x = a * w; e = max(abs(a) - .86, 0) / .14; y = -.055 - v * .40; z0 = -.042 - .015 * math.sin(v * math.pi) - (.055 if SPORT else .035) * v ** 2; return (x + (-.03 if not SPORT else 0) * (1 - v), y, z0 + .075 * e ** 2.2)
    grid(stack, 60, 60, "soft"); cx = lambda y: (-.03 if not SPORT else 0) * (1 - (-.055 - y) / .40); sz = lambda y: stack(.5, (-.055 - y) / .40)[2]; tl = -.10
    if SPORT:
        for i, x in enumerate((-.078, 0, .078)): X = T(x, -.092, sz(-.092) - .002, -.25); turned([(.031, .02), (.032, -.006), (.029, -.010), (.026, -.007), (.025, .012), (0, .012)], "trim", X, 48); [rbox((2 * math.sqrt(.024 ** 2 - ((k - 1.5) * .012) ** 2), .0024, .010), "mid", X @ T(0, (k - 1.5) * .012, .002, .3), .0008, 2) for k in range(4)]; turned([(.024, .010), (0, .011)], "dark", X, 24)
        rbox((.236, .128, .012), "gloss", T(0, -.196, sz(-.196) + .002, -.16), .008, 4)
        for i in range(7): X = T(-.093 + i * .031, -.292, sz(-.292) - .004, -.30); rbox((.021, .034, .010), "gloss", X, .003); rbox((.009, .026, .013), "trim", X @ T(0, .002, -.010, .30 if i % 2 else -.30), .003)
        for e in (-1, 1): stitches([(e * stack(.5 + .43, v)[0], stack(.5 + .43, v)[1], stack(.5 + .43, v)[2] - .0006) for v in np.linspace(.02, .98, 40)], (0, 0, -1))
    else:
        for e in (-1, 1): y = -.168; vz = sz(y); X = T(cx(y) + e * .072, y, vz + .004, tl); w, h, t = .118, .040, .006; [rbox((w + t, t, .020), "gloss", X @ T(0, s * h / 2, 0), .0025) for s in (-1, 1)]; [rbox((t, h + t, .020), "gloss", X @ T(s * w / 2, 0, 0), .0025) for s in (-1, 1)]; rbox((w, h, .004), "dark", X @ T(0, 0, .010), 0); [rbox((w - .004, .0026, .014), "mid", X @ T(0, (k - 1) * .012, .001, .35), .001, 2) for k in range(3)]; rbox((.012, .009, .008), "trim", X @ T(0, 0, -.009), .003)
        y = -.232; rbox((.262, .052, .010), "gloss", T(cx(y), y, sz(y) + .002, tl), .006, 4)
        for x in (-.100, .100): knob(T(cx(y) + x, y, sz(y) - .004, tl), .0205, .022)
        for i in range(5): button(T(cx(y) - .056 + i * .028, y + .011, sz(y) - .004, tl), .024, .014); button(T(cx(y) - .056 + i * .028, y - .009, sz(y) - .004, tl), .024, .014, "red" if i == 2 else "mark")
        y = -.292; rbox((.23, .034, .008), "dark", T(cx(y), y, sz(y) + .002, tl), .005)
        for i in range(6): button(T(cx(y) - .090 + i * .036, y, sz(y) - .002, tl), .030, .020)
        for e in (-1, 1): stitches([(stack(.5 + e * .43, v)[0], stack(.5 + e * .43, v)[1], stack(.5 + e * .43, v)[2] - .0006) for v in np.linspace(.02, .98, 40)], (0, 0, -1))
        tube([(-.30, -.093, .020), (-.31, -.093, -.030), (-.36, -.093, -.046), (-.50, -.093, -.048), (-.55, -.093, -.032), (-.56, -.093, .016)], .0135, "soft", None, 18); stitches([(x, -.093 + .0136, -.047) for x in np.linspace(-.365, -.495, 20)], (0, 1, 0))
    if not SPORT: rbox((.032, .008, .006), "trim", T(-.455, -.182, face_z(-.455, -.182) - .003), .002)
# ------------------------------------------------------------------ hood over the dials
W, Hh = (.205, .128) if not SPORT else (.190, .130)
def hood(u, v):  # an arch that leans over the instruments; v runs from the dash to the lip and back inside
    a = math.pi * (1.06 * u - .03); p = 3.2; c, s = math.cos(a), math.sin(a); k = (abs(c) ** p + abs(s) ** p) ** (-1 / p); q = curve_h(v); return (.36 + c * k * (W - q[1]), -.060 + s * k * (Hh + .012 - q[1]) + q[2], q[0])
Hc = curve([(.13, -.010, -.035), (.06, -.002, -.008), (-.01, .0, .0), (-.055, .0, .0), (-.070, .003, -.002), (-.074, .008, -.004), (-.066, .013, -.004), (-.03, .015, -.004), (.030, .017, -.004)], 50)
curve_h = lambda v: Hc[min(int(round(v * 49)), 49)]
o = grid(hood, 70, 40, "soft"); fix(o)
stitches([hood(u, .45) for u in np.linspace(.03, .97, 90)], lambda p: (p.x - .36, (p.y + .06) * 2, 0))
rbox((W * 2 - .05, .145, .006), "dark", T(.36, -.030, .030, -.16), .004); rbox((W * 2, .012, .09), "soft", T(.36, -.108, -.018, .12), .005)
if not SPORT:
    for e in (-1, 1): turned([(.066, .012), (.067, -.008), (.064, -.012), (.060, -.009), (.0585, .006)], "trim", T(.36 + e * .098, -.012, .012, -.16), 64)
else: turned([(.074, .012), (.075, -.008), (.072, -.012), (.068, -.009), (.0665, .006)], "trim", T(.36, -.012, .010, -.16), 72)

# ------------------------------------------------------------------ top pad between dash and windscreen, stretched by the game (z 0..1)
part("Shelf"); grid(lambda u, v: ((u - .5) * 2 * HALF, sec[0][1] - .010 * v, v), 40, 12, "soft", None, (0, 1, 0)); rbox((.9, .004, .10), "dark", T(0, sec[0][1] - .004, .72), .001)
for i in range(26): rbox((.004, .003, .085), "mid", T(-.42 + i * .0336, sec[0][1] - .0015, .72), 0)

# ------------------------------------------------------------------ steering wheel, drawn round its own centre; the driver looks along +z
part("Wheel"); RW = .182 if not SPORT else .176; thick = .0165 if not OLD else .0128
def rim_r(a):
    if not SPORT: return RW
    s = math.sin(a); flatr = .148 / max(-s, 1e-3); k = 14; return (RW ** -k + (flatr ** -k if s < 0 else 0)) ** (-1 / k)
N = 160; ang = [math.tau * i / N for i in range(N)]
def grip(a): d = min(abs((a - x + math.pi) % math.tau - math.pi) for x in (math.radians(38), math.radians(142))); return 1 + (0 if OLD else .16) * math.exp(-(d / .16) ** 2)
vs, fs = [], []
for a in ang:
    for k in range(20): b = math.tau * k / 20; r = thick * grip(a); vs.append(((rim_r(a) + math.cos(b) * r * .92) * math.cos(a), (rim_r(a) + math.cos(b) * r * .92) * math.sin(a), math.sin(b) * r * 1.12))
for i in range(N):
    for k in range(20): fs.append([i * 20 + k, i * 20 + (k + 1) % 20, ((i + 1) % N) * 20 + (k + 1) % 20, ((i + 1) % N) * 20 + k])
fix(add(vs, fs, "soft"))
stitches([((rim_r(a) - thick * grip(a) * .93) * math.cos(a), (rim_r(a) - thick * grip(a) * .93) * math.sin(a), 0) for a in ang + [ang[0]]], lambda p: (-p.x, -p.y, 0), .0075, .0062)
if not OLD:
    for a in (math.radians(12), math.radians(168), math.radians(-14), math.radians(194)): tube([((rim_r(a) + math.cos(b) * thick * 1.0) * math.cos(a), (rim_r(a) + math.cos(b) * thick * 1.0) * math.sin(a), math.sin(b) * thick * 1.2) for b in np.linspace(0, math.tau, 24, endpoint=False)], .0013, "dark", None, 6, True)
def spoke(a, w0, w1, r0=.045, r1=RW - .006, mat="mid", lift=0.0):
    c, s = math.cos(a), math.sin(a)
    def f(u, v): b = math.tau * u; q = r0 + (r1 - r0) * v; w = w0 + (w1 - w0) * v ** .8 + .010 * math.exp(-((1 - v) / .10) ** 2); y = math.cos(b); z = math.sin(b); k = (abs(y) ** 4 + abs(z) ** 4) ** -.25; y, z = y * k * w, z * k * .0075; h = .020 * (1 - v) ** 1.5 * -1 + lift; return (c * q - s * y, s * q + c * y, z + h * 1.0 + .004)
    fix(grid(f, 33, 24, mat))
if OLD:
    for a in (math.pi / 2 + 2.09, math.pi / 2 - 2.09, math.pi / 2 + math.pi if 0 else 0): pass
    for a in (0, math.pi, -math.pi / 2): spoke(a, .017, .012, mat="trim")
    turned([(.052, .03), (.052, -.010), (.047, -.022), (.034, -.030), (0, -.032)], "soft", T(0, 0, 0), 56); turned([(.022, -.029), (.022, -.0335), (.019, -.035), (0, -.035)], "trim", T(0, 0, 0), 40)
else:
    for a in (math.radians(-6), math.radians(186)): spoke(a, .031, .022)
    if SPORT: spoke(-math.pi / 2, .024, .017, r1=.142, mat="trim")
    else: [spoke(-math.pi / 2 + e * .26, .013, .012, mat="trim") for e in (-1, 1)]
    def pad(u, v):
        x, y = (u - .5) * 2, (v - .5) * 2; k = max(abs(x), abs(y), 1e-6); n = (abs(x) ** 3.4 + abs(y) ** 3.4) ** (1 / 3.4); x, y = x * k / n, y * k / n; r = min(k, 1); w = .072 - .010 * (y < 0) * abs(y); return (x * w, y * .058 - .004, -.036 + .026 * r ** 5 + (.030 * ss(.93, 1, r)))
    grid(pad, 60, 60, "soft"); s = [pad(.5 + .5 * .80 * (1 if abs(math.cos(t)) > abs(math.sin(t)) else abs(math.cos(t) / math.sin(t))) * (1 if math.cos(t) > 0 else -1), .5 + .5 * .80 * (1 if abs(math.sin(t)) > abs(math.cos(t)) else abs(math.sin(t) / math.cos(t))) * (1 if math.sin(t) > 0 else -1)) for t in np.linspace(.01, math.tau + .01, 120)]
    tube([(p[0], p[1], p[2] - .0002) for p in s[:-1]], .0009, "dark", None, 6, True); turned([(.017, -.030), (.017, -.0375), (.0145, -.0385), (.013, -.0375), (0, -.0375)], "trim", T(0, 0, 0), 48)
    for e in (-1, 1):
        X = T(e * .105, -.012, -.012, 0, e * -.10, e * .10); rbox((.052, .044, .010), "gloss", X, .006, 4)
        for i in range(3): button(X @ T(0, .0135 - i * .0135, -.006), .040, .0105)
        if SPORT: rbox((.030, .105, .004), "metal", T(e * .118, .045, .030, 0, e * .2, e * -.30), .0018)
part("Column"); rbox((.105, .090, .20), "mid", T(0, -.012, .13), .026, 5)
for e in (-1, 1): tube([(e * .045, .008, .060), (e * .10, .016, .055), (e * .165, .026, .046)], .0055, "dark", None, 12); tube([(e * .150, .0235, .048), (e * .200, .032, .040)], lambda t: .0092 - .002 * abs(2 * t - 1), "dark", None, 16); rbox((.010, .0014, .0008), "mark", T(e * .176, .0285, .0345), 0)

# ------------------------------------------------------------------ door on the left; the game mirrors it for the right. x = 0 is the inner face, z = 0 the dash
part("Door"); D0, D1, BELT = -1.02, .16, -.010 if not SPORT else -.030
def door(u, v):
    z = D0 + (D1 - D0) * u; y = BELT - v * .60; x = .0 + .030 * ss(.0, .06, v) * -1 + .022 * ss(.0, .05, v)
    x += -.018 * math.exp(-((v - .10) / .07) ** 2) + .030 * ss(.20, .34, v) - .010 * ss(.62, .72, v); return (x + .030 * (1 - math.sqrt(max(1 - max(0, 1 - v / .035) ** 2, 0))), y, z)
grid(door, 40, 80, "soft", None, (-1, 0, 0)); stitches([door(u, .055) for u in np.linspace(.01, .99, 150)], (-1, .4, 0))
grid(lambda u, v: (door(u, .235 + .10 * v)[0] - .004 - .003 * math.sqrt(max(1 - (2 * v - 1) ** 4, 0)), door(u, .235 + .10 * v)[1], D0 + .06 + (D1 - D0 - .12) * u), 60, 12, "accent" if not OLD else "mid", None, (-1, 0, 0))
arm = lambda z: ss(-.95, -.80, z) * (1 - ss(-.12, .03, z))
def rest(u, v): z = -.96 + 1.0 * u; k = arm(z); b = math.pi * v; return (.022 - .078 * k * math.sin(b) ** .55, BELT - .225 - .030 * (1 - k) + .030 * math.cos(b) * (1 + .3 * k), z)
fix(grid(rest, 70, 24, "soft")); stitches([rest(u, .28) for u in np.linspace(.12, .90, 90)], (-.5, 1, 0))
X = T(-.030, BELT - .191, -.30, 0, 0, 0); rbox((.052, .007, .150), "gloss", X, .003)
for i in range(3): rbox((.018, .010, .024), "dark", X @ T(-.004, .005, -.045 + i * .040, .15), .003)
rbox((.010, .036, .118), "dark", T(.004, BELT - .125, -.17), .004); rbox((.012, .016, .098), "metal", T(-.004, BELT - .122, -.17, .06), .006, 4)
for i in range(7): turned([(.078 - i * .011, .004), (.078 - i * .011, -.003 - (i == 0) * .003), (.0725 - i * .011, -.003), (.0725 - i * .011, .004)], "trim" if i == 0 else "dark", T(.026, BELT - .44, -.02, 0, math.pi / 2), 48)
tube([(.0, BELT - .40, -.42), (-.035, BELT - .405, -.42), (-.038, BELT - .41, -.60), (-.035, BELT - .405, -.78), (.0, BELT - .40, -.78)], .012, "soft"); rbox((.05, .10, .44), "mid", T(.006, BELT - .50, -.58), .02)

# ------------------------------------------------------------------ seat: origin on the floor side of the cushion's middle
part("Seat"); bol = .055 if SPORT else .038 if not OLD else .020
def shape(w, side, groove):
    def f(u, v):
        a = (u - .5) * 2; x = a * w; d = side * ss(.52, .82, abs(a)) - .055 * ss(.90, 1.0, abs(a)) ** 1.5 * 1.6
        q = (v * groove) % 1; d -= .006 * math.exp(-(min(q, 1 - q) / .05) ** 2) * (1 - ss(.50, .56, abs(a))); d -= .005 * math.exp(-((abs(a) - .54) / .018) ** 2); return x, d
    return f
fb = shape(.255, bol, 6)
def cushion(u, v): x, d = fb(u, v); e = ss(0, .05, v) * (1 - .0); z = .27 - .53 * v; return (x, .13 + d + .03 * (1 - v) - .055 * (1 - ss(0, .14, v)) ** 2, z + .02 * (1 - e))
def backr(u, v): x, d = fb(u, v); w = 1 - .16 * ss(.55, 1, v); y = .16 + .60 * v; return (x * w, y - .03 * ss(.8, 1, v) * (2 * u - 1) ** 2, -.235 - .17 * v + d + .018 * math.sin(v * math.pi) - .07 * ss(.94, 1, v) ** 2)
grid(cushion, 70, 60, "soft", None, (0, 1, 0)); grid(backr, 70, 70, "soft", None, (0, 0, 1)); grid(lambda u, v: (backr(u, v)[0], backr(u, v)[1], backr(u, v)[2] - .09 * (1 - .5 * ss(.8, 1, v))), 30, 20, "mid", None, (0, 0, -1))
for e in (-1, 1):
    grid(lambda u, v, e=e: (e * .255 * (1 - .16 * ss(.55, 1, v)), backr(1, v)[1], backr(1, v)[2] - .09 * u), 6, 30, "mid", None, (e, 0, 0)); grid(lambda u, v, e=e: (e * .255, cushion(1, u)[1] * (1 - v), cushion(1, u)[2]), 30, 6, "mid", None, (e, 0, 0))
    stitches([tuple(np.add(cushion(.5 + e * .27, v), (0, .001, 0))) for v in np.linspace(.08, .97, 60)], (0, 1, 0)); stitches([tuple(np.add(backr(.5 + e * .27, v), (0, 0, .001))) for v in np.linspace(.05, .95, 70)], (0, .2, 1))
    if not SPORT: tube([(e * .055, .74, -.425), (e * .055, .84, -.435)], .006, "metal")
rbox((.255, .165, .095), "soft", T(0, .885 if not SPORT else .80, -.425, -.10), .042, 6)
grid(lambda u, v: ((u - .5) * .5, .02 + .10 * v, .30 - .03 * (1 - v)), 8, 6, "mid", None, (0, 0, 1))

# ------------------------------------------------------------------ console between the seats: y = 0 is the floor
part("Console"); CH = .30 if SPORT else .27
def tunnel(u, v): b = math.pi * v; z = .22 - 1.0 * u; k = CH + (.07 * ss(.15, -.02, z) if 0 else 0) - .05 * ss(-.05, .22, z) * 0; return (math.copysign(abs(math.cos(b)) ** .35, math.cos(b)) * .115, k * math.sin(b) ** .35, z)
fix(grid(tunnel, 40, 50, "mid")); rbox((.176, .010, .36), "gloss" if not OLD else "dark", T(0, CH + .001, .03), .004)
if SPORT or not OLD: rbox((.182, .006, .366), "trim", T(0, CH - .001, .03), .003)
sx, sz_ = 0 if not OLD else .02, .02
def boot(u, v): a = math.tau * u; r = .044 * (1 - v) ** .8 + .010; r *= 1 + .10 * math.sin(v * 22) * (1 - v); q = (abs(math.cos(a)) ** 4 + abs(math.sin(a)) ** 4) ** -.25; q = 1 + (q - 1) * (1 - v); return (sx + math.cos(a) * r * q, CH + .006 + .075 * v, sz_ + math.sin(a) * r * q * 1.15)
if not SPORT:
    fix(grid(boot, 40, 30, "soft")); tube([(sx, CH + .06, sz_), (sx, CH + .13, sz_ - .012)], .006, "metal")
    if OLD: turned([(.012, .02), (.022, .008), (.0255, -.008), (.021, -.022), (.010, -.029), (0, -.030)], "dark", T(sx, CH + .145, sz_ - .012, math.pi / 2), 40); tube([(-.055, CH, .10), (-.058, CH + .10, .085)], .005, "metal"); turned([(.009, .012), (.016, .004), (.016, -.008), (.008, -.018), (0, -.018)], "red", T(-.058, CH + .11, .084, math.pi / 2), 28)
    else: rbox((.046, .085, .038), "soft", T(sx, CH + .155, sz_ - .016, .12), .016, 5); rbox((.040, .010, .034), "trim", T(sx, CH + .196, sz_ - .021, .12), .005); knob(T(.055, CH + .004, .125, math.pi / 2), .021, .020); [button(T(-.045, CH + .006, .145 - i * .026, math.pi / 2), .032, .018, "red" if i == 0 else "mark") for i in range(4)]
else:
    rbox((.050, .016, .072), "red", T(0, CH + .012, .10), .006); rbox((.036, .014, .050), "metal", T(0, CH + .022, .10), .005); [button(T(-.040 + i * .040, CH + .007, .030, math.pi / 2), .034, .026) for i in range(3)]
for z in (-.075, -.165) if not OLD else (-.10,):
    turned([(.041, -.055), (.042, .001), (.040, .004), (.036, .001), (.034, -.050), (0, -.050)], "trim" if not OLD else "dark", T(0, CH + .003, z, -math.pi / 2), 48); turned([(.034, -.046), (0, -.045)], "dark", T(0, CH, z, -math.pi / 2), 24)
rbox((.200, .075, .34), "soft", T(0, CH + .022, -.42), .026, 5); [stitches([(e * .072, CH + .0605, z) for z in np.linspace(-.57, -.27, 40)], (0, 1, 0)) for e in (-1, 1)]
if OLD or SPORT: tube([(.075, CH - .01, -.17), (.078, CH + .03, -.10), (.078, CH + .055, .0)], .010, "dark"); rbox((.022, .024, .10), "soft", T(.078, CH + .060, .03, -.18), .009, 4)

# ------------------------------------------------------------------ under the roof
part("Visor"); rbox((.40, .014, .155), "liner", T(0, 0, 0), .007, 4); stitches([(x, -.0072, -.068) for x in np.linspace(-.18, .18, 44)], (0, -1, 0)); rbox((.12, .003, .060), "gloss", T(-.04, -.007, .0), .001)
part("Mirror")
def shell(u, v): a = math.tau * u; c, s = math.cos(a), math.sin(a); k = (abs(c) ** 3.6 + abs(s) ** 3.6) ** (-1 / 3.6); r = [1.0, 1.02, 1.0, .90, .55, 0][min(int(v * 5 + .5), 5)]; return (c * k * .124 * r, s * k * .036 * r, [-.006, .0, .012, .024, .032, .034][min(int(v * 5 + .5), 5)])
fix(grid(shell, 64, 6, "dark")); tube([(0, .010, .03), (0, .045, .055), (0, .085, .075)], .009, "dark"); rbox((.05, .012, .06), "dark", T(0, .088, .08), .005)

# ------------------------------------------------------------------ join, unwrap, bake, save
objs = []
for n, L in PARTS.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in L: o.select_set(True)
    bpy.context.view_layer.objects.active = L[0]; bpy.ops.object.join(); o = bpy.context.view_layer.objects.active; o.name = n; objs.append(o); me = o.data
    uv = me.uv_layers.new(name="UVMap"); co = np.array([v.co[:] for v in me.vertices])
    for f in me.polygons:  # box projection, 1 unit = 1 m
        a = max(range(3), key=lambda i: abs(f.normal[i])); q = [i for i in range(3) if i != a]
        for li in f.loop_indices: c = co[me.loops[li].vertex_index]; uv.data[li].uv = (c[q[0]], c[q[1]])
    me.color_attributes.new("AO", "BYTE_COLOR", "CORNER"); me.color_attributes.active_color = me.color_attributes["AO"]
# assembled as in the car while the light is baked
PLACE = {"Dash": [T(0, 0, 0)], "Shelf": [T(0, -.003, .215) @ Matrix.Diagonal((1, 1, .3, 1))], "Wheel": [T(.36, -.05, -.13, .38)], "Column": [T(.36, -.05, -.13, .38)], "Door": [T(.735, 0, 0)], "Seat": [T(.37, -.80, -.55)], "Console": [T(0, -.66, -.30)], "Visor": [T(.36, .42, -.20, .25)], "Mirror": [T(0, .33, -.08)]}
G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); conv = lambda m: G2B @ m @ G2B.inverted()
for o in objs: o.matrix_world = conv(PLACE[o.name][0])
room = []  # rough walls of the cabin, only for the bake
for s, m in (((1.56, .02, 2.6), T(0, .47, -.7)), ((1.56, .02, 2.6), T(0, -.82, -.7)), ((.02, .55, 2.6), T(.78, -.36, -.7)), ((.02, .55, 2.6), T(-.78, -.36, -.7)), ((.5, .7, .14), T(-.37, -.35, -.98))): part("Room"); room.append(rbox(s, "mid", m, 0))
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.world = bpy.data.worlds.new("w"); sc.world.light_settings.distance = .45
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
for o in objs:  # lift the darkest corners a little and keep the metal clean
    c = o.data.color_attributes["AO"].data; a = np.empty(len(c) * 4, "f4"); c.foreach_get("color", a); a = a.reshape(-1, 4); k = .10 + .90 * np.clip(a[:, 0], 0, 1) ** .9; a[:, :3] = k[:, None]; a[:, 3] = 1; c.foreach_set("color", a.ravel())
if PREVIEW:
    sc.world.use_nodes = True; sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.75, .85, 1, 1); sc.world.node_tree.nodes["Background"].inputs[1].default_value = 1.6
    li = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); li.data.energy = 3; li.rotation_euler = (.7, .3, 0); sc.collection.objects.link(li); cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.angle = math.radians(88); cam.data.clip_start = .02
    room[0].hide_render = True; e, to = B((.36, .265, -.60)), B((.20, -.06, .1)); cam.location = e; cam.rotation_euler = (to - e).to_track_quat("-Z", "Y").to_euler(); sc.render.resolution_x, sc.render.resolution_y = 1280, 720; sc.cycles.samples = 40; sc.cycles.use_denoising = False; sc.render.filepath = PREVIEW; bpy.ops.render.render(write_still=True)
for o in room: bpy.data.objects.remove(o)
for o in objs: o.matrix_world = Matrix.Identity(4)
bpy.ops.object.select_all(action="DESELECT")
for o in objs: o.select_set(True)
bpy.ops.export_scene.gltf(filepath=f"{OUT}/cabin_{STYLE}.glb", use_selection=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_apply=False)
print("KM", STYLE, {o.name: len(o.data.polygons) for o in objs})
