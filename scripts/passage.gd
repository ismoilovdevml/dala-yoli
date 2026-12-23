class_name Passage extends Node3D
## A crossing from one map to another: a road that leaves the coast and runs out over the sea on a cable-stayed bridge,
## or dives under it through a tunnel of glass. The far end lies in fog; there the next map takes over.

const STEP := 2.0            # metres between two samples of the centre line
const HALF_W := 4.6          # half the deck
const R := 5.4               # radius of the glass, its centre CY above the deck
const CY := 1.2
const DEEP := -15.0          # the deck of the tunnel on its way across
## The maps form a ring, so that each has one bridge and one tunnel. at: a point of a road on the coast, head: degrees out to sea.
const ROUTES := {
	world = [["bridge", "isles", Vector2(877, -1492), 110.0], ["tunnel", "america", Vector2(-146, -1499), 110.0]],
	isles = [["bridge", "world", Vector2(906, 1692), 60.0], ["tunnel", "tropics", Vector2(190, -1620), 130.0]],
	tropics = [["bridge", "america", Vector2(1125, 1461), -20.0], ["tunnel", "isles", Vector2(1336, 1058), 20.0]],
	america = [["bridge", "tropics", Vector2(-1609, -1636), -140.0], ["tunnel", "world", Vector2(-1674, 1015), -30.0]],
}
static var via := ""         # the kind of crossing the car is on while the next map loads

var world: World
var weather: Weather
var kind := "bridge"
var to := ""
var pts := PackedVector3Array() # centre line of the deck
var dirs := PackedVector3Array()
var length := 0.0
var mouth := 0               # tunnel: the first sample under glass
var cells := {}
var glow: Array[ShaderMaterial] = []
var lamps := PackedVector3Array()
var pool: Array[OmniLight3D] = []
var sea_life := Node3D.new()
var ceiling: MeshInstance3D
var whale: Node3D
var whale_s := 0.0
var clock := 0.0
var fog_mat: ShaderMaterial
var tube: Array[Vector4] = []

func bridge() -> bool: return kind == "bridge"

# ------------------------------------------------------------------ the line
## Centre line in plan: leaves along the road, turns out to sea and then swings a little, like a road drawn by hand.
static func line(at: Vector2, road: Vector2, head: float, most: float) -> PackedVector2Array:
	var d := Vector2(sin(deg_to_rad(head)), cos(deg_to_rad(head))); var f := road if road.dot(d) >= 0 else -road; var n := d.orthogonal(); var out := PackedVector2Array()
	var a := at + f * 34.0; var b := at + d * 48.0; var c := at + d * 95.0; var raw := PackedVector2Array()
	for i in 60: raw.append(at.bezier_interpolate(a, b, c, i / 60.0))
	var s := 0.0
	while s < most: raw.append(c + d * s + n * 15.0 * (1.0 - cos(s * TAU / 420.0)) * .5); s += 2.0
	out.append(raw[0]); var left := STEP # even steps
	for i in range(1, raw.size()):
		var p := raw[i - 1]; var l := p.distance_to(raw[i])
		while l >= left: p = p.move_toward(raw[i], left); out.append(p); l -= left; left = STEP
		left -= l
	return out

static func road_at(w: World, at: Vector2) -> Array:
	var best := 1e9; var q := at; var f := Vector2.RIGHT
	for L: Array in w.info.trails:
		for i in range(1, L.size() - 1):
			var p := Vector2(L[i][0], L[i][1]); var e := p.distance_to(at)
			if e < best: best = e; q = p; f = Vector2(L[i + 1][0] - L[i - 1][0], L[i + 1][1] - L[i - 1][1]).normalized()
	return [q, f]

## How far the line can run before it meets the edge of the map or land on the other side, m.
static func reach(w: World, l: PackedVector2Array, most: float) -> float:
	var wet := false; var s := 0.0
	for i in l.size():
		var p := l[i]; if maxf(absf(p.x), absf(p.y)) > 2025.0 or i * STEP > most: break
		var h := w.height(p.x, p.y)
		if h < -4.0: wet = true
		elif wet and h > -2.0: break
		s = i * STEP
	return s

