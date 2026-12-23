"""Makes the wheels of a car model run true: python -I true_wheels.py <car.glb> [--dry]

Three faults of downloaded models, all of them only seen once the wheel turns:
 1. the front wheels were modelled with the steering turned, so they tumble: they are set straight about the upright axis;
 2. scraps of the body or the suspension hang on a wheel and fly round with it: they go to the body;
 3. tyres or rims were left in the body and stand still: they go to their wheel.
Works on the GLB itself: only new index lists and nodes are added. Safe to run twice."""
import sys, json, struct, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P = next(a for a in sys.argv[1:] if a.endswith(".glb")); dry = "--dry" in sys.argv
raw = open(P, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n]); BIN = bytearray(raw[28 + n:28 + n + struct.unpack("<I", raw[20 + n:24 + n])[0]])
CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; N = J["nodes"]
def read(i):
    a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = np.dtype(CT[a["componentType"]]); o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0) or t.itemsize * k
    return np.lib.stride_tricks.as_strided(np.frombuffer(BIN, t, count=(a["count"] - 1) * st // t.itemsize + k, offset=o), (a["count"], k), (st, t.itemsize)).copy()
def mat(nd):
    if "matrix" in nd: return np.array(nd["matrix"], float).reshape(4, 4).T
    m = np.eye(4); x, y, z, w = nd.get("rotation", [0, 0, 0, 1]); m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(nd.get("scale", [1, 1, 1])); m[:3, 3] = nd.get("translation", [0, 0, 0]); return m
def put(ix):
    while len(BIN) % 4: BIN.append(0)
    o = len(BIN); b = ix.astype("<u4").tobytes(); BIN.extend(b); J["bufferViews"].append({"buffer": 0, "byteOffset": o, "byteLength": len(b), "target": 34963}); J["accessors"].append({"bufferView": len(J["bufferViews"]) - 1, "componentType": 5125, "count": int(ix.size), "type": "SCALAR"}); return len(J["accessors"]) - 1
def child(parent, prims, M, name): J["meshes"].append({"name": name, "primitives": prims}); N.append({"name": name, "mesh": len(J["meshes"]) - 1, "matrix": M.T.ravel().tolist()}); N[parent].setdefault("children", []).append(len(N) - 1)

world, owner = {}, {}
def walk(i, M, top):
    world[i] = W = M @ mat(N[i]); nm = N[i].get("name", ""); top = i if nm.startswith("Wheel_") and top is None else top; owner[i] = top
    for c in N[i].get("children", []): walk(c, W, top)
for r in J["scenes"][J.get("scene", 0)]["nodes"]: walk(r, np.eye(4), None)
hubs = {N[i]["name"][:8]: i for i in world if owner[i] == i}; body = next(i for i in world if N[i].get("name") == "Body"); nodes = [i for i in world if "mesh" in N[i]]; changed = False
def pieces(i, frame):
    """Every loose piece of the meshes of a node: (primitive, triangles, which triangles, corners of the box, middle) in the given frame."""
    M = np.linalg.inv(frame) @ world[i]
    for p in J["meshes"][N[i]["mesh"]]["primitives"]:
        v = read(p["attributes"]["POSITION"]); ix = read(p["indices"]).ravel().astype(int); w = v @ M[:3, :3].T + M[:3, 3]
        if not len(ix): continue
        _, key = np.unique(np.round(w, 4), axis=0, return_inverse=True); t = key.ravel()[ix].reshape(-1, 3); m = t.max() + 1; _, lab = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (m, m)), False); tl = lab[t[:, 0]]; k = lab.max() + 1
        lo = np.full((k, 3), 1e9); hi = -lo; c = w[ix]; np.minimum.at(lo, np.repeat(tl, 3), c); np.maximum.at(hi, np.repeat(tl, 3), c); yield p, ix.reshape(-1, 3), tl, lo, hi, w
def move(i, pick, to, frame, name):
    """Takes the picked pieces out of a node and hangs them on another one, where they are."""
    global changed
    new = []
    for p, tri, tl, lo, hi, w in list(pieces(i, frame)):
        f = (pick(p, tl, lo, hi) & (np.ptp(np.stack([lo, hi]), 0).max(1) > 1e-6))[tl]
        if not f.any(): continue
        print("KM   ", name, J["materials"][p["material"]].get("name", "")[:30], int(f.sum()), "triangles"); new.append({**p, "indices": put(tri[f].ravel())}); p["indices"] = put(tri[~f].ravel()) if (~f).any() else put(np.zeros(3, int))
    if new: changed = True; child(to, new, np.linalg.inv(world[to]) @ world[i], name)

