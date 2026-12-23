class_name Places extends Node3D
## The living parts of the special places: hot springs, the geyser, the volcano and the ice cave. The ground under them comes from tools/gen_world.py.
var world: World
var weather: Weather
var sound: Sound
var car: Vehicle
var geyser := Vector3.ZERO
var crater := Vector3.ZERO
var burst_t := 25.0        # seconds to the next eruption, negative while it lasts
var jet: GPUParticles3D
var cloud: GPUParticles3D
var smoke: GPUParticles3D
var embers: GPUParticles3D
var steam: Array[GPUParticles3D] = []
var lamps: Array[OmniLight3D] = []
var cave_mat: ShaderMaterial
var cave := PackedFloat32Array()
var hiss := AudioStreamPlayer3D.new()
var rumble := AudioStreamPlayer3D.new()
const ROW := 15            # floats per metre of cave: x, z, floor, 12 heights of the ice above
const LAST := 24.0         # how long an eruption lasts, s
signal erupted(near: bool)

func build() -> void:
	var ice := world.info.has("geyser"); if ice: var g: Array = world.info.geyser; geyser = Vector3(g[0], g[1], g[2])
	if World.place == "isles": # low cloud that breaks on the high cliffs
		for i in 7:
			var z := -330.0 + i * 125.0; var x := -1900.0; while world.height(x, z) < 60.0 and x < -900.0: x += 8.0
			var p := _puffs(16, 46.0, Vector3(x - 55.0, 105.0 + 22.0 * sin(i * 2.1), z), 62.0, Vector2(.05, .35), Vector2(38, 95), Color(.93, .95, .97, .13), 2600); (p.process_material as ParticleProcessMaterial).gravity = Vector3(.035, .004, .01)
	if not world.info.has("volcano"): return
	var v: Array = world.info.volcano; crater = Vector3(v[0], v[1], v[2])
	for s: Array in world.info.get("springs", []):
		var m := PlaneMesh.new(); m.size = Vector2.ONE * float(s[3]) * 2.5; m.subdivide_depth = 2; m.subdivide_width = 2; var o := world._still(m, world.mat("spring"), Vector3(s[0], s[1], s[2])); o.visibility_range_end = 1400
		steam.append(_puffs(int(clampf(s[3] * 2.2, 14, 46)), 7.0, Vector3(s[0], s[1], s[2]), float(s[3]) * .75, Vector2(.5, 1.3), Vector2(3.0, 9.0), Color(.93, .95, .97, .10), 420))
	if ice: _jets()
	smoke = _puffs(70, 26.0, crater + Vector3(0, 6, 0), 32.0, Vector2(4, 8), Vector2(38, 130), Color(.30, .28, .27, .20), 6000); (smoke.process_material as ParticleProcessMaterial).gravity = Vector3(.35, .10, -.12)
	embers = _puffs(120, 5.0, crater, 34.0, Vector2(6, 17), Vector2(.10, .28), Color(1, .42, .08, 1), 700); var em: ParticleProcessMaterial = embers.process_material; em.gravity = Vector3(0, -3.5, 0); em.spread = 25; var ms: StandardMaterial3D = (embers.draw_pass_1 as QuadMesh).material; ms.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ms.albedo_color = Color(6, 1.6, .25); ms.proximity_fade_enabled = false
	var path: Array = world.info.lava_path
	for i in path.size() + 1:
		var l := OmniLight3D.new(); l.light_color = Color(1, .30, .06); l.omni_range = 165.0 if i == 0 else 46.0; l.omni_attenuation = 1.3; l.shadow_enabled = false; l.distance_fade_enabled = true; l.distance_fade_begin = 1500 if i == 0 else 500; l.distance_fade_length = 300; add_child(l); lamps.append(l)
		l.position = crater + Vector3(0, 22, 0) if i == 0 else Vector3(path[i - 1][0], path[i - 1][1] + 6.0, path[i - 1][2])
	if ice: _cave(); _stakes()
	_lookout()
	if ice: hiss.stream = sound._looped("geyser"); hiss.unit_size = 24; hiss.max_distance = 700; hiss.position = geyser + Vector3(0, 3, 0); add_child(hiss); hiss.play()
	rumble.stream = sound._looped("lava"); rumble.unit_size = 60; rumble.max_distance = 900; rumble.position = crater; add_child(rumble); rumble.play()

