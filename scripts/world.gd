class_name World extends Node3D
## Terrain, water, vegetation, rocks and landmarks. Everything is read from assets/world (see tools/gen_world.py).

const N := 4096
const HALF := 2048.0
const PLACES := {world = "res://assets/world/", tropics = "res://assets/tropics/", america = "res://assets/america/", isles = "res://assets/isles/"} # the maps
static var place := "world"
static var chosen := "" # set while moving from one map to the other
static var tropic: bool:
	get: return place == "tropics"
static var mild: bool: # maps without snow and seasons
	get: return place != "world"
static var DIR: String:
	get: return PLACES[place]
## The browser build carries only the first map: all four would not fit in its memory.
static func there(k: String) -> bool: return FileAccess.file_exists(PLACES[k] + "height.bin")
const CHUNK := 64.0
const NC := 64
const SNOW_LINE := 262.0
const TPX := 20.0        # tyre-track pixels per metre
const TN := 2048         # tyre-track window, pixels

var info: Dictionary
var heights: PackedFloat32Array
var mask: PackedByteArray
var mask2: PackedByteArray
var mask3: PackedByteArray
var levels: PackedFloat32Array
var alb: TextureLayered
var nra: TextureLayered
var layers: Array[Layer] = []
var solid: Dictionary = {}          # chunk -> StaticBody3D
var track_img: Image
var track_tex: ImageTexture
var track_dirty := false
var track_cell := Vector2i(999999, 999999)
var rock_shapes: Array[Shape3D] = []

class Layer:
	var name: String
	var kinds: int
	var buf: PackedFloat32Array
	var idx: PackedInt32Array
	var meshes: Array[Mesh]
	var r0: float
	var r1: float
	var shadow: bool
	var live := {}

## The plain before the glacier is swept bare by the wind, so snow starts higher there. Same as snow_line() in shaders/world.gdshaderinc.
static func snow_line(x: float, z: float) -> float: return 1e4 if mild else SNOW_LINE + 60.0 * ss(520, 330, Vector2(x + 1400, z + 730).length())

static func ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _bytes(n: String) -> PackedByteArray:
	var b := FileAccess.get_file_as_bytes(DIR + n)
	assert(b.size() > 0, "missing world file " + n)
	return b

# ------------------------------------------------------------------ queries
func height(x: float, z: float) -> float:
	var u := clampf(x + HALF, 0.0, N - 2.0); var v := clampf(z + HALF, 0.0, N - 2.0)
	var i := int(u); var j := int(v); var fx := u - i; var fz := v - j; var k := j * N + i
	return lerpf(lerpf(heights[k], heights[k + 1], fx), lerpf(heights[k + N], heights[k + N + 1], fx), fz)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 1, z) - height(x + 1, z), 2.0, height(x, z - 1) - height(x, z + 1)).normalized()

## trail, wetness, forest, pebbles in 0..1
func surface(x: float, z: float) -> Color:
	var i := clampi(int((x + HALF) * 0.5), 0, 2047); var j := clampi(int((z + HALF) * 0.5), 0, 2047); var k := (j * 2048 + i) * 4
	return Color(mask[k] / 255.0, mask[k + 1] / 255.0, mask[k + 2] / 255.0, mask[k + 3] / 255.0)

## volcanic ash, hot spring crust, flower field, golden birches in 0..1
func special(x: float, z: float) -> Color:
	var k := (clampi(int((z + HALF) * .5), 0, 2047) * 2048 + clampi(int((x + HALF) * .5), 0, 2047)) * 4; return Color(mask3[k] / 255.0, mask3[k + 1] / 255.0, mask3[k + 2] / 255.0, mask3[k + 3] / 255.0)
func lava(x: float, z: float) -> bool: return mask2[(clampi(int((z + HALF) * .5), 0, 2047) * 2048 + clampi(int((x + HALF) * .5), 0, 2047)) * 4 + 2] > 150

## Water surface height, or -999 where there is none.
func water(x: float, z: float) -> float:
	var i := clampi(int((x + HALF) * 0.25), 0, 1023); var j := clampi(int((z + HALF) * 0.25), 0, 1023)
	return levels[j * 1024 + i]

## Metres to the nearest waterline (negative on the water) and the ocean swell there, 0..1.
var shore_b := PackedByteArray()
func shore_at(x: float, z: float) -> Vector2:
	var k := (clampi(int((z + HALF) * .25), 0, 1023) * 1024 + clampi(int((x + HALF) * .25), 0, 1023)) * 4; return Vector2(shore_b.decode_half(k), shore_b.decode_half(k + 2))

## Height of the ocean over its rest level and the speed of its water: a copy of sea() in shaders/sea.gdshader, so the waves you see are the waves you feel.
## Wave scale by wind: calm .8 -> about .9, gale 3.5 -> about 3.3. Same formula in sea.gdshader.
static func sea_power(v: float) -> float: return .55 + .45 * v + .6 * maxf(v - 1.6, 0.0)

func wave(x: float, z: float) -> Vector3: # height, push towards the land m/s, 1 where the sea has swell
	var sh := shore_at(x, z); var off := -sh.x; var ex := sh.y
	if ex < .05 or off < -30.0: return Vector3.ZERO
	var w := sea_power(wind); var t := clock; var n := _vn(x * .010, z * .010); var n2 := _vn(x * .031 + 40.0, z * .031 + 40.0); var ph := off / 27.0 + t / 7.5 + n * 1.9; var id := floorf(ph); var f := ph - id
	var amp := ex * w * (.30 + .85 * ss(.25, .75, _vn(id * 7.3 + x * .006, z * .006) * .7 + n2 * .4)); var open := ex * ss(30, 260, off) * w
	var o := sin(x * .079 + z * .017 + t * .88) * .40 + sin(x * .120 - z * .052 + t * 1.13 + n * 5.0) * .24 + sin(x * .205 + z * .110 + t * 1.5) * .11 + sin(x * .33 - z * .25 + t * 2.0 + n2 * 6.0) * .06
	var face := ss(0, .15, f); var back := 1.0 - ss(.12, .85, f); back *= back; var a := .85 * (1.0 - ss(48, 150, off)) * lerpf(.10, 1.0, ss(0, 34, off))
	var f0 := fposmod(t / 7.5 + n * 1.9, 1.0); var run := ss(0, .28, f0) * (1.0 - ss(.30, 1.0, f0)); var near := 1.0 - ss(2, 38, off)
	return Vector3(open * o + amp * a * face * back + (.36 * minf(amp, 2.4) * run - .05 * ex) * near, minf(amp, 2.6) * (face * back * 4.2 - .9) * (1.0 - ss(70, 130, off)), 1.0)

## Height of the water with its waves.
func sea_top(x: float, z: float) -> float: var v := wave(x, z); return maxf(water(x, z), v.x) if v.z > 0 else water(x, z)

## What the water does around p: [plane (height at p, slope x, slope z), current, true at the sea].
func water_plane(p: Vector3) -> Array:
	var v := wave(p.x, p.z)
	if v.z > 0:
		var g := Vector2(shore_at(p.x + 6, p.z).x - shore_at(p.x - 6, p.z).x, shore_at(p.x, p.z + 6).x - shore_at(p.x, p.z - 6).x).normalized()
		return [Vector3(v.x, (wave(p.x + 1.5, p.z).x - wave(p.x - 1.5, p.z).x) / 3.0, (wave(p.x, p.z + 1.5).x - wave(p.x, p.z - 1.5).x) / 3.0), Vector3(g.x, 0, g.y) * v.y, true]
	return [Vector3.ZERO, current.get(Vector2i(floori(p.x / 4), floori(p.z / 4)), Vector3.ZERO), false]