R = {}
for h, i in hubs.items(): # the tyre is the widest ring of the wheel; the game rolls it at the height of the hub
    R[h] = world[i][1, 3]
def marks(p, tl, lo, hi): # what a piece looks like, whatever wheel it is on
    o = (lo + hi)[:, 1:] / 2; m = J["materials"][p["material"]].get("name", ""); c = np.bincount(tl, minlength=len(lo)); return [(m, int(a), round(float(b), 2)) for a, b in zip(c, np.hypot(*o.T))]
seen = {} # pieces found on every wheel belong to the wheel
for h, i in hubs.items():
    for k in {k for j in nodes if owner[j] == i for p, tri, tl, lo, hi, w in pieces(j, world[i]) for k in marks(p, tl, lo, hi)}: seen[k] = seen.get(k, 0) + 1
for h, i in hubs.items():
    ring = lambda lo, hi: (np.abs((lo + hi)[:, 1:] / 2).max(1) < .03) & (np.abs((lo + hi)[:, 0] / 2) < .25) & (np.abs((hi - lo)[:, 1] - (hi - lo)[:, 2]) < .04) & ((hi - lo)[:, 1] > .16) & ((hi - lo)[:, 0] < .45)
    F = np.eye(4); F[:3, 3] = world[i][:3, 3]
    for j in nodes:
        nm = N[j].get("name", "")
        if owner[j] is None and not nm.startswith(("Brake_", "Steering")): move(j, lambda p, tl, lo, hi: ring(lo, hi), i, F, "Tyre_" + h[6:])
    def scrap(p, tl, lo, hi): # tread blocks, bolts and letters stand all round the wheel, a scrap stands on one side
        if J["materials"][p["material"]].get("name", "").startswith(("Tyre", "Tread")): return np.zeros(len(lo), bool)
        o = (lo + hi)[:, 1:] / 2; r = np.hypot(*o.T); far = r > R[h] * .75; even = far.sum() > 3 and np.linalg.norm((o[far] / r[far, None]).mean(0)) < .3
        return (r > R[h] * .97 if even else far) & np.array([seen.get(k, 0) < 4 for k in marks(p, tl, lo, hi)], bool)
    for j in nodes:
        if owner[j] == i: move(j, scrap, body, world[i], "Off_" + h[6:])
turn = {}
for h, i in hubs.items():
    if h[6] != "F": continue
    pts = np.concatenate([w[np.unique(tri)] for j in nodes if owner[j] == i for p, tri, tl, lo, hi, w in pieces(j, world[i])]); r = np.linalg.norm(pts, axis=1); ring = pts[r > np.quantile(r, .5)]
    def wide(a): c, s = np.cos(a), np.sin(a); x = ring[:, 0] * c - ring[:, 2] * s; return x.max() - x.min()
    A = np.radians(np.arange(-40, 40.01, .1)); W = np.array([wide(a) for a in A]); a = A[W.argmin()]
    if W.min() < wide(0) - .02: turn[h] = a; print("KM   ", h, "was steered by %.1f degrees, width %.3f -> %.3f m" % (np.degrees(a), wide(0), W.min()))
if turn:
    changed = True; X = np.mean([abs(world[hubs[h]][0, 3]) for h in turn]); Z = np.mean([world[hubs[h]][2, 3] for h in turn])
    for h, a in turn.items():
        i = hubs[h]; c, s = np.cos(a), np.sin(a); M = np.eye(4); M[0, 0], M[0, 2], M[2, 0], M[2, 2] = c, -s, s, c; nd = N[i]
        N.append({"name": "Straight_" + h[6:], "matrix": M.T.ravel().tolist(), **({"mesh": nd.pop("mesh")} if "mesh" in nd else {}), **({"children": nd.pop("children")} if nd.get("children") else {})}); nd["children"] = [len(N) - 1]; nd["translation"] = [float(np.copysign(X, nd["translation"][0])), nd["translation"][1], float(Z)]
print("KM", P.split("/")[-1], "changed" if changed else "true already")
if changed and not dry:
    while len(BIN) % 4: BIN.append(0)
    J["buffers"][0]["byteLength"] = len(BIN); j = json.dumps(J, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); open(P, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(BIN)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(BIN), b"BIN\0") + bytes(BIN))