func plan() -> void:
	var r: Array = ROUTES[World.place].filter(func(q: Array) -> bool: return q[0] == kind)[0]; to = r[1]; var road := road_at(world, r[2])
	var l := line(road[0], road[1], r[3], 700.0); length = reach(world, l, 640.0); var n := int(length / STEP) + 1; length = (n - 1) * STEP
	var g := PackedFloat32Array(); var y := PackedFloat32Array(); var y0 := world.height(l[0].x, l[0].y); var top := maxf(24.0, y0 + 4.0)
	for i in n:
		var d := (l[mini(i + 1, n - 1)] - l[maxi(i - 1, 0)]).normalized().orthogonal(); var h := -1e9
		for k in 7: var q := l[i] + d * (k - 3) * 1.8; h = maxf(h, world.height(q.x, q.y))
		g.append(h + .22); var s := i * STEP
		var want := lerpf(y0, top, World.ss(10, maxf((top - y0) * 26.0, 60.0), s)) if bridge() else lerpf(y0, DEEP, World.ss(16, 16 + (y0 - DEEP) * 19.0, s)); y.append(maxf(want, g[i]))
	for i in range(1, n): y[i] = maxf(y[i], y[i - 1] - .09 * STEP)
	for i in range(n - 2, -1, -1): y[i] = maxf(y[i], y[i + 1] - .09 * STEP)
	for turn in 4:
		var o := y.duplicate()
		for i in n:
			var m := 0.0
			for k in range(-6, 7): m += o[clampi(i + k, 0, n - 1)]
			y[i] = maxf(m / 13.0, g[i])
	var step := y[0] - y0 - .05 # starts level with the road; where the coast falls away at once it carries on at its own height instead of following the ground down
	for i in n: pts.append(Vector3(l[i].x, maxf(y[i] - step * (1.0 - World.ss(2, 26, i * STEP)), world.height(l[i].x, l[i].y) + .05), l[i].y))
	for i in n:
		dirs.append((pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()); var c := Vector2i(floori(pts[i].x / 8), floori(pts[i].z / 8))
		for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: var key := c + Vector2i(dx, dz); if not cells.has(key): cells[key] = i
	mouth = n
	if not bridge(): for i in n: if pts[i].y < 2.6 and i > 14: mouth = i; break
	_bounds()

var lo := Vector2.ZERO
var hi := Vector2.ZERO
func _bounds() -> void:
	lo = Vector2(1e9, 1e9); hi = -lo
	for p in pts: lo = lo.min(Vector2(p.x, p.z)); hi = hi.max(Vector2(p.x, p.z))
	lo -= Vector2(12, 12); hi += Vector2(12, 12)

## Where a point is on the crossing: x metres along it, y metres above the deck, z metres to its left. INF when it is not on it.
func where(p: Vector3) -> Vector3:
	if p.x < lo.x or p.z < lo.y or p.x > hi.x or p.z > hi.y: return Vector3.INF
	var c: int = cells.get(Vector2i(floori(p.x / 8), floori(p.z / 8)), -1); if c < 0: return Vector3.INF
	var best := 1e9; var i := c
	for k in range(maxi(c - 10, 0), mini(c + 22, pts.size())): var d := Vector2(pts[k].x - p.x, pts[k].z - p.z).length_squared(); if d < best: best = d; i = k
	var f := Vector2(dirs[i].x, dirs[i].z).normalized(); var o := Vector2(p.x - pts[i].x, p.z - pts[i].z); var u := o.dot(f); var side := o.dot(Vector2(f.y, -f.x))
	if (i == 0 and u < -1.0) or (i == pts.size() - 1 and u > 2.0) or absf(side) > R + 1.0: return Vector3.INF
	return Vector3(i * STEP + u, p.y - pts[i].y - u * dirs[i].y, side)

func at(s: float) -> Vector3: var k := clampf(s / STEP, 0, pts.size() - 1.001); return pts[int(k)].lerp(pts[int(k) + 1], k - int(k))
func top(s: float) -> float: return at(s).y # height of the road surface
func dir(s: float) -> Vector3: return dirs[clampi(roundi(s / STEP), 0, dirs.size() - 1)]
func frame(i: int) -> Transform3D: var f := dirs[clampi(i, 0, dirs.size() - 1)]; var x := Vector3.UP.cross(f).normalized(); return Transform3D(Basis(x, f.cross(x), f), pts[clampi(i, 0, pts.size() - 1)])
func upright(i: int) -> Transform3D: var f := dirs[i]; f.y = 0; f = f.normalized(); return Transform3D(Basis(Vector3.UP.cross(f), Vector3.UP, f), pts[i])

func on_deck(q: Vector3) -> bool: return q != Vector3.INF and absf(q.z) < R and q.x > 3.0 and absf(q.y) < .4
func in_tube(q: Vector3) -> bool: return not bridge() and q != Vector3.INF and q.x > mouth * STEP - 3.0 and absf(q.z) < R + .2 and q.y > -1.6 and q.y < R + CY + .4

# ------------------------------------------------------------------ building
func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; return m
func _stains() -> Texture2D:
	var a := FastNoiseLite.new(); a.frequency = .012; a.fractal_octaves = 5; var i := Image.create_empty(256, 256, false, Image.FORMAT_RGB8); var fine := FastNoiseLite.new(); fine.frequency = .22
	for y in 256: for x in 256: var u := minf(minf(x, 255 - x), minf(y, 255 - y)) / 40.0; var v := .80 + clampf(u, 0, 1) * a.get_noise_2d(x, y * .45) * .42 + fine.get_noise_2d(x, y) * .10 - (.16 if y % 128 < 1 or x % 256 < 1 else 0.0); i.set_pixel(x, y, Color(v, v * .985, v * .96))
	i.generate_mipmaps(); return ImageTexture.create_from_image(i)
func _new() -> SurfaceTool: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st

func _put(st: SurfaceTool, m: Material, shadow := true, far := 0.0) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = st.commit(); o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.visibility_range_end = far
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o

func _many(mesh: Mesh, t: Array[Transform3D], m: Material, far := 0.0, shadow := true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = t.size()
	for i in t.size(): mm.set_instance_transform(i, t[i])
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.visibility_range_end = far
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o

## Pulls an outline (x left, y up) along the line from sample a to b. Each edge is flat across and smooth along; its outside is on the right of its direction.
func _sweep(st: SurfaceTool, p: PackedVector2Array, a: int, b: int) -> void:
	for e in p.size() - 1:
		var q := p[e + 1] - p[e]; var nn := Vector2(q.y, -q.x).normalized(); var prev := []
		for i in range(a, b + 1):
			var t := frame(i); var now := [t * Vector3(p[e].x, p[e].y, 0), t * Vector3(p[e + 1].x, p[e + 1].y, 0), (t.basis * Vector3(nn.x, nn.y, 0)).normalized(), i * STEP]
			if i > a:
				var c := []; for v: Array in [[prev, 0], [now, 0], [now, 1], [prev, 1]]: c.append([v[0][v[1]], v[0][2], Vector2(p[e + v[1]].x, v[0][3])])
				_tri(st, c[0], c[1], c[2]); _tri(st, c[0], c[2], c[3])
			prev = now

## Adds a triangle whose front is the side its normals point to. Each corner: [place, normal, uv].
func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
	var turned: bool = ((c[0] - a[0]) as Vector3).cross(b[0] - a[0]).dot(a[1]) < 0
	for v: Array in ([a, c, b] if turned else [a, b, c]): st.set_normal(v[1]); st.set_uv(v[2]); st.add_vertex(v[0])

func _box(o: Transform3D, size: Vector3, body: StaticBody3D) -> void: var s := BoxShape3D.new(); s.size = size; var c := CollisionShape3D.new(); c.shape = s; c.transform = o; body.add_child(c)

func build() -> void:
	plan(); _clear(); var n := pts.size() - 1; var w := HALF_W; var body := StaticBody3D.new(); add_child(body)
	# the road itself; its first metres lie on the ground like any other road
	var st := _new(); var faces := PackedVector3Array(); var row := []; var cols: Array[float] = [-5.2, -3.4, -1.7, 0.0, 1.7, 3.4, 5.2]
	for i in n + 1:
		var t := frame(i); var now := []; var k := World.ss(2, 24, i * STEP)
		for x in cols: var q := t * Vector3(x * lerpf(.66, 1.0, k), 0, 0); q.y = lerpf(world.height(q.x, q.z) + .06, q.y, k); now.append(q)
		if i > 0:
			for c in cols.size() - 1:
				var o := []; for v: Array in [[row, c, i - 1], [now, c, i], [now, c + 1, i], [row, c + 1, i - 1]]: o.append([v[0][v[1]], t.basis.y, Vector2(cols[v[1]], v[2] * STEP)])
				_tri(st, o[0], o[1], o[2]); _tri(st, o[0], o[2], o[3])
				if i > 6: faces.append_array([row[c], now[c], now[c + 1], row[c], now[c + 1], row[c + 1]])
		row = now
	var dm := world.mat("deck", {alb = world.alb, nra = world.nra, glass = not bridge()}); _put(st, dm).custom_aabb = AABB()
	var shape := ConcavePolygonShape3D.new(); shape.backface_collision = true; shape.set_faces(faces); var cs := CollisionShape3D.new(); cs.shape = shape; body.add_child(cs)
	var first := 13; var open := mini(mouth, n)
	for i in range(first, n, 3): # walls along the kerbs keep the car on the road and its nose out of the rails; higher than the rails, so that a tall car does not roll over them
		var t := Transform3D(Basis.looking_at(-(pts[mini(i + 3, n)] - pts[i]).normalized()), (pts[i] + pts[mini(i + 3, n)]) * .5)
		for e: float in [-1.0, 1.0]: _box(t * Transform3D(Basis(), Vector3(e * (w - .15), 1.6, 0)), Vector3(.5, 3.4, STEP * 3 + .4), body)
	var stone := _mat(Color(.60, .59, .56), .85); stone.albedo_texture = _stains(); stone.uv1_triplanar = true; stone.uv1_world_triplanar = true; stone.uv1_scale = Vector3.ONE * .16; var steel := _mat(Color(.80, .82, .84), .38, .35); var paint := _mat(Color(.62, .115, .055) if "america" in [World.place, to] else Color(.86, .87, .88), .42)
	# girder under the open road and the kerbs that carry the rails
	st = _new(); _sweep(st, PackedVector2Array([Vector2(-5.2, .0), Vector2(-5.2, -.55), Vector2(-2.6, -1.9), Vector2(2.6, -1.9), Vector2(5.2, -.55), Vector2(5.2, .0)]), first, open)
	for e: float in [-1.0, 1.0]: _sweep(st, PackedVector2Array([Vector2(e * w + .3, 0), Vector2(e * w + .3, .30), Vector2(e * w - .3, .30), Vector2(e * w - .3, 0)]), first, open)
	_put(st, stone); st = _new(); var posts: Array[Transform3D] = []
	for e: float in [-1.0, 1.0]:
		for h: float in [.62, .90, 1.18]: var x := e * w; _sweep(st, PackedVector2Array([Vector2(x + .04, h - .04), Vector2(x + .04, h + .04), Vector2(x - .04, h + .04), Vector2(x - .04, h - .04), Vector2(x + .04, h - .04)]), first, open)
		for i in range(first, open): posts.append(upright(i) * Transform3D(Basis(), Vector3(e * w, .74, 0)))
	_put(st, steel, true, 700); var pm := BoxMesh.new(); pm.size = Vector3(.07, .94, .10); _many(pm, posts, steel, 260)
	st = _new() # piers where the sea or the shore lies well below
	for i in range(first + 8, open - 6, 21):
		var foot := world.height(pts[i].x, pts[i].z); if pts[i].y - foot < 3.0 or _tower_near(i): continue
		var t := upright(i); Island.block(st, t, foot - pts[i].y - 2.0, -1.8, Vector2(2.1, 1.0), Vector2(1.7, .8)); Island.block(st, t, -2.5, -1.7, Vector2(1.9, .9), Vector2(3.2, 1.0))
	st.append_from(BoxMesh.new(), 0, Transform3D(Basis.from_scale(Vector3.ONE * .01), pts[0] - Vector3(0, 3, 0))); _put(st, stone)
	if bridge(): _stays(paint, steel); _bank()
	else: _glass(stone, steel); _under()
	_lights(steel)

func towers() -> Array[int]: var n := pts.size(); return [int(n * .36), int(n * .72)]
func _tower_near(i: int) -> bool: return bridge() and towers().any(func(t: int) -> bool: return absi(t - i) < 12)

## Two towers like tuning forks, a fan of cables from each.
func _stays(paint: Material, steel: Material) -> void:
	var st := _new(); var wires: Array[Transform3D] = []; var tall := 52.0
	for i in towers():
		var t := upright(i); var foot := minf(world.height(t.origin.x, t.origin.z), -3.0) - t.origin.y
		for e: float in [-1.0, 1.0]:
			var leg := func(y0: float, y1: float, x0: float, x1: float, a: float, b: float) -> void: var o := Transform3D(t.basis, t * Vector3(x0 * e, 0, 0)); Island.block(st, o, y0, y1, Vector2(a, a * 1.35), Vector2(b, b * 1.35), Vector2((x1 - x0) * e, 0))
			leg.call(foot - 2.0, -t.origin.y + 3.5, 7.2, 7.0, 2.6, 2.2); leg.call(-t.origin.y + 3.5, -2.0, 7.0, 6.6, 1.35, 1.25); leg.call(-2.0, 26.0, 6.6, 4.4, 1.25, 1.0); leg.call(26.0, tall, 4.4, 3.4, 1.0, .75)
			for side: float in [-1.0, 1.0]:
				for k in 10:
					var a := i + int(side * (9 + k * 5)); if a < 14 or a > pts.size() - 2: continue
					var p := frame(a) * Vector3(e * 4.95, .25, 0); var q := t * Vector3(e * lerpf(4.1, 3.5, k / 9.0), 29.0 + k * 2.3, 0); var d := q - p; var y := d.normalized(); var x := y.cross(Vector3.UP).normalized()
					wires.append(Transform3D(Basis(x * .075, d, x.cross(y) * .075), (p + q) * .5))
		Island.block(st, t, -3.4, -1.6, Vector2(6.8, 1.3), Vector2(6.8, 1.3)); Island.block(st, t, 24.8, 27.4, Vector2(4.9, .8), Vector2(4.9, .8)); Island.block(st, t, tall - 3.2, tall - 1.4, Vector2(3.8, .7), Vector2(3.8, .7))
	_put(st, paint); var c := CylinderMesh.new(); c.top_radius = 1; c.bottom_radius = 1; c.height = 1; c.radial_segments = 6; c.rings = 0; c.cap_top = false; c.cap_bottom = false; _many(c, wires, steel)

## Sea fog over the far end, so that nobody sees where the road stops.
func _bank() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 5; var t: Array[Transform3D] = []; var n := pts.size() - 1
	for i in 90: var u := frame(n); var s := r.randf_range(26, 60); t.append(Transform3D(Basis.from_scale(Vector3.ONE * s), u * Vector3(r.randf_range(-75, 75), r.randf_range(-24, 22), r.randf_range(-60, 60))))
	var q := QuadMesh.new(); q.size = Vector2.ONE * 2; fog_mat = world.mat("fogbank"); var o := _many(q, t, fog_mat, 0, false); o.custom_aabb = AABB(pts[n] - Vector3(170, 110, 170), Vector3(340, 260, 340))

func arc(k: int, n: int, r := R) -> Vector2: var a0 := -asin(CY / R); var a := lerpf(a0, PI - a0, float(k) / n); return Vector2(cos(a) * r, CY + sin(a) * r)

func _glass(stone: Material, steel: Material) -> void:
	var n := pts.size() - 1; var st := _new(); var prev := []
	for i in range(mouth, n + 1):
		var t := frame(i); var now := []
		for k in 25: var p := arc(k, 24); now.append([t * Vector3(p.x, p.y, 0), (t.basis * Vector3(p.x, p.y - CY, 0)).normalized(), Vector2(k / 24.0, i * STEP)])
		if i > mouth: for k in 24: _tri(st, prev[k], now[k + 1], now[k]); _tri(st, prev[k], prev[k + 1], now[k + 1])
		prev = now
	var g := _put(st, world.mat("glass"), false); g.material_override.render_priority = 2
	st = _new() # the trough the glass stands on, walkways beside the road
	_sweep(st, PackedVector2Array([Vector2(-5.75, .30), Vector2(-5.75, -.5), Vector2(-3.6, -1.7), Vector2(3.6, -1.7), Vector2(5.75, -.5), Vector2(5.75, .30), Vector2(5.0, .30)]), mouth, n)
	_sweep(st, PackedVector2Array([Vector2(5.3, .22), Vector2(4.1, .22), Vector2(4.1, -.02)]), mouth, n); _sweep(st, PackedVector2Array([Vector2(-4.1, -.02), Vector2(-4.1, .22), Vector2(-5.3, .22)]), mouth, n); _put(st, stone)
	st = _new()
	for k: int in [3, 7, 12, 17, 21]: # bars along the glass
		var p := arc(k, 24); var u := (p - Vector2(0, CY)).normalized(); var v := Vector2(-u.y, u.x) * .05; var a := p - u * .10; var b := p + u * .06; _sweep(st, PackedVector2Array([a - v, b - v, b + v, a + v, a - v]), mouth, n)
	_put(st, steel, false); var ribs: Array[Transform3D] = []; for i in range(mouth, n, 3): ribs.append(frame(i))
	_many(_ring(R - .16, R + .12, .20), ribs, steel, 420, true)
	var strip := StandardMaterial3D.new(); strip.albedo_color = Color.BLACK; strip.emission_enabled = true; strip.emission = Color(.72, .90, 1.0); strip.emission_energy_multiplier = 1.6
	st = _new(); for e: float in [-1.0, 1.0]: _sweep(st, PackedVector2Array([Vector2(e * 5.0 + .05, .34), Vector2(e * 5.0 + .05, .42), Vector2(e * 5.0 - .05, .42), Vector2(e * 5.0 - .05, .34), Vector2(e * 5.0 + .05, .34)]), mouth, n)
	_put(st, strip, false)
	var gate: Array[Transform3D] = [frame(mouth), frame(mouth + 2)]; _many(_ring(R - .1, R + 1.5, 1.3), [gate[0]] as Array[Transform3D], stone)
	st = _new(); for i in range(mouth + 10, n - 4, 24): # legs down to the sea bed
		var foot := world.height(pts[i].x, pts[i].z); if pts[i].y - foot > 2.6: Island.block(st, upright(i), foot - pts[i].y - 1.0, -1.5, Vector2(1.9, .9), Vector2(1.5, .7))
	st.append_from(BoxMesh.new(), 0, Transform3D(Basis.from_scale(Vector3.ONE * .01), pts[mouth] - Vector3(0, 1, 0))); _put(st, stone)
	# where the glass goes through the surface: there the sea must not be drawn inside it
	for i in range(mouth, n):
		var y := pts[i].y + CY; if i % 5 == 0 and tube.size() < 24 and y > -R - 1.0: tube.append(Vector4(pts[i].x, pts[i].z, sqrt(maxf(R * R - y * y, 0.0)) if y > 0 or y > -R else 0.0, 0.0))
	while tube.size() < 24: tube.append(tube[-1] if tube.size() else Vector4.ZERO)

func _ring(r0: float, r1: float, wide: float) -> ArrayMesh:
	var st := _new(); var m := 28
	for k in m:
		var a := [arc(k, m, r0), arc(k, m, r1), arc(k + 1, m, r1), arc(k + 1, m, r0)]; var z := wide * .5
		var f := func(p: Array, nn: Vector3) -> void: _tri(st, [p[0], nn, Vector2.ZERO], [p[1], nn, Vector2.ZERO], [p[2], nn, Vector2.ZERO]); _tri(st, [p[0], nn, Vector2.ZERO], [p[2], nn, Vector2.ZERO], [p[3], nn, Vector2.ZERO])
		var v := func(q: Vector2, d: float) -> Vector3: return Vector3(q.x, q.y, d)
		var u: Vector2 = ((a[0] + a[3]) * .5 - Vector2(0, CY)).normalized(); f.call([v.call(a[3], z), v.call(a[2], z), v.call(a[1], z), v.call(a[0], z)], Vector3(0, 0, 1)); f.call([v.call(a[0], -z), v.call(a[1], -z), v.call(a[2], -z), v.call(a[3], -z)], Vector3(0, 0, -1))
		f.call([v.call(a[0], z), v.call(a[0], -z), v.call(a[3], -z), v.call(a[3], z)], Vector3(-u.x, -u.y, 0)); f.call([v.call(a[1], -z), v.call(a[1], z), v.call(a[2], z), v.call(a[2], -z)], Vector3(u.x, u.y, 0))
	return st.commit()

## Lamps along the way; the four nearest to the car really shine.
func _lights(steel: Material) -> void:
	var st := _new(); var head := _new()
	for i in range(18, pts.size() - 2, 18):
		var t := upright(i)
		if i < mouth:
			var e := 1.0 if i / 18 % 2 else -1.0; var o := t.translated_local(Vector3(e * 4.95, 0, 0)); Island.block(st, o, .2, 8.2, Vector2(.10, .10), Vector2(.06, .06)); Island.block(st, o.translated_local(Vector3(-e * .9, 0, 0)), 8.1, 8.2, Vector2(1.0, .05), Vector2(1.0, .05)); Island.block(head, o.translated_local(Vector3(-e * 1.7, 0, 0)), 8.0, 8.1, Vector2(.38, .14), Vector2(.38, .14)); lamps.append(t * Vector3(e * 3.2, 7.7, 0))
		else: Island.block(head, t, R + CY - .34, R + CY - .26, Vector2(.7, .16), Vector2(.7, .16)); lamps.append(t * Vector3(0, R + CY - .7, 0))
	_put(st, steel, false, 900); var m := world.mat("lampglow"); glow.append(m); _put(head, m, false)
	for i in 4: var l := OmniLight3D.new(); l.omni_range = 20; l.omni_attenuation = 1.1; l.light_color = Color(1.0, .86, .66) if bridge() else Color(.80, .93, 1.0); l.shadow_enabled = false; l.visible = false; l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(l); pool.append(l)

## Trees and stones that stood where the road now runs.
func _clear() -> void:
	var done := {}
	for l: World.Layer in world.layers:
		var file: String = l.name.get_slice(":", 0)
		if not done.has(file):
			var b := l.buf; var hit := false
			for i in range(0, 60, 4):
				var c := Vector2i(clampi(int((pts[i].x + World.HALF) / World.CHUNK), 0, World.NC - 1), clampi(int((pts[i].z + World.HALF) / World.CHUNK), 0, World.NC - 1)); var key := c.y * World.NC + c.x
				for q in range(l.idx[key * l.kinds], l.idx[(key + 1) * l.kinds]):
					var o := q * 12; var u := where(Vector3(b[o + 3], pts[i].y, b[o + 11]))
					if u == Vector3.INF: continue
					for e: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]: b[o + e] *= .001
					b[o + 7] -= 40.0; hit = true
			done[file] = b if hit else null
		if done[file] != null: l.buf = done[file]

# ------------------------------------------------------------------ under water
func _fish(long: float, tall: float, thick: float) -> ArrayMesh:
	var st := _new(); var z := [0.0, .06, .18, .34, .52, .70, .84, .92]; var h := [.02, .34, .74, 1.0, .92, .56, .24, .18]; var rows := []
	for i in z.size():
		var a := []
		for k in 9: var u := TAU * k / 8; a.append([Vector3(cos(u) * thick * .5 * h[i], sin(u) * tall * .5 * h[i], (.5 - z[i]) * long), Vector3(cos(u) * tall, sin(u) * thick, 0).normalized(), Vector2(z[i], sin(u) * .5 + .5)])
		rows.append(a)
	for i in z.size() - 1: for k in 8: _tri(st, rows[i][k], rows[i + 1][k], rows[i + 1][k + 1]); _tri(st, rows[i][k], rows[i + 1][k + 1], rows[i][k + 1])
	var fin := func(p: Array) -> void: for v: Vector2 in p: st.set_normal(Vector3.RIGHT); st.set_uv(Vector2(1.1, .5)); st.add_vertex(Vector3(0, v.x * tall, (.5 - v.y) * long))
	fin.call([Vector2(0, .88), Vector2(.62, 1.14), Vector2(0, 1.0)]); fin.call([Vector2(0, .88), Vector2(0, 1.0), Vector2(-.62, 1.14)]); fin.call([Vector2(.42, .30), Vector2(.86, .52), Vector2(.36, .62)]); fin.call([Vector2(-.40, .52), Vector2(-.70, .66), Vector2(-.30, .70)])
	return st.commit()

func _school(mesh: Mesh, n: int, c: Vector3, size: Vector3, m: Dictionary, r: RandomNumberGenerator) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * r.randf_range(.75, 1.25)), Vector3(r.randfn(0, .35), r.randfn(0, .4), r.randfn(0, .35)))); mm.set_instance_custom_data(i, Color(r.randfn(0, .45), r.randf(), r.randf_range(.9, 1.12), r.randf()))
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = world.mat("fish", m); (o.material_override as ShaderMaterial).set_shader_parameter("size", size); o.position = c; o.custom_aabb = AABB(-size * 2 - Vector3.ONE * 4, size * 4 + Vector3.ONE * 8); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; sea_life.add_child(o)