var wind := 1.0
var current := {} # 4 m cells of the rivers -> speed of the water
var noise_b := PackedFloat32Array()
func _vn(x: float, z: float) -> float: # vnoise() of the shaders
	var i := floori(x); var j := floori(z); var fx := x - i; var fz := z - j; fx = fx * fx * (3.0 - 2.0 * fx); fz = fz * fz * (3.0 - 2.0 * fz); var a := (j & 255) * 256; var b := ((j + 1) & 255) * 256; var k := i & 255; var l := (i + 1) & 255
	return lerpf(lerpf(noise_b[a + k], noise_b[a + l], fx), lerpf(noise_b[b + k], noise_b[b + l], fx), fz)

func poi(n: String) -> Vector3:
	var p: Array = info.poi[n]
	return Vector3(p[0], height(p[0], p[2]), p[2])

# ------------------------------------------------------------------ build
func build() -> void:
	rip.resize(20); for q: Array in [["tropic", mild], ["desert", place == "america"], ["moor", place == "isles"]]: RenderingServer.global_shader_parameter_set(q[0], float(q[1]))
	info = JSON.parse_string(FileAccess.get_file_as_string(DIR + "info.json"))
	var hb := _bytes("height.bin"); heights = hb.to_float32_array()
	mask = _bytes("mask.bin"); levels = _bytes("water_level.bin").to_float32_array()
	_global("height_tex", ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, hb)))
	var ni := Image.create_from_data(N, N, false, Image.FORMAT_RG8, _bytes("normal.bin")); ni.generate_mipmaps()
	_global("normal_tex", ImageTexture.create_from_image(ni))
	var mi := Image.create_from_data(2048, 2048, false, Image.FORMAT_RGBA8, mask); mi.generate_mipmaps()
	_global("mask_tex", ImageTexture.create_from_image(mi))
	track_img = Image.create_empty(TN, TN, false, Image.FORMAT_R8); track_tex = ImageTexture.create_from_image(track_img)
	_global("track_tex", track_tex)
	_global("mask2_tex", _mips(Image.create_from_data(2048, 2048, false, Image.FORMAT_RGBA8, _bytes("mask2.bin")))); mask3 = _bytes("mask3.bin"); mask2 = _bytes("mask2.bin"); _global("mask3_tex", _mips(Image.create_from_data(2048, 2048, false, Image.FORMAT_RGBA8, mask3))); var rn := RandomNumberGenerator.new(); rn.seed = 5; var nb := PackedFloat32Array(); nb.resize(65536)
	for i in 65536: nb[i] = rn.randf()
	noise_b = nb
	var nm := Image.create_from_data(256, 256, false, Image.FORMAT_RF, nb.to_byte_array()); nm.convert(Image.FORMAT_RH); _global("noise_tex", ImageTexture.create_from_image(nm))
	alb = load("res://assets/ground/albedo_h.webp"); nra = load("res://assets/ground/normal_ra.webp")
	_terrain(); _backdrop(); _water(); _plants(); _grass(); _roads(); if info.has("fall"): _waterfall()
	if tropic: island.world = self; add_child(island); island.build()
	elif place == "america": west.world = self; add_child(west); west.build()
	elif place == "isles": isles.world = self; add_child(isles); isles.build()
	else: _landmarks(); _columns(); _icebergs()
	for q: Array in Passage.ROUTES[place].filter(func(r: Array) -> bool: return there(r[1])): var w := Passage.new(); w.kind = q[0]; w.world = self; w.weather = weather; add_child(w); w.build(); ways.append(w)
var weather: Weather
var ways: Array[Passage] = [] # the bridge and the tunnel to the neighbouring maps

## The crossing a point is on, or null.
func way_at(p: Vector3) -> Passage:
	for w in ways: if w.where(p) != Vector3.INF: return w
	return null
func paved_deck(p: Vector3) -> bool:
	for w in ways: if w.on_deck(w.where(p)): return true
	return false
func dry(p: Vector3) -> bool: # under the glass, whatever the level of the sea
	for w in ways: if w.in_tube(w.where(p)): return true
	return false

## Keeps a camera above ground and water, or within the glass while it follows a car through the tunnel.
func clear_view(p: Vector3, car: Vector3, ground: float, sea: float) -> Vector3:
	for w in ways:
		var q := w.where(car); if not w.in_tube(q): continue
		var e := w.where(p); if e == Vector3.INF: return p
		var f := w.frame(int(e.x / Passage.STEP)); var side := clampf(e.z, -4.1, 4.1); var y := clampf(e.y, .5, 4.6); return p + f.basis.x * (side - e.z) + Vector3.UP * (y - e.y)
	p.y = maxf(p.y, maxf(height(p.x, p.z) + ground, sea_top(p.x, p.z) + sea)); return p
var island := Island.new()
var west := West.new()
var isles := Isles.new()

func _mips(i: Image) -> ImageTexture: i.generate_mipmaps(); return ImageTexture.create_from_image(i)

func _global(n: StringName, v: Variant) -> void:
	_keep.append(v); RenderingServer.global_shader_parameter_set(n, v)
var _keep: Array = []

func mat(sh: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh)
	for k in params: m.set_shader_parameter(k, params[k])
	return m

func _grid(cells: int, size: float, skirt: bool) -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var n := cells + 1; var s := size / cells
	for j in n:
		for i in n: v.append(Vector3(i * s, 0, j * s)); c.append(Color(0, 0, 0))
	for j in cells:
		for i in cells:
			var a := j * n + i
			ix.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	if skirt:
		var ring: Array[int] = []
		for i in cells: ring.append(i)
		for j in cells: ring.append(j * n + cells)
		for i in cells: ring.append(cells * n + cells - i)
		for j in cells: ring.append((cells - j) * n)
		var b := v.size()
		for k in ring: v.append(v[k]); c.append(Color(1, 0, 0))
		for k in ring.size():
			var q := (k + 1) % ring.size()
			ix.append_array([ring[k], b + k, ring[q], ring[q], b + k, b + q])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

func _terrain() -> void:
	var m := mat("terrain", {alb = alb, nra = nra}); var b := _bytes("bounds.bin").to_float32_array()
	var lod := [[128, 0.0, 190.0], [64, 190.0, 420.0], [32, 420.0, 900.0], [16, 900.0, 0.0]]
	var ms: Array[ArrayMesh] = []
	for l in lod: ms.append(_grid(l[0], 128.0, true))
	for j in 32:
		for i in 32:
			var k := (j * 32 + i) * 2; var box := AABB(Vector3(0, b[k] - 6.5, 0), Vector3(128, b[k + 1] - b[k] + 7.0, 128))
			for l in 4:
				var o := MeshInstance3D.new(); o.mesh = ms[l]; o.material_override = m; o.custom_aabb = box
				o.position = Vector3(i * 128 - HALF, 0, j * 128 - HALF); o.visibility_range_begin = lod[l][1]; o.visibility_range_end = lod[l][2]
				o.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
				o.gi_mode = GeometryInstance3D.GI_MODE_STATIC if l < 2 else GeometryInstance3D.GI_MODE_DISABLED
				o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l < 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(o)

	fine_mat = mat("terrain", {alb = alb, nra = nra, fine = true}); coarse_mat = m; fine_node = _still(_grid(160, 20.0, false), fine_mat); fine_node.custom_aabb = AABB(Vector3(0, -100, 0), Vector3(20, 700, 20))
var fine_node: MeshInstance3D # 20 x 20 m of dense ground that follows the car, so that tracks are real grooves
var fine_mat: ShaderMaterial
var coarse_mat: ShaderMaterial