func _jets() -> void:
	cloud = _puffs(90, 8.0, geyser + Vector3(0, 6, 0), 1.0, Vector2(5, 11), Vector2(4, 15), Color(.95, .96, .98, .5), 1500); cloud.emitting = false
	jet = _puffs(700, 3.4, geyser + Vector3(0, .6, 0), .35, Vector2(15, 23), Vector2(.7, 3.4), Color(.96, .98, 1.0, .9), 900); jet.emitting = false; var jm: ParticleProcessMaterial = jet.process_material; jm.gravity = Vector3(0, -9.8, 0); jm.spread = 5; jm.damping_min = .2; jm.damping_max = .8

## Yellow stakes with a reflecting band on both sides of the trails above the snow line, where the ground hides the way.
var stakes := PackedVector3Array()
func _stakes() -> void:
	var T: Array = world.info.trails; var cells := {}
	for t: Array in T: for q: Array in t: var k := Vector2i(floori(q[0] / 16.0), floori(q[1] / 16.0)); cells[k] = cells.get(k, PackedVector2Array()); cells[k].append(Vector2(q[0], q[1]))
	var free := func(p: Vector2, r: float, others: Dictionary) -> bool:
		for i in range(-1, 2): for j in range(-1, 2): for o: Vector2 in others.get(Vector2i(floori(p.x / 16.0) + i, floori(p.y / 16.0) + j), PackedVector2Array()): if o.distance_to(p) < r: return false
		return true
	var put := {}
	for t: Array in T:
		var run := 0.0
		for i in range(1, t.size() - 1):
			var a := Vector2(t[i - 1][0], t[i - 1][1]); var b := Vector2(t[i][0], t[i][1]); run += a.distance_to(b); if run < 21.0: continue
			var n := (Vector2(t[i + 1][0], t[i + 1][1]) - a).normalized().orthogonal(); if world.height(b.x, b.y) < World.snow_line(b.x, b.y) - 15.0 or b.distance_to(Vector2(crater.x, crater.z)) < 260.0: continue
			run = 0.0
			for s: float in [-1.0, 1.0]:
				var p := b + n * s * 5.2; if not free.call(p, 4.4, cells) or not free.call(p, 9.0, put): continue
				var k := Vector2i(floori(p.x / 16.0), floori(p.y / 16.0)); if not put.has(k): put[k] = PackedVector2Array()
				put[k].append(p); stakes.append(Vector3(p.x, world.height(p.x, p.y), p.y))
	var tint := func(c: Color, glow: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = .6; m.emission_enabled = glow > 0; m.emission = c; m.emission_energy_multiplier = glow; return m
	for part: Array in [[2.3, .055, .95, Color(.93, .66, .04), 0.0], [.22, .062, 1.85, Color(.95, .12, .05), .35]]:
		var c := CylinderMesh.new(); c.height = part[0]; c.top_radius = part[1]; c.bottom_radius = part[1]; c.radial_segments = 8; c.rings = 1; c.material = tint.call(part[3], part[4]); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = c; mm.instance_count = stakes.size()
		for i in stakes.size(): mm.set_instance_transform(i, Transform3D(Basis(), stakes[i] + Vector3.UP * part[2]))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; add_child(o)

## The viewpoint on the crater rim: a low wall of boulders (their colliders reach higher, so nothing jumps over) keeps cars out of the lava, and a few flat stones to sit on.
func _lookout() -> void:
	var L: Dictionary = world.info.lookout; var rk := world.meshes_of("res://assets/rocks/rocks.glb"); var kinds := ["mossa0", "mossa1", "mossb4", "boulder0"]; var r := RandomNumberGenerator.new(); r.seed = 5; var mats := {}
	var put := func(a: float, d: float, s: Vector3) -> void:
		var k: String = kinds[r.randi() % 4]; var mesh: Mesh = rk[k]; var size := mesh.get_aabb().size; var f := maxf(size.x, size.z); var x := crater.x + cos(a) * d; var z := crater.z + sin(a) * d; if not mats.has(k): mats[k] = world._rock("res://assets/rocks/" + k.substr(0, k.length() - 1), 0.0, Vector3(.55, .52, .52))
		var b := StaticBody3D.new(); var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = mats[k]; o.scale = Vector3(s.x / f, s.y / size.y, s.z / f); o.position = -mesh.get_aabb().get_center() * o.scale; o.visibility_range_end = 700; b.add_child(o)
		var c := CollisionShape3D.new(); var box := BoxShape3D.new(); var tall := s.y * 1.5 if s.y < .5 else 5.0; box.size = Vector3(s.x * .8, tall, s.z * .8); c.shape = box; c.position.y = (tall - s.y * 1.5) / 2; b.add_child(c); b.position = Vector3(x, world.height(x, z) + s.y * .30, z); b.rotation.y = -a + r.randf_range(-.25, .25) + PI / 2; add_child(b)
	var a0 := deg_to_rad(L.angle - L.half - 5.0); var a1 := deg_to_rad(L.angle + L.half + 3.0); var n := int((a1 - a0) * L.r0 / 2.1)
	for i in n + 1: put.call(lerpf(a0, a1, float(i) / n), L.r0 + 1.0 + r.randf_range(-.3, .3), Vector3(r.randf_range(1.6, 2.1), r.randf_range(.75, 1.0), r.randf_range(1.0, 1.4)))
	for i in 12: put.call(a0, L.r0 + 3.4 + i * 2.4, Vector3(1.9, r.randf_range(.8, 1.1), 1.3)) # the side towards the breach
	for i in 3: put.call(deg_to_rad(L.angle + 9.0 + i * 1.9), L.r0 + 4.2, Vector3(1.3, .42, .7)) # seats

func _puffs(n: int, life: float, at: Vector3, r: float, v: Vector2, size: Vector2, c: Color, seen: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = n; p.lifetime = life; p.preprocess = life; p.position = at; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_range_end = seen; var far := v.y * life + size.y; p.visibility_aabb = AABB(Vector3(-far, -30, -far), Vector3(far * 2, far + 40, far * 2)); p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = r; m.emission_shape_scale = Vector3(1, .02, 1); m.direction = Vector3.UP; m.spread = 14; m.initial_velocity_min = v.x; m.initial_velocity_max = v.y; m.gravity = Vector3(.25, .05, .1); m.angle_min = -180; m.angle_max = 180
	m.scale_min = size.y * .6; m.scale_max = size.y; var cv := Curve.new(); cv.add_point(Vector2(0, size.x / size.y)); cv.add_point(Vector2(1, 1)); var ct := CurveTexture.new(); ct.curve = cv; m.scale_curve = ct
	var gr := Gradient.new(); gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); gr.offsets = PackedFloat32Array([0, .15, 1]); var gt := GradientTexture1D.new(); gt.gradient = gr; m.color_ramp = gt; p.process_material = m
	var sm := StandardMaterial3D.new(); sm.albedo_texture = load("res://assets/fx/puff.png") if ResourceLoader.exists("res://assets/fx/puff.png") else _blob(); sm.albedo_color = c; sm.vertex_color_use_as_albedo = true; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.billboard_keep_scale = true; sm.proximity_fade_enabled = true; sm.proximity_fade_distance = 1.5; sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; sm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; sm.distance_fade_min_distance = .5; sm.distance_fade_max_distance = 6.0
	var q := QuadMesh.new(); q.material = sm; p.draw_pass_1 = q; add_child(p); return p

var blob: ImageTexture
func _blob() -> ImageTexture: # a ragged soft puff, so that steam does not look like discs
	if blob: return blob
	var n := FastNoiseLite.new(); n.frequency = .022; n.fractal_octaves = 5; n.seed = 4; var im := Image.create_empty(128, 128, true, Image.FORMAT_RGBA8)
	for y in 128: for x in 128: var r := Vector2(x - 63.5, y - 63.5).length() / 63.5; im.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, .15, r + n.get_noise_2d(x, y) * .75) * smoothstep(1.0, .8, r)))
	im.generate_mipmaps(); blob = ImageTexture.create_from_image(im); return blob