func _under() -> void:
	add_child(sea_life); var r := RandomNumberGenerator.new(); r.seed = 11; var n := pts.size() - 1; var warm := World.tropic or to == "tropics"
	var small := _fish(.46, .20, .08); var mid := _fish(1.05, .40, .20); var shark := _fish(2.9, .56, .50)
	var looks := [{back = Color(.02, .10, .42), belly = Color(.95, .72, .04)}, {back = Color(.90, .30, .03), belly = Color(.95, .85, .75), bars = 3.0}, {back = Color(.95, .78, .05), belly = Color(.95, .90, .55), bars = 2.0}] if warm else [{back = Color(.05, .13, .17), belly = Color(.72, .78, .80), bars = 9.0}, {back = Color(.12, .14, .11), belly = Color(.65, .66, .58)}]
	var from := mouth
	while from < n and pts[from].y > -6.0: from += 1
	for i in range(from, n, 7):
		var side := 1.0 if (i / 7) % 2 else -1.0; var t := upright(i); var big := r.randf() < .35; var y := r.randf_range(.5, 7.0)
		_school(mid if big else small, 34 if big else 90, t * Vector3(side * r.randf_range(10.5, 14), y, 0), Vector3(r.randf_range(2.0, 3.4), 1.6, r.randf_range(6, 12)), looks[r.randi() % looks.size()].merged({pace = r.randf_range(.10, .20) * side, turn = atan2(dirs[i].x, dirs[i].z)}), r)
	for i in 2: var k := lerpf(from, n, .45 + .3 * i); _school(shark, 1, upright(int(k)) * Vector3(18.0 * (1 - 2 * i), 3.0, 0), Vector3(8, .4, 24), {back = Color(.13, .16, .18), belly = Color(.72, .75, .76), pace = .06, turn = atan2(dirs[int(k)].x, dirs[int(k)].z)}, r)
	var weed: Array[Transform3D] = []; var rock: Array[Transform3D] = []; var coral := [[], [], []]
	for i in 2600:
		var k := r.randi_range(from, n); var e := 1.0 if r.randf() < .5 else -1.0; var p := upright(k) * Vector3(e * (8.5 + 44.0 * pow(r.randf(), 1.6)), 0, r.randf_range(-3, 3)); if maxf(absf(p.x), absf(p.z)) > 2040: continue
		p.y = world.height(p.x, p.z); if p.y > -7.0: continue
		var b := Basis(Vector3.UP, r.randf() * TAU); var clump := sin(p.x * .11) + sin(p.z * .13 + 2.0) + sin((p.x + p.z) * .05)
		if warm: if clump > -.6: coral[r.randi() % 3].append(Transform3D(b.scaled(Vector3.ONE * r.randf_range(.6, 2.4)), p - Vector3(0, .1, 0)))
		if not warm and clump > .2 and weed.size() < 900: weed.append(Transform3D(b.scaled(Vector3(1, 1, 1) * r.randf_range(.5, 1.15)), p - Vector3(0, .2, 0)))
		if r.randf() < .10: rock.append(Transform3D(b.scaled(Vector3(1.2, .8, 1.0) * r.randf_range(.5, 1.9)), p - Vector3(0, .3, 0)))
	if weed.size(): _hang(_many(_kelp(), weed, world.mat("kelp"), 130, false))
	var tints := [Color(.80, .22, .20), Color(.70, .36, .62), Color(.86, .62, .28)]
	for i in 3: if coral[i].size(): var t: Array[Transform3D] = []; t.assign(coral[i]); _hang(_many(_coral(i), t, world.mat("coral", {tint = tints[i]}), 120, false))
	var stones: Array = world.layers.filter(func(l: World.Layer) -> bool: return l.name == "rocks:0")
	if stones.size() and rock.size(): _hang(_many(stones[0].meshes[0], rock, world.mat("coral", {tint = Color(.20, .19, .16)}), 160, false))
	whale = (load("res://assets/animals/whale.glb") as PackedScene).instantiate(); var a: AnimationPlayer = whale.find_child("AnimationPlayer", true, false); a.get_animation("swim").loop_mode = Animation.LOOP_LINEAR; a.play("swim", -1, .55); whale.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; sea_life.add_child(whale)
	for g: MeshInstance3D in whale.find_children("*", "MeshInstance3D", true, false):
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; g.extra_cull_margin = 3.0
		for i in g.mesh.get_surface_count(): if g.mesh.surface_get_material(i) and g.mesh.surface_get_material(i).resource_name == "whale": g.set_surface_override_material(i, world.mat("hide", {kind = 1}))
	var pl := PlaneMesh.new(); pl.size = Vector2(900, 900); ceiling = MeshInstance3D.new(); ceiling.mesh = pl; ceiling.material_override = world.mat("ceiling"); ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ceiling.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; ceiling.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; sea_life.add_child(ceiling)
	for m: ShaderMaterial in [ceiling.material_override, world.waters[0]]: m.set_shader_parameter("tube", tube)
	world.waters[0].set_shader_parameter("tube_box", Vector4(tube[0].x, tube[0].y, tube[-1].x, tube[-1].y)); sea_life.visible = false