func _backdrop() -> void:
	var fi := Image.create_from_data(2048, 2048, false, Image.FORMAT_RF, _bytes("far.bin"))
	var m := mat("far", {ice_tex = _mips(Image.create_from_data(2048, 2048, false, Image.FORMAT_R8, _bytes("far_ice.bin"))), far_tex = ImageTexture.create_from_image(fi), alb = alb}); var g := _grid(128, 2048.0, false)
	for j in 8:
		for i in 8:
			var o := MeshInstance3D.new(); o.mesh = g; o.material_override = m; o.custom_aabb = AABB(Vector3(0, -80, 0), Vector3(2048, 2100, 2048))
			o.position = Vector3(i * 2048 - 8192, 0, j * 2048 - 8192); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(o)

func _still(mesh: Mesh, m: Material, at := Vector3.ZERO, shadow := false) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = m; o.position = at; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); return o

func _water() -> void:
	var wn := load("res://assets/ground/water_n.png")
	shore_b = _bytes("shore.bin"); var foam := load("res://assets/ground/foam.png"); var si := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGH, shore_b); var shore := ImageTexture.create_from_image(si)
	var sea := mat("sea", {wn = wn, foam_tex = foam, shore_tex = shore}); sea_node = _still(_disc(), sea, Vector3(0, .001, 0)); sea_node.custom_aabb = AABB(Vector3(-14000, -3, -14000), Vector3(28000, 6, 28000))
	var lm := PlaneMesh.new(); lm.size = Vector2(info.lake.get("w", 860), info.lake.get("d", 620)); lm.subdivide_width = 170; lm.subdivide_depth = 120
	var lake := mat("sea", {wn = wn, foam_tex = foam, shore_tex = shore, swell = 0.0, deep = Color(.022, .040, .044) if place == "isles" else Color(.012, .17, .20), shallow = Color(.13, .125, .085) if place == "isles" else Color(.10, .47, .46)}); _still(lm, lake, Vector3(info.lake.x, info.lake.level, info.lake.z))
	var rm := mat("water", {wn = wn, foam_tex = foam, river = true, deep = Color(.02, .10, .09), shallow = Color(.13, .33, .28)})
	waters = [sea, lake, rm]
	for r in info.river_rows.size():
		var a := _bytes("river%d.bin" % r).to_float32_array(); var cols := int(info.river_cols); var rows := int(info.river_rows[r])
		var v := PackedVector3Array(); var uv := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
		for k in rows * cols: v.append(Vector3(a[k * 6], a[k * 6 + 1], a[k * 6 + 2])); uv.append(Vector2(a[k * 6 + 3], a[k * 6 + 4])); c.append(Color(a[k * 6 + 5], 0, 0)); nn.append(Vector3.UP)
		for j in rows - 1: # faster where it is steep, slower along the banks
			for i in cols:
				var d := v[(j + 1) * cols + i] - v[j * cols + i]; var run := Vector2(d.x, d.z).length(); if run < .01: continue
				current[Vector2i(floori(v[j * cols + i].x / 4), floori(v[j * cols + i].z / 4))] = Vector3(d.x, 0, d.z) / run * clampf(1.1 + sqrt(maxf(-d.y / run, 0)) * 7.0, 1.0, 2.6) * (1.0 - .7 * pow(absf(i * 2.0 / (cols - 1) - 1.0), 3))
		for j in rows - 1:
			for i in cols - 1: var q := j * cols + i; ix.append_array([q, q + cols, q + 1, q + 1, q + cols, q + cols + 1])
		var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_COLOR] = c; ar[Mesh.ARRAY_NORMAL] = nn; ar[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); rm.set_shader_parameter("two", true); _still(am, rm)

var waters: Array[ShaderMaterial] = []
var sea_node: MeshInstance3D
var rip := PackedVector4Array()
var rip_n := 0
var clock := 0.0
## One disc of water that follows the camera: metre-wide cells close by, so that breaking waves have a shape, kilometres at the rim.
func _disc() -> ArrayMesh:
	var radii: Array[float] = [0.0]; var r := 0.0
	while r < 13500.0: r += maxf(.8, r * .026); radii.append(r)
	var n := 240; var v := PackedVector3Array(); var ix := PackedInt32Array(); var nn := PackedVector3Array()
	for q in radii: for i in n: var a := TAU * i / n; v.append(Vector3(cos(a) * q, 0, sin(a) * q)); nn.append(Vector3.UP)
	for j in radii.size() - 1:
		for i in n: var k := (i + 1) % n; var a := j * n; ix.append_array([a + i, a + n + i, a + n + k, a + i, a + n + k, a + k])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_NORMAL] = nn; ar[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); return m

## A ring on the water, left by a wheel.
func ripple(at: Vector3, k: float) -> void: rip[rip_n] = Vector4(at.x, at.z, clock, k); rip_n = (rip_n + 1) % rip.size()

var car_at := Vector3.ZERO
func flow(eye: Vector3, dt: float) -> void:
	clock += dt; sea_node.position = Vector3(roundf(eye.x), 0, roundf(eye.z))
	for w in ways: w.flow(eye, car_at, dt)
	for m in waters: m.set_shader_parameter("now", clock); m.set_shader_parameter("rip", rip)

func meshes_of(path: String) -> Dictionary:
	var d := {}; var s: Node = load(path).instantiate()
	for c in s.find_children("*", "MeshInstance3D", true, false): d[String(c.name)] = c.mesh
	s.free(); return d

func _layer(file: String, n: String, ms: Array[Mesh], r0: float, r1: float, shadow := true) -> Layer:
	var l := Layer.new(); l.name = n; l.kinds = int(info.kinds[file]); l.meshes = ms; l.r0 = r0; l.r1 = r1; l.shadow = shadow
	for o in layers:
		if o.name.get_slice(":", 0) == file: l.buf = o.buf; l.idx = o.idx
	if l.buf.is_empty(): l.buf = _bytes(file + ".bin").to_float32_array(); l.idx = _bytes(file + ".idx").to_int32_array()
	layers.append(l); return l

## What grows on each map: the six kinds of trees, the two bushes and the far pictures. girth: radius of the trunks, m; give: how easily they bend in the wind.
const FLORA := {
	world = {file = "trees.glb", leaf = ["pine", "pine", "pine", "birch", "birch", "oak"], bark = ["pine", "pine", "pine", "birch", "birch", "oak"], sway = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], girth = [.21, .21, .21, .21, .21, .21], atlas = "billboards.png", size_a = Vector3(15.947, 19.826, 10.798), size_b = Vector3(13.740, 15.298, 13.585)},
	tropics = {file = "jungle.glb", leaf = ["oak", "ash", "ash", "bamboo", "banana", "palm"], bark = ["oak", "oak", "oak", "bamboo", "bamboo", "oak"], sway = [.7, .8, .8, 1.6, 2.2, 1.6], girth = [1.0, .50, .40, .75, .16, .14], give = [.12, .35, .45, 1.0, 1.0, 1.0], bush = ["leaf_taro.png", "leaf_ash.png"], atlas = "billboards_tropic.png", size_a = Vector3(20.82, 28.724, 26.232), size_b = Vector3(14.036, 5.512, 6.07)},
	america = {file = "west.glb", leaf = ["pine", "pine", "pine", "pine", "banana", "banana"], bark = ["oak", "oak", "oak", "oak", "oak", "bamboo"], sway = [.6, .6, .8, .5, .15, .05], girth = [2.05, 1.02, .34, .24, .20, .25], give = [.02, .05, .40, .50, .25, .05], bush = ["leaf_ash.png", "leaf_oak.png"], shrub = [Color(.98, .90, 1.10), Color(1.0, 1.1, .85)],
		stem = [Color(1.02, .68, .54), Color(1.02, .68, .54), Color(.95, .68, .56), Color(1.0, .86, .70), Color(1.0, .86, .70), Color(.62, .74, .52)], atlas = "billboards_west.png", size_a = Vector3(64.499, 47.993, 22.303), size_b = Vector3(4.908, 4.307, 6.003)},
	isles = {file = "trees.glb", leaf = ["pine", "pine", "pine", "birch", "birch", "oak"], bark = ["pine", "pine", "pine", "birch", "birch", "oak"], sway = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], girth = [.21, .21, .21, .21, .21, .21], shrub = [Color(1.7, 1.25, .30), Color(1.0, 1.15, .85)], atlas = "billboards.png", size_a = Vector3(15.947, 19.826, 10.798), size_b = Vector3(13.740, 15.298, 13.585)}}