## The vault over the cut that gen_world.py made in the glacier, with the glacier's own surface on top.
func _cave() -> void:
	cave = world._bytes("cave.bin").to_float32_array(); var n := cave.size() / ROW; cave_mat = world.mat("cave"); var inn := SurfaceTool.new(); inn.begin(Mesh.PRIMITIVE_TRIANGLES); var top := SurfaceTool.new(); top.begin(Mesh.PRIMITIVE_TRIANGLES); var A := 16
	var rows: Array[int] = []; for i in n: if cave[i * ROW + 2] + 8.6 < minf(cave[i * ROW + 7], cave[i * ROW + 10]): rows.append(i)
	cave_from = rows[0]; cave_to = rows[-1]; var noise := FastNoiseLite.new(); noise.frequency = .055; noise.seed = 8
	var at := func(i: int) -> Vector3: return Vector3(cave[i * ROW], cave[i * ROW + 2], cave[i * ROW + 1])
	var side := func(i: int) -> Vector3: var d: Vector3 = at.call(mini(i + 2, n - 1)) - at.call(maxi(i - 2, 0)); return Vector3(d.z, 0, -d.x).normalized()
	var arch := func(i: int, k: int) -> Vector3:
		var a := PI * k / A; var q := 1.0 + .16 * noise.get_noise_3d(i, k * 3.0, 0); var mouth := 1.0 + .35 * World.ss(14, 0, minf(i - cave_from, cave_to - i)); return at.call(i) + side.call(i) * (-cos(a) * (6.1 if k in [0, A] else 6.1 * q)) + Vector3(0, -1.0 + sin(a) * 6.6 * q * mouth, 0)
	var roof := func(i: int, k: int) -> Vector3:
		var o := lerpf(-7.8, 7.8, float(k) / A); var u := (o + 11.0) / 2.0; var j := clampi(int(u), 0, 10); var p: Vector3 = at.call(i) + side.call(i) * o; p.y = lerpf(cave[i * ROW + 3 + j], cave[i * ROW + 4 + j], u - j) + .03; return p
	var quad := func(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Array, th: float) -> void: for q: int in [0, 1, 2, 0, 2, 3]: st.set_uv(uv[q]); st.set_color(Color(th, 0, 0)); st.add_vertex([a, b, c, d][q])
	for i in range(cave_from, cave_to):
		var th := clampf((cave[i * ROW + 8] - cave[i * ROW + 2] - 7.0) / 20.0, 0, 1)
		for k in A:
			var s := 19.0 / A; quad.call(inn, arch.call(i, k), arch.call(i + 1, k), arch.call(i + 1, k + 1), arch.call(i, k + 1), [Vector2(i, k * s), Vector2(i + 1, k * s), Vector2(i + 1, (k + 1) * s), Vector2(i, (k + 1) * s)], th)
			quad.call(top, roof.call(i, k), roof.call(i, k + 1), roof.call(i + 1, k + 1), roof.call(i + 1, k), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.0)
	for i in range(cave_from, cave_to): # drifted snow and ice rubble along the foot of the walls
		for e: float in [-1.0, 1.0]:
			var a: Vector3 = at.call(i); var b: Vector3 = at.call(i + 1); var u: Vector3 = side.call(i) * e; var w: Vector3 = side.call(i + 1) * e; var h0 := 1.3 + .6 * noise.get_noise_2d(i * 3.0, e * 50); var h1 := 1.3 + .6 * noise.get_noise_2d(i * 3.0 + 3.0, e * 50)
			var pts := [a + u * (4.7 + .5 * noise.get_noise_2d(i * 4.0, e * 90)) - Vector3(0, .2, 0), b + w * (4.7 + .5 * noise.get_noise_2d(i * 4.0 + 4.0, e * 90)) - Vector3(0, .2, 0), b + w * 6.3 + Vector3(0, h1, 0), a + u * 6.3 + Vector3(0, h0, 0)]; if e < 0: pts.reverse()
			quad.call(top, pts[3], pts[2], pts[1], pts[0], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.0)
	for e: int in [cave_from, cave_to]:
		for k in A: quad.call(inn, arch.call(e, k), arch.call(e, k + 1), roof.call(e, k + 1), roof.call(e, k), [Vector2(k, 0), Vector2(k + 1, 0), Vector2(k + 1, 5), Vector2(k, 5)], .15)
	inn.index(); inn.generate_normals(); top.index(); top.generate_normals(); var im := inn.commit(); var tm := top.commit()
	world._still(im, cave_mat, Vector3.ZERO, true); world._still(tm, world.mat("ice"), Vector3.ZERO, true)
	var b := StaticBody3D.new(); for m: ArrayMesh in [im, tm]: var c := CollisionShape3D.new(); var sh := m.create_trimesh_shape(); sh.backface_collision = true; c.shape = sh; b.add_child(c)
	add_child(b)