func _hang(o: Node) -> void: remove_child(o); sea_life.add_child(o)

func _kelp() -> ArrayMesh: # one plant: a few stems with blades, up to eight metres tall
	var st := _new(); var r := RandomNumberGenerator.new(); r.seed = 3
	for s in 4:
		var b := Vector3(r.randf_range(-.5, .5), 0, r.randf_range(-.5, .5)); var tall := r.randf_range(4.5, 8.0); var a := r.randf() * TAU; var m := int(tall / .45)
		for i in m:
			a += 2.4; var y := tall * i / m; var o := b + Vector3(0, y, 0); var d := Vector3(cos(a), .55, sin(a)).normalized() * lerpf(.95, .45, float(i) / m); var x := Vector3(-sin(a), 0, cos(a)) * .085; var nn := x.cross(d).normalized(); var mid := o + d * .5 + Vector3(0, .05, 0)
			for v: Vector3 in [o, mid - x, mid + x, mid - x, o + d - Vector3(0, .12, 0), mid + x]: st.set_normal(nn); st.set_uv(Vector2(y / 8.0, (v - o).length())); st.add_vertex(v)
			for v: Vector3 in [o - x * .2, o + x * .2, o + Vector3(0, tall / m, 0)]: st.set_normal(nn); st.set_uv(Vector2(y / 8.0, 0)); st.add_vertex(v)
	return st.commit()