func _plants() -> void:
	var P := "res://assets/plants/"; var F: Dictionary = FLORA.get(place, FLORA.world); var t := meshes_of(P + F.file); girth = F.girth
	for lod in 2:
		var ms: Array[Mesh] = []; var rng := Vector2(-20, 58) if lod == 0 else Vector2(46, 205)
		for k in 6:
			var m: Mesh = t["tree%d_l%d" % [k, lod]].duplicate(); var w: String = F.leaf[k]; var bk: String = F.bark[k]; var con: bool = w == "pine"; var nrm := P + "bark_%s_n.jpg" % ("oak" if bk == "bamboo" else bk)
			m.surface_set_material(0, mat("bark", {tex = load(P + "bark_%s.jpg" % bk), nrm = load(nrm), lod = rng, give = F.give[k] if F.has("give") else 1.0, green = .1 if place == "america" and k > 2 else .55, tint = F.stem[k] if F.has("stem") else Color(1.25, 1.2, 1.15) if w == "birch" else Color(1.25, 1.2, 1.1) if tropic and k == 1 else Color(1.1, 1.1, 1.0) if bk == "bamboo" else Color(.85, .78, .72)}))
			m.surface_set_material(1, mat("foliage", {tex = load(P + "leaf_%s.png" % w), lod = rng, conifer = float(con), sway = F.sway[k], give = F.give[k] if F.has("give") else 1.0, hue = .12 if tropic else .25, tint = Color(1.0, 1.15, .82) if tropic else Color(1.15, 1.15, 1.1) if con else Color(.80, .95, .85) if w == "banana" else Color(1, 1, .95), back = Color(.25, .32, .08) if con else Color(.42, .5, .10)}))
			ms.append(m)
		for f in ["trees", "lone"]: _layer(f, f + ":%d" % lod, ms, 0.0 if lod == 0 else 20.0, 62.0 if lod == 0 else 208.0)
	var pl := meshes_of(P + "palms.glb") if info.kinds.has("palms") else {}; var ptex := load(P + "leaf_palm.png")
	for lod in 2 if pl.size() > 0 else 0:
		var ms: Array[Mesh] = []; var rng := Vector2(-20, 120) if lod == 0 else Vector2(108, 900)
		for k in 3:
			var m: Mesh = pl["palm%d_l%d" % [k, lod]].duplicate(); m.surface_set_material(0, mat("bark", {tex = load(P + "bark_oak.jpg"), nrm = load(P + "bark_oak_n.jpg"), lod = rng, tint = Color(1.15, 1.02, .85)}))
			m.surface_set_material(1, mat("foliage", {tex = ptex, lod = rng, conifer = 1.0, hue = .2, sway = 1.6, tint = Color(1.35, 1.35, 1.1), back = Color(.40, .50, .10)})); ms.append(m)
		_layer("palms", "palms:%d" % lod, ms, 0.0 if lod == 0 else 100.0, 124.0 if lod == 0 else 905.0)
	var s := t if F.has("bush") else meshes_of(P + "small.glb"); var bm: Array[Mesh] = []; var bush: Array = F.get("bush", ["leaf_ash.png", "leaf_oak.png"])
	for k in 2:
		var m: Mesh = s["bush%d" % k].duplicate(); m.surface_set_material(0, mat("foliage", {tex = load(P + bush[k]), lod = Vector2(-20, 110), tint = F.shrub[k] if F.has("shrub") else Color(1.1, 1.15, .9), hue = .5})); bm.append(m); (m.surface_get_material(0) as ShaderMaterial).set_shader_parameter("yield_", 1.0)
	_layer("bushes", "bushes:0", bm, 0, 112)
	var fl := meshes_of(P + "floor.glb"); var fm: Array[Mesh] = []
	for k in 4:
		var m: Mesh = fl["fern%d" % k].duplicate(); m.surface_set_material(0, mat("foliage", {tex = load(P + "fern.png"), lod = Vector2(-20, 62), grown = false, sway = .5, tint = Color(1.2, 1.25, 1), cut = .35, yield_ = 1.0})); fm.append(m)
	_layer("ferns", "ferns:0", fm, 0, 64, false)
	var lg: Array[Mesh] = []
	for n in ["log", "stump"]:
		var m: Mesh = fl[n + "0"].duplicate(); m.surface_set_material(0, _rock(P + n, .8)); lg.append(m)
	stump = lg[1]; stump_mat = lg[1].surface_get_material(0)
	_layer("logs", "logs:0", lg, 0, 180)
	var rk := meshes_of("res://assets/rocks/rocks.glb"); var rm: Array[Mesh] = []
	for n in ["mossa0", "mossa1", "mossa3", "mossa4", "mossb4", "mossb6", "boulder0", "nama0"]:
		var m: Mesh = rk[n].duplicate(); m.surface_set_material(0, _rock("res://assets/rocks/" + n.substr(0, n.length() - 1), .55)); rm.append(m); rock_shapes.append(m.create_convex_shape(true, true))
	_layer("rocks", "rocks:0", rm, 0, 420)
	var cl := meshes_of("res://assets/rocks/cliffs.glb"); var cm: Array[Mesh] = []
	for n in ["cliffa", "cliffb"]:
		var m: Mesh = cl[n + "0"].duplicate(); m.surface_set_material(0, _rock("res://assets/rocks/" + n, .5, Vector3(.8, .8, .8))); cm.append(m)
	_layer("cliffs", "cliffs:0", cm, 0, 1500)
	if info.kinds.has("walls"):
		var wm := mat("rock", {alb = alb, nra = nra, triplanar = true, moss = .45, tint = Vector3(1.05, 1.03, .98)}); var near: Array[Mesh] = [_dry_wall(true)]; var plain: Array[Mesh] = [_dry_wall(false)]; near[0].surface_set_material(0, wm); plain[0].surface_set_material(0, wm); _layer("walls", "walls:0", plain, 0, 620, false); _layer("walls", "walls:1", near, 0, 60)
	# billboards for everything further away
	var q := QuadMesh.new(); q.size = Vector2.ONE; var bb := mat("billboard", {atlas = load(P + F.atlas), near = 193.0, broad = tropic, size_a = F.size_a, size_b = F.size_b, give_a = Vector3(F.give[0], F.give[1], F.give[2]) if F.has("give") else Vector3.ONE, give_b = Vector3(F.give[3], F.give[4], F.give[5]) if F.has("give") else Vector3.ONE}); var buf := _bytes("billboards.bin").to_float32_array(); var idx := _bytes("billboards.idx").to_int32_array()
	for c in idx.size() - 1:
		if idx[c + 1] > idx[c]:
			var o := _multi(q, buf.slice(idx[c] * 16, idx[c + 1] * 16), true); boards.append(o); o.material_override = bb; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.extra_cull_margin = 26