var cave_from := 0
var cave_to := 0

## Metres inside the ice cave, 0 when outside.
func roofed(p: Vector3) -> float:
	var best := 1e9; var at := -1
	for i in range(cave_from, cave_to, 4): var d := Vector2(cave[i * ROW] - p.x, cave[i * ROW + 1] - p.z).length_squared(); if d < best: best = d; at = i
	return float(mini(at - cave_from, cave_to - at)) + 1.0 if best < 49.0 and p.y < cave[at * ROW + 2] + 7.5 else 0.0

var glow := 0.0
var inside := 0.0
var geyser_v := 0.0
func _process(dt: float) -> void:
	var eye := weather.eye; if jet: _erupt(dt, eye)
	var cold := 1.0 + .6 * weather.night + (.5 if weather.season == 3 else 0.0); for s in steam: s.amount_ratio = clampf(.55 * cold, 0, 1)
	glow += dt; var dark := lerpf(.35, 1.0, weather.night) * (1.0 - .5 * weather.fog)
	for i in lamps.size(): lamps[i].light_energy = dark * (9.0 if i == 0 else 4.0) * (1.0 + .18 * sin(glow * 2.1 + i * 1.7) * sin(glow * .83 + i))
	if cave_mat == null: return
	inside = roofed(eye); weather.roof = inside > 0.0; cave_mat.set_shader_parameter("day", lerpf(.035, 1.0, smoothstep(-.10, .35, weather.sun_dir(weather.hour).y)))


