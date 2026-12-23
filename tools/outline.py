"""Measures the outline of every car seen from above, for the shape it collides with: python -I tools/outline.py assets/cars/*.glb
Prints OUTLINE for scripts/vehicle.gd: half width, front end, rear end, half width at the front and at the rear end, how far back the corners reach."""
import sys, json, struct, numpy as np
CT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}; SPORT = ("porsche", "mustang", "cobra", "challenger", "huracan", "ferrari", "m4")
def mat(nd):
    if "matrix" in nd: return np.array(nd["matrix"], float).reshape(4, 4).T
    m = np.eye(4); x, y, z, w = nd.get("rotation", [0, 0, 0, 1]); m[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(nd.get("scale", [1, 1, 1])); m[:3, 3] = nd.get("translation", [0, 0, 0]); return m
for P in sys.argv[1:]:
    raw = open(P, "rb").read(); n = struct.unpack("<I", raw[12:16])[0]; J = json.loads(raw[20:20 + n]); B = raw[28 + n:]; N = J["nodes"]; pts = []
    def read(i):
        a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; k = {"SCALAR": 1, "VEC3": 3}[a["type"]]; t = np.dtype(CT[a["componentType"]]); st = v.get("byteStride", 0) or t.itemsize * k
        return np.lib.stride_tricks.as_strided(np.frombuffer(B, t, count=(a["count"] - 1) * st // t.itemsize + k, offset=v.get("byteOffset", 0) + a.get("byteOffset", 0)), (a["count"], k), (st, t.itemsize)).copy()
    def walk(i, M):
        nd = N[i]; W = M @ mat(nd)
        if nd.get("name", "").startswith(("Wheel_", "Brake_")): return
        if "mesh" in nd:
            for p in J["meshes"][nd["mesh"]]["primitives"]: v = read(p["attributes"]["POSITION"])[read(p["indices"]).ravel().astype(int)]; pts.append((v @ W[:3, :3].T + W[:3, 3]).reshape(-1, 3, 3))
        for c in nd.get("children", []): walk(c, W)
    for r in J["scenes"][J.get("scene", 0)]["nodes"]: walk(r, np.eye(4))
    k = P.split("/")[-1][:-4]; lo, hi = (.35, .72) if k in SPORT else (.55, .98); t = np.concatenate(pts); t = t[(t[:, :, 1].max(1) > lo) & (t[:, :, 1].min(1) < hi)]; v = t.mean(1); v = np.concatenate([v, t[:, 0], t[:, 1], t[:, 2]]); v = v[(v[:, 1] > lo) & (v[:, 1] < hi)]
    x = np.abs(v[:, 0]); z = v[:, 2]; f, b = z.max(), z.min(); hw = x[(z < f - .6) & (z > b + .6)].max(); nf = x[z > f - .10].max(); nb = x[z < b + .10].max()
    cf = f - z[x > hw - .06].max(); cb = z[x > hw - .06].min() - b
    print('KM "%s": [%.2f, %.2f, %.2f, %.2f, %.2f, %.2f, %.2f],' % (k, hw, f, b, min(nf, hw - .08), min(nb, hw - .08), np.clip(cf, .08, .6), np.clip(cb, .08, .7)))