## Two metres of dry stone wall: courses of loose stones and a row of slabs on edge; or just its bulk for the distance.
func _dry_wall(full: bool) -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); Island.block(st, Transform3D(), -.5, 1.02 if full else 1.12, Vector2(.96, .27), Vector2(.95, .16)); if not full: return st.commit()
	var r := RandomNumberGenerator.new(); r.seed = 17
	for e: float in [-1.0, 1.0]:
		var y := -.12
		for c in 6:
			var hh := r.randf_range(.15, .22); var x := -.98 - r.randf() * .15
			while x < .92: var w := r.randf_range(.16, .42); var o := Transform3D(Basis(Vector3(0, 0, 1), r.randf_range(-.06, .06)) * Basis(Vector3.UP, r.randf_range(-.12, .12)), Vector3(x + w * .5, y, e * (.25 - .10 * y))); Island.block(st, o, .0, hh * .96, Vector2(w * .49, r.randf_range(.07, .13)), Vector2(w * .44, .06)); x += w
			y += hh
	var x := -.96
	while x < .94: var w := r.randf_range(.07, .13); Island.block(st, Transform3D(Basis(Vector3(0, 0, 1), r.randf_range(-.28, -.08)), Vector3(x + w * .5, .98, 0)), 0, r.randf_range(.24, .36), Vector2(w * .5, .22), Vector2(w * .42, .15)); x += w + .012
	return st.commit()

func _rock(base: String, moss: float, tint := Vector3.ONE) -> ShaderMaterial:
	return mat("rock", {tex = load(base + ".jpg"), nrm = load(base + "_n.jpg"), arm = load(base + "_arm.jpg"), moss = moss, tint = tint})

func _multi(mesh: Mesh, buf: PackedFloat32Array, custom := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = buf.size() / (16 if custom else 12); mm.buffer = buf
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(o); return o

func _grass() -> void:
	var s := meshes_of("res://assets/plants/small.glb")
	#        mesh, period, spacing, ring, kind, seed, patch scale, patch range
	var sets := [
		["grass_near0", 44.0, .46, Vector2(-9, 21), 0, 0.0, 0.0, Vector2.ZERO], ["grass_near1", 44.0, .80, Vector2(-9, 21), 0, 3.0, 0.0, Vector2.ZERO],
		["grass_mid", 130.0, 1.0, Vector2(17, 62), 0, 1.0, 0.0, Vector2.ZERO], ["grass_far", 420.0, 3.0, Vector2(54, 205), 0, 2.0, 0.0, Vector2.ZERO],
		["lupine0", 150.0, 1.15, Vector2(-9, 74), 1, 11.0, .016, Vector2(.55, .66)], ["lupine1", 190.0, 2.0, Vector2(-9, 94), 1, 11.0, .016, Vector2(.52, .62)],
		["daisy", 76.0, 1.0, Vector2(-9, 37), 2, 21.0, .03, Vector2(.42, .60)], ["yellow", 76.0, 1.1, Vector2(-9, 37), 2, 31.0, .024, Vector2(.46, .62)],
		["poppy", 90.0, 1.3, Vector2(-9, 44), 2, 41.0, .018, Vector2(.52, .66)], ["blue", 60.0, 1.1, Vector2(-9, 29), 2, 51.0, .03, Vector2(.46, .62)],
		["pampas0", 170.0, 1.5, Vector2(-9, 84), 3, 61.0, .012, Vector2(.57, .68)], ["pampas1", 230.0, 2.4, Vector2(-9, 114), 3, 61.0, .012, Vector2(.55, .66)],
		["lupine0", 96.0, .50, Vector2(-9, 46), 4, 71.0, 0.0, Vector2.ZERO], ["lupine1", 160.0, .80, Vector2(38, 78), 4, 72.0, 0.0, Vector2.ZERO], ["poppy", 60.0, .29, Vector2(-9, 38), 5, 73.0, 0.0, Vector2.ZERO], ["poppy", 150.0, .55, Vector2(32, 73), 5, 74.0, 0.0, Vector2.ZERO]]
	if mild: var some: Array = {tropics = ["yellow", "poppy"], america = ["yellow", "poppy", "lupine0", "lupine1"], isles = ["yellow", "daisy", "blue"]}[place]; sets = sets.filter(func(g: Array) -> bool: return g[4] == 0 or g[0] in some and g[4] < 3) # no lupines, pampas or flower fields there
	for g in sets: # each carpet is K x K tiles sharing one MultiMesh; stream() keeps them around the camera so the GPU can cull tiles
		var n := int(g[1] / g[2] / K); var tile: float = n * g[2]; var buf := PackedFloat32Array(); buf.resize(n * n * 12); var r := RandomNumberGenerator.new(); r.seed = int(g[5]) + 7; var k := 0
		for j in n:
			for i in n:
				var a := r.randf() * TAU; var c := cos(a); var d := sin(a)
				buf[k] = c; buf[k + 2] = d; buf[k + 3] = (i + .5) * g[2] - tile * .5; buf[k + 5] = 1.0; buf[k + 8] = -d; buf[k + 10] = c; buf[k + 11] = (j + .5) * g[2] - tile * .5; k += 12
		var m := mat("grass", {spacing = g[2], ring = g[3], kind = g[4], seed = g[5], patch_scale = g[6], patch = g[7]}); var first := _multi(s[g[0]], buf); var nodes: Array[MultiMeshInstance3D] = [first]
		for i in K * K - 1: var o := MultiMeshInstance3D.new(); o.multimesh = first.multimesh; add_child(o); nodes.append(o)
		for o in nodes: o.layers = 4; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		carpets.append({nodes = nodes, tile = tile, ring = g[3]})

const K := 6
var carpets: Array[Dictionary] = []
func _carpet(eye: Vector3) -> void:
	for c in carpets:
		var t: float = c.tile; var per := t * K; var half := t * .71
		for i in K * K:
			var x := (i % K) * t; var z := (i / K) * t; x += roundf((eye.x - x) / per) * per; z += roundf((eye.z - z) / per) * per
			var o: MultiMeshInstance3D = c.nodes[i]; var d := Vector2(x - eye.x, z - eye.z).length(); o.visible = d - half < c.ring.y and d + half > c.ring.x - 5.0 and maxf(absf(x), absf(z)) < HALF + t
			if o.visible and (o.position.x != x or o.position.z != z or o.position.y == 0.0):
				var lo := 1e9; var hi := -1e9
				for a in 9: var h := height(x + (a % 3 - 1) * t * .5, z + (a / 3 - 1) * t * .5); lo = minf(lo, h); hi = maxf(hi, h)
				o.position = Vector3(x, .001, z); o.custom_aabb = AABB(Vector3(-t * .6, lo - 3, -t * .6), Vector3(t * 1.2, hi - lo + 7, t * 1.2))

func _landmarks() -> void:
	var st := meshes_of("res://assets/rocks/stones.glb"); var m := mat("rock", {alb = alb, nra = nra, triplanar = true, moss = .75, tint = Vector3(1.15, 1.05, .9)}); var g := poi("gate")
	var put := func(k: int, at: Vector3, basis: Basis) -> void:
		var b := StaticBody3D.new(); b.transform = Transform3D(basis, at); var o := MeshInstance3D.new(); o.mesh = st["stone%d" % k]; o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_STATIC; b.add_child(o)
		var c := CollisionShape3D.new(); c.shape = o.mesh.create_convex_shape(true, true); b.add_child(c); add_child(b)
	# The gate frames the bay; the trail runs between its pillars.
	var ax := Vector3(-.17, 0, 1).normalized(); var yaw := atan2(ax.x, ax.z) + PI / 2; var gy := height(g.x, g.z)
	for sd in [-1, 1]:
		var p: Vector3 = g + ax * 4.3 * sd; put.call(0 if sd < 0 else 1, Vector3(p.x, height(p.x, p.z) + 4.3, p.z), Basis(Vector3.UP, yaw + (.2 if sd > 0 else 0.0)) * Basis(Vector3(0, 0, 1), .05 * sd))
	put.call(2, Vector3(g.x, gy + 9.9, g.z), Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), PI / 2 + .03) * Basis(Vector3.UP, .5))
	for i in 9:
		var a := (i + .5) / 9.0 * TAU; var p := g + Vector3(cos(a), 0, sin(a)) * (17.0 + 2.0 * sin(i * 2.7))
		if info.trails.any(func(tr: Array) -> bool: return tr.any(func(q: Array) -> bool: return Vector2(q[0] - p.x, q[1] - p.z).length() < 8.0)): continue
		put.call(3 + i % 3, Vector3(p.x, height(p.x, p.z) + 1.0, p.z), Basis(Vector3.UP, i * 1.9) * Basis(Vector3(1, 0, 0), .12 * sin(i * 3.1)))