func _coral(k: int) -> ArrayMesh: # staghorn, brain, tubes
	var st := _new(); var r := RandomNumberGenerator.new(); r.seed = 20 + k
	if k == 1:
		var s := SphereMesh.new(); s.radius = .5; s.height = .8; s.radial_segments = 20; s.rings = 10; for i in 5: var a := r.randf() * TAU; st.append_from(s, 0, Transform3D(Basis.from_scale(Vector3(1, .8, 1) * r.randf_range(.45, 1.0)), Vector3(cos(a), .15, sin(a)) * r.randf_range(0, .55)))
		return st.commit()
	var c := CylinderMesh.new(); c.height = 1; c.radial_segments = 7; c.rings = 1; c.top_radius = .04 if k == 0 else .11; c.bottom_radius = .065 if k == 0 else .07
	if k == 2:
		for i in 14: var a := r.randf() * TAU; var h := r.randf_range(.35, 1.0); var b := Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), -r.randf_range(.05, .35)); st.append_from(c, 0, Transform3D(b * Basis.from_scale(Vector3(1, h, 1)), Vector3(cos(a), 0, sin(a)) * r.randf_range(.05, .35) + b.y * h * .5))
		return st.commit()
	var tips := []; for i in 7: tips.append([Vector3.ZERO, Vector3(r.randf_range(-.8, .8), 1.0, r.randf_range(-.8, .8)).normalized(), .42])
	for turn in 3:
		var next := []
		for q: Array in tips:
			var d: Vector3 = q[1]; var x := d.cross(Vector3(.3, .1, 1)).normalized(); var b := Basis(x, d, x.cross(d)); st.append_from(c, 0, Transform3D(b * Basis.from_scale(Vector3(1.0 - turn * .22, q[2], 1.0 - turn * .22)), q[0] + d * q[2] * .5)); var e: Vector3 = q[0] + d * q[2]
			for i in 2: next.append([e, (d + Vector3(r.randf_range(-.7, .7), .25, r.randf_range(-.7, .7))).normalized(), q[2] * .72])
		tips = next
	return st.commit()

