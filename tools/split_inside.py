"""Puts what a car model has inside its cabin (seats, dashboard, trim) into nodes of their own, called Inside, so that the game can
swap it for a finer cabin when the camera sits in the car: python -I split_inside.py <car.glb> [--dry] [--whole [--rim] [--cowl]] lowx top far back low screen edge

Works on the GLB itself: only new index lists are added, nothing else in the file changes. An island of triangles counts as inside when it lies
wholly within |x| < lowx, below top, between back and far, and is not glass. Dashboards are often welded to the doors, so in the space of the dashboard
(below the foot of the windscreen: height low, distance screen) and right under the front of the roof (distance edge) single triangles are taken too.
--whole: the model has a complete cabin of its own (build_full.py): its headliner, pillars and upper door frames stay, only seats and dashboard go.
--rim: the black rim printed on the windscreen goes too, and the feet of the pillars that reach over the dashboard.
--cowl: also cuts what of the black cowl in front of the windscreen would poke through the finer dashboard.
"""
import sys, json, struct, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P = next(a for a in sys.argv[1:] if a.endswith(".glb")); dry = "--dry" in sys.argv; whole = "--whole" in sys.argv; rim = "--rim" in sys.argv; cowl = "--cowl" in sys.argv; X, TOP, FAR, BACK, LOW, SCREEN, EDGE = [float(v) for v in sys.argv[-7:]]; SEAT = min(.42, LOW - .55)
raw = open(P, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n]); BIN = bytearray(raw[28 + n:28 + n + struct.unpack("<I", raw[20 + n:24 + n])[0]])
OUTER = ("Wiper", "Frit", "Seal", "Gap", "Steel", "Damper", "Caliper", "Spring", "Engine", "Exhaust", "Chassis", "Tube", "Rope", "Mirror_Case") # never part of a cabin, or wanted from the seat too
CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
def read(i):
    a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = np.dtype(CT[a["componentType"]]); o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0) or t.itemsize * k
    return np.lib.stride_tricks.as_strided(np.frombuffer(BIN, t, count=(a["count"] - 1) * st // t.itemsize + k, offset=o), (a["count"], k), (st, t.itemsize)).copy()
def mat(nd):
    if "matrix" in nd: return np.array(nd["matrix"], float).reshape(4, 4).T
    m = np.eye(4); x, y, z, w = nd.get("rotation", [0, 0, 0, 1]); m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(nd.get("scale", [1, 1, 1])); m[:3, 3] = nd.get("translation", [0, 0, 0]); return m
def put(ix):
    while len(BIN) % 4: BIN.append(0)
    o = len(BIN); b = ix.astype("<u4").tobytes(); BIN.extend(b); J["bufferViews"].append({"buffer": 0, "byteOffset": o, "byteLength": len(b), "target": 34963}); J["accessors"].append({"bufferView": len(J["bufferViews"]) - 1, "componentType": 5125, "count": int(ix.size), "type": "SCALAR"}); return len(J["accessors"]) - 1
if any(q.get("name", "").startswith("Inside") for q in J["nodes"]): print("KM already split", P); sys.exit()
total = moved = 0
def walk(i, M):
    global total, moved
    nd = J["nodes"][i]; W = M @ mat(nd)
    for c in list(nd.get("children", [])): walk(c, W)
    if "mesh" not in nd or "heel" in nd.get("name", "") or "teering" in nd.get("name", ""): return
    extra = []
    for p in J["meshes"][nd["mesh"]]["primitives"]:
        if p.get("mode", 4) != 4 or "indices" not in p: continue
        name = J["materials"][p["material"]].get("name", "") if "material" in p else ""; v = read(p["attributes"]["POSITION"]); ix = read(p["indices"]).ravel().astype(int); total += ix.size // 3
        skin = cowl and name.startswith("Paint")
        if not skin and not name.startswith("In_") and ("lass" in name or "ens" in name or name.startswith("Paint") or any(w in name for w in OUTER)): continue
        w = v @ W[:3, :3].T + W[:3, 3]; _, key = np.unique(np.round(w, 4), axis=0, return_inverse=True); key = key.ravel(); t = key[ix].reshape(-1, 3); m = key.max() + 1
        _, lab = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (m, m)), False); tl = lab[t[:, 0]]; k = lab.max() + 1
        lo = np.full((k, 3), 1e9); hi = -lo; np.minimum.at(lo, lab[key], w); np.maximum.at(hi, lab[key], w)
        ins = (lo[:, 0] > -X) & (hi[:, 0] < X) & (hi[:, 1] < TOP) & (lo[:, 1] > .25) & (hi[:, 2] < FAR) & (lo[:, 2] > BACK); f = ins[tl]
        c = w[ix].reshape(-1, 3, 3); mid = c.mean(1); wide = np.abs(c[:, :, 0]).max(1); small = (c.max(1) - c.min(1)).max(1) < .75
        f |= small & (wide < .72) & (mid[:, 1] > .45) & (mid[:, 1] < LOW + .06) & (mid[:, 2] > SCREEN - 1.15) & (mid[:, 2] < SCREEN)
        f |= small & (wide < .62) & (mid[:, 1] > TOP - .34) & (mid[:, 1] < TOP - .075) & (mid[:, 2] > EDGE - .6) & (mid[:, 2] < EDGE + .06)
        flat = np.ptp(c[:, :, 1], 1) < .12 # old floors at the height of the cushions, old seats
        f |= flat & (wide < .82) & (mid[:, 1] > SEAT) & (mid[:, 1] < LOW - .04) & (mid[:, 2] > SCREEN - 2.2) & (mid[:, 2] < SCREEN)
        f |= small & (wide < .66) & (mid[:, 1] > SEAT) & (mid[:, 1] < TOP - .20) & (mid[:, 2] > SCREEN - 2.0) & (mid[:, 2] < SCREEN - .9)
        if name.startswith("In_"): f[:] = True # the builder knows that this is cabin
        if whole: # small pieces stay or go in one piece, only large ones are cut
            e = hi - lo; o = (hi + lo) / 2; one = e.max(1) < 1.0; stay = (o[:, 1] > LOW + .05) & ((o[:, 1] > TOP - .16) | (np.abs(o[:, 0]) > .55) | (o[:, 2] < EDGE - 1.25)) & ~((np.abs(o[:, 0]) < .25) & (e[:, 0] < .5) & (o[:, 2] > EDGE - .45))
            visor = one & ((np.abs(o[:, 0]) > .1) & (np.abs(o[:, 0]) < .55) & (e[:, 0] > .2) & (e[:, 0] < .6) & (e[:, 1] < .09) & (o[:, 2] > EDGE - .35) & (o[:, 1] < TOP - .03)); stay &= ~visor; f |= visor[tl] # folded sun visors: the finer cabin has its own
            ledge = (e.max(1) < 1.4) & (np.abs(o[:, 0]) < .7) & (lo[:, 1] > LOW - .2) & (hi[:, 1] < LOW + .06) & (lo[:, 2] > SCREEN - .2) & (hi[:, 2] < SCREEN + .24); f |= ledge[tl] # strips under the windscreen
            frit = rim & (e[:, 0] > 1.2) & (lo[:, 1] > LOW - .06) & (hi[:, 1] < TOP + .02) & (lo[:, 2] > EDGE - .12) & (hi[:, 2] < SCREEN + .08); stay &= ~frit; f |= frit[tl] # black rim on the glass: the game would line it like the roof
            f = np.where(one[tl], f & ~stay[tl], f & ~(~frit[tl] & (mid[:, 1] > LOW + .05) & ((mid[:, 1] > TOP - .13) | (np.abs(mid[:, 0]) > np.where(rim & (mid[:, 1] < LOW + .25) & (mid[:, 2] > SCREEN - .4), .70, .58)) | (mid[:, 2] < EDGE - 1.25))))
        if cowl: f |= (wide < .75) & (mid[:, 1] > LOW - .2) & (mid[:, 1] < LOW + .04) & (mid[:, 2] > SCREEN - .2) & (mid[:, 2] < SCREEN + .24)
        if skin: f = (wide < .70) & (mid[:, 1] > LOW - .1) & (mid[:, 1] < LOW + .06) & (mid[:, 2] < SCREEN - .08) & (mid[:, 2] > SCREEN - .35) # scraps of the shell under the glass
        if not f.any(): continue
        moved += int(f.sum()); print("KM   ", nd.get("name"), name, int(f.sum()), "of", len(f)); tri = ix.reshape(-1, 3)
        if dry: continue
        q = dict(p); q["indices"] = put(tri[f].ravel()); extra.append(q)
        if f.all(): p["gone"] = True
        else: p["indices"] = put(tri[~f].ravel())
    if extra:
        me = J["meshes"][nd["mesh"]]; me["primitives"] = [p for p in me["primitives"] if not p.pop("gone", False)]; J["meshes"].append({"name": "Inside%d" % len(J["meshes"]), "primitives": extra}); J["nodes"].append({"name": "Inside%d" % len(J["nodes"]), "mesh": len(J["meshes"]) - 1})
        if me["primitives"]: nd.setdefault("children", []).append(len(J["nodes"]) - 1)
        else: J["nodes"][-1]["name"] = "Inside_" + nd.get("name", ""); nd["mesh"] = len(J["meshes"]) - 1; nd["name"] = "Inside_" + nd.get("name", ""); J["nodes"].pop()
for r in J["scenes"][J.get("scene", 0)]["nodes"]: walk(r, np.eye(4))
print("KM", P.split("/")[-1], "inside", moved, "of", total)
if not dry and moved:
    while len(BIN) % 4: BIN.append(0)
    J["buffers"][0]["byteLength"] = len(BIN); j = json.dumps(J, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4); open(P, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(BIN)) + struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(BIN), b"BIN\0") + bytes(BIN))