var paved := {} # 4 m cells -> points of the asphalt road near them
func on_road(x: float, z: float) -> bool:
	for p: Vector3 in paved.get(Vector2i(floori(x / 4), floori(z / 4)), []): if Vector2(p.x - x, p.z - z).length() < 3.6: return true
	return false

## Asphalt laid over the bed that gen_world.py prepared, with yellow snow posts along both sides.
func _roads() -> void:
	var m := mat("road", {alb = alb, nra = nra}); var post := PackedFloat32Array(); var top := PackedFloat32Array(); var near := {}
	for r in int(info.roads): # which road passes where, so that painted lines stop at a crossing
		var a := _bytes("road%d.bin" % r).to_float32_array()
		for i in range(0, a.size(), 3):
			var key := Vector2i(floori(a[i] / 8), floori(a[i + 1] / 8))
			if not near.has(key): near[key] = []
			near[key].append(Vector3(a[i], r, a[i + 1]))
	for r in int(info.roads):
		var a := _bytes("road%d.bin" % r).to_float32_array(); var n := a.size() / 3; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in n:
			var p := Vector3(a[i * 3], a[i * 3 + 2], a[i * 3 + 1]); var j := maxi(i - 2, 0); var k := mini(i + 2, n - 1); var d := Vector3(a[k * 3] - a[j * 3], 0, a[k * 3 + 1] - a[j * 3 + 1]).normalized(); var s := Vector3(-d.z, 0, d.x)
			for c in 7: var u := (c - 3) / 3.0; var q := p + s * u * 3.4; q.y = height(q.x, q.z) + .035; st.set_color(Color(_crossed(near, q, r), 0, 0)); st.set_uv(Vector2(u, i * 2.0)); st.set_normal(Vector3.UP); st.add_vertex(q)
			for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: var key := Vector2i(floori(p.x / 4) + dx, floori(p.z / 4) + dz); paved[key] = paved.get(key, []); paved[key].append(p)
			if i > 0: for c in 6: var q := i * 7 + c; for v: int in [q - 7, q + 1, q - 6, q - 7, q, q + 1]: st.add_index(v)
			if i % 13 == 6 and not mild:
				for e: float in [-1.0, 1.0]: var q := p + s * e * 4.3; q.y = height(q.x, q.z); post.append_array([1, 0, 0, q.x, 0, 1, 0, q.y + .42, 0, 0, 1, q.z]); top.append_array([1, 0, 0, q.x, 0, 1, 0, q.y + .82, 0, 0, 1, q.z])
		var o := _still(st.commit(), m); o.custom_aabb = o.mesh.get_aabb().grow(6)
	if mild: return
	for q: Array in [[post, Vector3(.10, 1.05, .10), Color(.85, .46, .02), 0.0], [top, Vector3(.106, .11, .106), Color(.9, .9, .88), .25]]:
		var b := BoxMesh.new(); b.size = q[1]; var pm := StandardMaterial3D.new(); pm.albedo_color = q[2]; pm.roughness = .55; pm.emission_enabled = q[3] > 0; pm.emission = q[2]; pm.emission_energy_multiplier = q[3]; var o := _multi(b, q[0]); o.material_override = pm

## 1 where another road covers this point, 0 a little way off.
func _crossed(near: Dictionary, q: Vector3, own: int) -> float:
	var best := 1e9; var c := Vector2i(floori(q.x / 8), floori(q.z / 8))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for p: Vector3 in near.get(c + Vector2i(dx, dz), []):
				if int(p.y) != own: best = minf(best, Vector2(p.x - q.x, p.z - q.z).length())
	return 1.0 - smoothstep(3.6, 4.6, best)

## Basalt columns and sea stacks.
func _columns() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := i * TAU / 6 + .5236; var b := a + TAU / 6; var p := Vector3(cos(a), 0, sin(a)); var q := Vector3(cos(b), 0, sin(b)); var n := (p + q).normalized(); var up := Vector3.UP
		for t in [[p, q, q + up, n], [p, q + up, p + up, n], [up, p + up, q + up, up]]:
			for v in 3: st.set_normal(t[3]); st.add_vertex(t[v])
	var buf := _bytes("columns.bin").to_float32_array(); var rockm := mat("rock", {alb = alb, nra = nra, triplanar = true, moss = .55, tint = Vector3(.62, .64, .68), column = true}); var cols := _multi(st.commit(), buf); cols.material_override = rockm
	for i in range(0, buf.size(), 12): # the seaside columns can be reached by car
		if buf[i + 3] < 900 or buf[i + 7] < -1.5: continue
		var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = buf[i]; cy.height = buf[i + 5]; c.shape = cy; b.position = Vector3(buf[i + 3], buf[i + 7] + buf[i + 5] * .5, buf[i + 11]); b.add_child(c); add_child(b)

## A parabola from the lip to the pool, in three layers.
func _waterfall() -> void:
	var f: Array = info.fall; fall_at = Vector3(f[0], f[3], f[4] + 1.0); var top := Vector3(f[0], f[1] + .1, f[2] - 1.5); var drop: float = f[1] - f[3]
	for l in 3:
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var w := 3.0 + l * .35; var pt := func(u: float, v: float) -> Vector3: return Vector3(top.x + (u - .5) * 2.0 * w * (1.0 + v * .5), top.y - drop * v * v - .15 * v, top.z + 1.5 + v * (7.0 + l * .7) + (.6 * cos((u - .5) * 3.0)))
		for j in 24:
			for i in 8:
				for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: var u: float = (i + c[0]) / 8.0; var v: float = (j + c[1]) / 24.0; s.set_uv(Vector2(u, v * v)); s.set_normal(Vector3(0, .25, 1).normalized()); s.add_vertex(pt.call(u, v))
		_still(s.commit(), mat("fall", {layer = float(l), speed = 1.0 + l * .12}))
	fall_at.z = top.z + 8.5
	var ps := GPUParticles3D.new(); ps.amount = 130; ps.lifetime = 5.5; ps.preprocess = 5; ps.position = fall_at + Vector3(0, 1, 0); ps.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 60, 80)); var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(4, .5, 2.5); pm.direction = Vector3(0, 1, .6); pm.spread = 40; pm.initial_velocity_min = 2.0; pm.initial_velocity_max = 5.5; pm.gravity = Vector3(.3, -.5, .3); pm.scale_min = 4; pm.scale_max = 10
	var fade := Gradient.new(); fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, .16), Color(1, 1, 1, 0)]); fade.offsets = PackedFloat32Array([0, .25, 1]); var gt := GradientTexture1D.new(); gt.gradient = fade; pm.color_ramp = gt; ps.process_material = pm
	var gr := Gradient.new(); gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); var puff := GradientTexture2D.new(); puff.gradient = gr; puff.fill = GradientTexture2D.FILL_RADIAL; puff.fill_from = Vector2(.5, .5); puff.fill_to = Vector2(.5, 0)
	var sm := StandardMaterial3D.new(); sm.albedo_texture = puff; sm.albedo_color = Color(.86, .91, .94); sm.vertex_color_use_as_albedo = true; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.proximity_fade_enabled = true; sm.proximity_fade_distance = 2.0; sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; var qm := QuadMesh.new(); qm.material = sm; ps.draw_pass_1 = qm; ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(ps)