# ------------------------------------------------------------------ every frame
## eye: the camera, car: where the car is.
func flow(eye: Vector3, car: Vector3, dt: float) -> void:
	clock += dt; var q := where(eye); var far := Vector2(clampf(eye.x, lo.x, hi.x) - eye.x, clampf(eye.z, lo.y, hi.y) - eye.z).length(); var lit := weather.night if bridge() else 1.0
	for m in glow: m.set_shader_parameter("power", lit)
	if far > 400.0: for l in pool: l.visible = false
	else:
		var near := range(lamps.size()); near.sort_custom(func(a: int, b: int) -> bool: return lamps[a].distance_squared_to(car) < lamps[b].distance_squared_to(car))
		for i in pool.size(): var p := lamps[near[i]]; pool[i].global_position = p; pool[i].light_energy = (3.4 if bridge() else 1.3) * lit; pool[i].visible = lit > .03 and p.distance_to(car) < 90.0
	if fog_mat: var c := weather.env.fog_light_color * weather.env.fog_light_energy; fog_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b) * lerpf(1.55, 1.0, weather.night)); fog_mat.set_shader_parameter("day", clampf(weather.sun.light_energy * .28, .0, 1.0))
	if bridge(): weather.murk = World.ss(length - 230.0, length - 80.0, q.x) if q != Vector3.INF else 0.0; return
	var wet := World.ss(.4, -2.2, eye.y) if in_tube(q) else 0.0; weather.under = wet; sea_life.visible = wet > 0.0 or (in_tube(q) and eye.y < 3.0)
	if not sea_life.visible: return
	ceiling.global_position = Vector3(eye.x, -.04, eye.z); ceiling.visible = eye.y < 0.0; var m: ShaderMaterial = ceiling.material_override; m.set_shader_parameter("sun", weather.sun_dir(weather.hour)); m.set_shader_parameter("day", clampf(weather.sun.light_energy * .4 + .02, 0, 1.2))
	# a whale keeps the car company: it glides along, over the glass and back
	var goal := clampf(q.x if q != Vector3.INF else 0.0, 0, length); whale_s = lerpf(whale_s, goal, 1.0 - exp(-dt * .35)); var k := whale_s + 34.0; var side := 17.0 * cos(clock * .10); var f := frame(int(k / STEP)); var last := whale.global_position
	var p := f.origin + f.basis.x * side; p.y = minf(f.origin.y + 10.6 + 1.2 * sin(clock * .13), -4.2); whale.global_position = p; var v := p - last; var want := Basis.looking_at(-f.basis.z.lerp(f.basis.x * signf(-sin(clock * .10)), .35 * absf(sin(clock * .10))).normalized()); if v.length() < 40: whale.global_basis = whale.global_basis.orthonormalized().slerp(want, 1.0 - exp(-dt * .8))
	whale.visible = p.y < -3.5 and k > from_s()

func from_s() -> float: return mouth * STEP + 60.0