func _erupt(dt: float, eye: Vector3) -> void:
	var near := eye.distance_to(geyser); burst_t -= dt; if near > 900 and burst_t < 4: burst_t = maxf(burst_t, 4.0) # it waits until someone is there to see it
	var on := burst_t < 0 and burst_t > -LAST; if on != jet.emitting: jet.emitting = on; cloud.emitting = on; if on: erupted.emit(near < 160)
	if on: var k := World.ss(0, -2.5, burst_t) * World.ss(-LAST, -LAST + 9.0, burst_t); jet.speed_scale = 1.0; (jet.process_material as ParticleProcessMaterial).initial_velocity_max = lerpf(6, 24, k); (jet.process_material as ParticleProcessMaterial).initial_velocity_min = lerpf(3, 15, k)
	if burst_t < -LAST: burst_t = randf_range(130, 210)
	geyser_v = lerpf(geyser_v, 1.0 if on else (.05 + .10 * World.ss(14, 0, burst_t)), 1.0 - exp(-dt * 1.5)); hiss.volume_db = linear_to_db(geyser_v) + 5.0
	if on and near < 26 and car.screen and randf() < dt * 20.0: car.screen.blob(randf_range(-.6, .6), randf_range(.1, .5), randf_range(.01, .03), 1, .8)