## Scanned boulders squashed, sharpened and re-shaded as glacier ice, drifting in the lake.
func _icebergs() -> void:
	var rk := meshes_of("res://assets/rocks/rocks.glb"); var names := ["boulder0", "nama0", "mossb4", "mossa3"]; var r := RandomNumberGenerator.new(); r.seed = 12; var im := mat("ice"); var lv: float = info.lake.level
	for i in 70:
		var a := r.randf() * TAU; var q := sqrt(r.randf()) * .86; var x: float = info.lake.x + cos(a) * q * 330 - 40; var z: float = info.lake.z + sin(a) * q * 215; if height(x, z) > lv - 1.2: continue
		var s := pow(r.randf(), 2.4) * 9.0 + .8; var o := MeshInstance3D.new(); o.mesh = rk[names[i % 4]]; var bb := o.mesh.get_aabb(); s /= maxf(bb.size.x, bb.size.z) * .5; o.material_override = im; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var bas := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3(1, 0, 0), r.randf_range(-.35, .35)); o.transform = Transform3D(bas.scaled_local(Vector3(s, s * r.randf_range(.7, 1.25), s)), Vector3(x, lv - s * bb.size.y * .18, z)); add_child(o)
var fall_at := Vector3.ZERO

func stream(eye: Vector3, budget: int) -> void:
	_carpet(eye)
	var cx := int((eye.x + HALF) / CHUNK); var cz := int((eye.z + HALF) / CHUNK)
	for l in layers:
		var r := int(ceil(l.r1 / CHUNK)) + 1
		for key: int in l.live.keys():
			var d := _cdist(eye, key)
			if d > l.r1 + 30.0 or d + 91.0 < l.r0 - 25.0:
				for o in l.live[key]: o.queue_free()
				l.live.erase(key)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var x := cx + dx; var z := cz + dz
				if x < 0 or z < 0 or x >= NC or z >= NC: continue
				var key := z * NC + x
				if l.live.has(key): continue
				var d := _cdist(eye, key)
				if d > l.r1 or d + 91.0 < l.r0: continue
				var made: Array[Node3D] = []
				for k in l.kinds:
					var a := l.idx[key * l.kinds + k]; var b := l.idx[key * l.kinds + k + 1]
					if b > a:
						var o := _multi(l.meshes[k], l.buf.slice(a * 12, b * 12)); o.extra_cull_margin = 3.0
						if not l.shadow: o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						made.append(o)
				l.live[key] = made
				if not made.is_empty(): budget -= 1
				if budget <= 0: return

func _cdist(e: Vector3, key: int) -> float: # distance to the chunk square
	var x := (key % NC) * CHUNK - HALF; var z := (key / NC) * CHUNK - HALF
	return Vector2(maxf(maxf(x - e.x, e.x - x - CHUNK), 0), maxf(maxf(z - e.z, e.z - z - CHUNK), 0)).length()

## Collision exists only around the car: height field, tree trunks and rocks.
func collide(at: Vector3, limit := 1000) -> void:
	for key: int in solid.keys():
		if _cdist(at, key) > 70.0: solid[key].queue_free(); solid.erase(key)
	var cx := int((at.x + HALF) / CHUNK); var cz := int((at.z + HALF) / CHUNK)
	for z in range(maxi(cz - 1, 0), mini(cz + 2, NC)):
		for x in range(maxi(cx - 1, 0), mini(cx + 2, NC)):
			var key := z * NC + x
			if solid.has(key) or _cdist(at, key) > 40.0: continue
			var b := StaticBody3D.new(); var o := Vector3(x * CHUNK - HALF + 32, 0, z * CHUNK - HALF + 32); b.position = o; var hm := HeightMapShape3D.new(); hm.map_width = 65; hm.map_depth = 65; var d := PackedFloat32Array()
			for j in 65:
				var row := mini(z * 64 + j, N - 1) * N + x * 64; d.append_array(heights.slice(row, row + (65 if x < NC - 1 else 64))); if x == NC - 1: d.append(d[-1]) # the last column has no neighbour
			hm.map_data = d; var c := CollisionShape3D.new(); c.shape = hm; b.add_child(c)
			for l in layers:
				if l.name in ["trees:0", "lone:0", "palms:0", "rocks:0", "logs:0", "walls:0"]:
					for i in range(l.idx[key * l.kinds], l.idx[(key + 1) * l.kinds]):
						var k := i * 12; var q := l.buf; var t := Transform3D(Vector3(q[k], q[k + 4], q[k + 8]), Vector3(q[k + 1], q[k + 5], q[k + 9]), Vector3(q[k + 2], q[k + 6], q[k + 10]), Vector3(q[k + 3], q[k + 7], q[k + 11]) - o); var s := t.basis.x.length(); var e := CollisionShape3D.new()
						if l.name == "walls:0": var bs := BoxShape3D.new(); bs.size = Vector3(1.9, 1.5, .5); e.shape = bs; e.transform = Transform3D(t.basis.orthonormalized(), t.origin + Vector3(0, .5, 0))
						elif l.name == "rocks:0":
							if s < .3: continue
							var kind := 0
							while i >= l.idx[key * 8 + kind + 1]: kind += 1
							e.shape = _scaled(rock_shapes[kind], s); e.transform = Transform3D(t.basis.orthonormalized(), t.origin)
						elif l.name == "logs:0":
							if i >= l.idx[key * 2 + 1]: continue
							var cap := CapsuleShape3D.new(); cap.radius = .14 * s; cap.height = 3.0 * s; e.shape = cap; e.transform = Transform3D(t.basis.orthonormalized() * Basis(Vector3(0, 0, 1), PI / 2), t.origin + Vector3(0, .14 * s, 0))
						else:
							var th := .21; if l.name != "palms:0": var kd := 0; while i >= l.idx[key * l.kinds + kd + 1]: kd += 1; th = girth[kd]
							var cy := CylinderShape3D.new(); cy.radius = maxf(th * s, .02); cy.height = 6.0; if s < .05: continue
							e.shape = cy; e.position = t.origin + Vector3(0, 3, 0); e.set_meta("tree", [l.name.get_slice(":", 0), key, i]); e.set_meta("scale", s); e.set_meta("hard", s * th / .21)
						b.add_child(e)
			add_child(b); solid[key] = b
			limit -= 1
			if limit <= 0: return

var girth := [.21, .21, .21, .21, .21, .21] # radius of the trunks, m
var boards: Array[MultiMeshInstance3D] = [] # far pictures of the trees
var fallen: Array[RigidBody3D] = []
signal felled(at: Vector3, size: float, conifer: bool)
signal landed(at: Vector3, size: float)

## Breaks the tree behind a trunk shape: the standing one disappears from every level of detail and a loose one falls over.
func fell(shape: CollisionShape3D, v: Vector3, car: Vehicle) -> void:
	if not is_instance_valid(shape): return
	var id: Array = shape.get_meta("tree"); var s: float = shape.get_meta("scale"); var key: int = id[1]; var i: int = id[2]; var at := Transform3D(); var kind := 0; var ms: Array[Mesh] = []; shape.disabled = true
	for l in layers:
		if l.name.get_slice(":", 0) != id[0]: continue
		kind = 0
		while i >= l.idx[key * l.kinds + kind + 1]: kind += 1
		var k := i * 12
		if l.buf[k] != 0.0 or l.buf[k + 8] != 0.0: at = Transform3D(Vector3(l.buf[k], l.buf[k + 4], l.buf[k + 8]), Vector3(l.buf[k + 1], l.buf[k + 5], l.buf[k + 9]), Vector3(l.buf[k + 2], l.buf[k + 6], l.buf[k + 10]), Vector3(l.buf[k + 3], l.buf[k + 7], l.buf[k + 11]))
		ms.append(l.meshes[kind]) # the levels of detail share one buffer, so only the first pass still finds the size
		for j in [0, 1, 2, 4, 5, 6, 8, 9, 10]: l.buf[k + j] = 0.0
		if l.live.has(key):
			var nth := 0
			for j in kind: if l.idx[key * l.kinds + j + 1] > l.idx[key * l.kinds + j]: nth += 1
			(l.live[key][nth] as MultiMeshInstance3D).multimesh.set_instance_transform(i - l.idx[key * l.kinds + kind], Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), at.origin))
	for o in boards:
		if not o.get_aabb().grow(4).has_point(at.origin): continue
		for j in o.multimesh.instance_count:
			var b := o.multimesh.get_instance_transform(j); if Vector2(b.origin.x - at.origin.x, b.origin.z - at.origin.z).length() < .3: o.multimesh.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), b.origin))
	var tall: float = ms[0].get_aabb().end.y * s; var rb := RigidBody3D.new(); rb.mass = 130.0 * s * s; rb.collision_layer = 4; rb.collision_mask = 1; rb.angular_damp = .35; rb.linear_damp = .25; rb.continuous_cd = true
	var pm := PhysicsMaterial.new(); pm.friction = .9; pm.bounce = .02; rb.physics_material_override = pm
	for m in ms: var o := MeshInstance3D.new(); o.mesh = m; o.transform = Transform3D(at.basis, Vector3(0, -.35 * s, 0)); o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.extra_cull_margin = 3; rb.add_child(o)
	for p: Array in [[.15 * s, tall * .62, tall * .33], [.55 * s, tall * .40, tall * .70]]: var c := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = p[0]; cap.height = p[1]; c.shape = cap; c.position.y = p[2]; rb.add_child(c)
	add_child(rb); rb.global_position = at.origin + Vector3(0, .35 * s, 0); rb.add_collision_exception_with(car); rb.set_meta("near", car); rb.set_meta("tall", tall); fallen.append(rb)
	# it goes over ahead and to the side the car did not hit, so the way stays free
	var f := Vector3(v.x, 0, v.z).normalized(); var side := signf((at.origin - car.global_position).cross(f).y); if side == 0: side = 1.0
	f = f.rotated(Vector3.UP, -side * .75); rb.angular_velocity = Vector3.UP.cross(f) * (.55 + minf(v.length() * .035, .6)); rb.linear_velocity = f * minf(v.length() * .12, 1.6)
	var st := _still(stump, stump_mat, at.origin - Vector3(0, .05, 0), true); st.scale = Vector3(.42, .9, .42) * s; st.visibility_range_end = 160; stumps.append(st)
	if fallen.size() > 10: fallen.pop_front().queue_free()
	if stumps.size() > 60: stumps.pop_front().queue_free()
	if car.winch and car.anchor.distance_to(at.origin) < 2.0: car.winch = false
	felled.emit(at.origin, s, id[0] != "palms" and kind < 3)

var stump: Mesh
var stump_mat: Material
var stumps: Array[MeshInstance3D] = []
func _physics_process(_dt: float) -> void:
	for rb in fallen:
		if rb.has_meta("down"):
			if rb.has_meta("near"): # solid for the car once it is clear of the trunk
				var c: Vehicle = rb.get_meta("near"); var a := rb.global_position; var b := a + rb.global_basis.y * float(rb.get_meta("tall"))
				if Geometry3D.get_closest_point_to_segment(c.global_position, a, b).distance_to(c.global_position) > 3.6: rb.remove_collision_exception_with(c); rb.remove_meta("near"); rb.collision_layer = 2
			continue
		var tilt := rb.global_basis.y.y
		if tilt < .28 or rb.sleeping: rb.set_meta("down", true); landed.emit(rb.global_position + rb.global_basis.y * 5.0, 1.0)

func _scaled(s: ConvexPolygonShape3D, k: float) -> ConvexPolygonShape3D:
	var c := ConvexPolygonShape3D.new(); var p := s.points
	for i in p.size(): p[i] *= k
	c.points = p; return c

# ------------------------------------------------------------------ tyre tracks (toroidal 128 m window)
## One contact patch: a tread pattern laid along `dir`, `along` metres travelled so lugs line up between steps.
func stamp(p: Vector3, amount: float, width: float, dir := Vector2(0, 1), along := 0.0) -> void:
	var u := p.x * TPX; var v := p.z * TPX; var hw := width * .5; var hl := .12; var r := int(ceil(maxf(hw, hl) * TPX * 1.3))
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var x := floori(u) + i; var y := floori(v) + j; var q := Vector2((x + .5 - u) / TPX, (y + .5 - v) / TPX); var a := q.dot(dir); var s := q.x * dir.y - q.y * dir.x
			if absf(a) > hl or absf(s) > hw * 1.25: continue
			var edge := clampf((hw * 1.25 - absf(s)) / (hw * .4), 0, 1); var lug := .5 + .5 * sin((along + a) * 39.0 + (PI if s > 0 else 0.0) + absf(s) * 9.0)
			var d := amount * edge * lerpf(.58, 1.0, smoothstep(.25, .75, lug)) * (1.0 if absf(s) > .018 else .7); var m := posmod(x, TN); var n := posmod(y, TN)
			if track_img.get_pixel(m, n).r < d: track_img.set_pixel(m, n, Color(d, 0, 0))
	track_dirty = true

## How deeply the ground is pressed in at a point, 0..1.
func track(x: float, z: float) -> float: return track_img.get_pixel(posmod(floori(x * TPX), TN), posmod(floori(z * TPX), TN)).r

func tracks_update(at: Vector3) -> void:
	var o := Vector3(roundf(at.x), 0, roundf(at.z)) - Vector3(10, 0, 10)
	if fine_node.position != o: fine_node.position = o; for q: ShaderMaterial in [fine_mat, coarse_mat]: q.set_shader_parameter("patch_at", Vector3(o.x + 10, o.z + 10, 10))
	var cw := TN / 32; var cm := cw / TPX; var c := Vector2i(floori(at.x / cm), floori(at.z / cm))
	if c != track_cell: # clear the strip that is about to wrap around in front of the car
		track_img.fill_rect(Rect2i(posmod(c.x + 16, 32) * cw, 0, cw, TN), Color.BLACK); track_img.fill_rect(Rect2i(0, posmod(c.y + 16, 32) * cw, TN, cw), Color.BLACK)
		track_cell = c; track_dirty = true
	if track_dirty and Engine.get_process_frames() != track_frame and (not OS.has_feature("web") or Time.get_ticks_msec() - track_ms > 150):
		track_ms = Time.get_ticks_msec()
		track_tex.update(track_img); track_dirty = false; track_frame = Engine.get_process_frames()
var track_frame := -1
var track_ms := 0
