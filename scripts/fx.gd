class_name Fx extends Node3D
## Dust, mud, gravel, snow and water thrown up by the tyres.
var car: Vehicle
var weather: Weather
var world: World
var dust: Array[GPUParticles3D] = []
var clods: Array[GPUParticles3D] = []
var spray: Array[GPUParticles3D] = []
var sheet: Array[GPUParticles3D] = [] # torn-off mud, sand or snow, flung as ragged sheets
var rung := [0.0, 0.0, 0.0, 0.0]
var burst: Array[GPUParticles3D] = []
var next_burst := 0
var exhaust: GPUParticles3D
var leaves: GPUParticles3D
var chips: GPUParticles3D
var thud: GPUParticles3D
var last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

func _soft(hard := false) -> Texture2D:
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, .55 if not hard else 1.0), Color(1, 1, 1, 0)]); g.offsets = PackedFloat32Array([0, .4 if not hard else .8, 1])
	var t := GradientTexture2D.new(); t.gradient = g; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(.5, .5); t.fill_to = Vector2(1, .5); t.width = 64; t.height = 64; return t

## One particle is a handful of water: fine drops around a thin veil, so that spray never reads as round balls.
func _spatter() -> Texture2D:
	var n := 128; var im := Image.create(n, n, true, Image.FORMAT_RGBA8); var r := RandomNumberGenerator.new(); r.seed = 9; var a := PackedFloat32Array(); a.resize(n * n); var ns := FastNoiseLite.new(); ns.frequency = .05
	for y in n:
		for x in n: var d := Vector2(x - 64, y - 64).length() / 64.0; a[y * n + x] = maxf(0, 1.0 - d * 1.15) * clampf(ns.get_noise_2d(x, y) * 1.6 + .25, 0, 1) * .5
	for i in 150:
		var c := Vector2.from_angle(r.randf() * TAU) * 58.0 * sqrt(r.randf()) + Vector2(64, 64); var s := r.randf_range(.7, 2.3) * (1.0 if r.randf() < .9 else 1.8); var k := r.randf_range(.5, 1.0); var e := ceili(s * 1.6)
		for y in range(maxi(0, int(c.y) - e), mini(n, int(c.y) + e + 1)):
			for x in range(maxi(0, int(c.x) - e), mini(n, int(c.x) + e + 1)): a[y * n + x] = maxf(a[y * n + x], k * clampf(1.4 - Vector2(x, y).distance_to(c) / s, 0, 1))
	for i in n * n: im.set_pixel(i % n, i / n, Color(1, 1, 1, a[i]))
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)

func _emitter(n: int, life: float, size: float, soft: bool, grow: Vector2, grav: float, spread: float) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = n; p.lifetime = life; p.local_coords = false; p.emitting = false; p.randomness = .4; p.visibility_aabb = AABB(Vector3(-30, -8, -30), Vector3(60, 24, 60)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; m.emission_sphere_radius = .14; m.direction = Vector3(0, .6, -1); m.spread = spread; m.gravity = Vector3(0, grav, 0); m.initial_velocity_min = 1.0; m.initial_velocity_max = 3.0; m.scale_min = .6; m.scale_max = 1.3; m.angle_min = -180; m.angle_max = 180
	var c := Curve.new(); c.max_value = 10; c.add_point(Vector2(0, grow.x)); c.add_point(Vector2(1, grow.y)); var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	var g := Gradient.new(); g.colors = PackedColorArray([Color(1, 1, 1, 0 if soft else 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); g.offsets = PackedFloat32Array([0, .12, 1]); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt
	if soft: m.damping_min = 1.2; m.damping_max = 2.4; m.turbulence_enabled = true; m.turbulence_noise_strength = .6; m.turbulence_noise_scale = 2.0; m.turbulence_influence_min = .02; m.turbulence_influence_max = .08
	p.process_material = m; var q := QuadMesh.new(); q.size = Vector2.ONE * size; var s := StandardMaterial3D.new(); s.vertex_color_use_as_albedo = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; s.albedo_texture = _soft(not soft); s.roughness = 1; s.metallic_specular = .1
	if soft: s.proximity_fade_enabled = true; s.proximity_fade_distance = .7; s.backlight_enabled = true; s.backlight = Color(.35, .35, .35)
	q.material = s; p.draw_pass_1 = q; add_child(p); return p

var odo := [0.0, 0.0, 0.0, 0.0]

func _water(p: GPUParticles3D, t: Texture2D) -> GPUParticles3D:
	(((p.draw_pass_1 as QuadMesh).material) as StandardMaterial3D).albedo_texture = t; return p

## Mud and stones are small solid lumps that tumble and fall, not a cloud.
func _clod() -> ArrayMesh:
	var b := SphereMesh.new(); b.radius = .017; b.height = .028; b.radial_segments = 9; b.rings = 5; var a := b.get_mesh_arrays(); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in v.size(): var d := n[i]; v[i] *= 1.0 + .34 * sin(d.x * 5.1 + 1.3) * sin(d.y * 4.3 + .4) + .24 * sin(d.z * 7.7 + d.x * 3.0)
	a[Mesh.ARRAY_VERTEX] = v; var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return out

func _lumps(p: GPUParticles3D) -> GPUParticles3D:
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = .7; var s := _clod(); s.surface_set_material(0, m); p.draw_pass_1 = s
	(p.process_material as ParticleProcessMaterial).particle_flag_rotate_y = true; return p

## Drops right in front of the lens would stand there as big blades: they fade out.
func _near(m: StandardMaterial3D, from: float, to: float) -> void: m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA; m.distance_fade_min_distance = from; m.distance_fade_max_distance = to

## A thrown string of water: many fine drops, denser and larger towards the front, never one smooth blade.
func _beads() -> Texture2D:
	var w := 48; var h := 128; var im := Image.create(w, h, true, Image.FORMAT_RGBA8); var r := RandomNumberGenerator.new(); r.seed = 4; var a := PackedFloat32Array(); a.resize(w * h)
	for i in 46:
		var t := pow(r.randf(), 1.5); var c := Vector2(w * .5 + r.randfn(0, 1) * lerpf(3.5, 7.5, t), 8 + t * (h - 16)); var s := r.randf_range(.8, 2.6) * lerpf(1.25, .6, t); var k := r.randf_range(.45, 1.0) * lerpf(1.0, .5, t); var e := ceili(s * 3.0)
		for y in range(maxi(0, int(c.y) - e), mini(h, int(c.y) + e + 1)):
			for x in range(maxi(1, int(c.x) - e), mini(w - 1, int(c.x) + e + 1)): var d := Vector2(x, y) - c; d.y *= .55; a[y * w + x] = maxf(a[y * w + x], k * clampf(1.4 - d.length() / s, 0, 1))
	for i in w * h: im.set_pixel(i % w, i / w, Color(1, 1, 1, a[i]))
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)

## Drops of water drawn out along their flight.
func _streaks(p: GPUParticles3D) -> GPUParticles3D:
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY; var q := p.draw_pass_1 as QuadMesh; q.size = Vector2(.12, .30); var m := q.material as StandardMaterial3D; m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = .15; m.metallic_specular = .6; _near(m, .9, 2.4)
	var pm := p.process_material as ParticleProcessMaterial; pm.angle_min = 0; pm.angle_max = 0; return p

func build() -> void:
	var sp := _spatter(); var beads := _beads()
	for i in 4:
		dust.append(_emitter(130, 2.4, .42, true, Vector2(1.0, 4.6), .12, 22)); clods.append(_lumps(_emitter(200, 1.3, .06, false, Vector2(1, .9), -9.8, 20))); var cm := clods[i].process_material as ParticleProcessMaterial; cm.scale_min = .25; cm.scale_max = 1.7
		var sh := _water(_emitter(140, .8, .24, true, Vector2(.7, 1.9), -9.8, 15), sp); sheet.append(sh); var sm := sh.process_material as ParticleProcessMaterial; sm.turbulence_enabled = false; sm.damping_min = .3; sm.damping_max = .9; ((sh.draw_pass_1 as QuadMesh).material as StandardMaterial3D).backlight_enabled = false
		spray.append(_water(_streaks(_emitter(240, .9, .3, false, Vector2(1, .8), -9.8, 22)), beads))
	for i in 6: var b := _water(_emitter(170, 1.1, .5, true, Vector2(.7, 3.2), -9.8, 62), sp); b.one_shot = true; b.explosiveness = .9; (b.process_material as ParticleProcessMaterial).direction = Vector3(0, 1, .4); (b.process_material as ParticleProcessMaterial).emission_sphere_radius = .5; burst.append(b)
	leaves = _emitter(150, 4.0, .10, false, Vector2(1, .9), -1.1, 75); chips = _lumps(_emitter(90, 1.5, .06, false, Vector2(1, .8), -9.8, 60)); thud = _emitter(60, 2.8, .9, true, Vector2(1, 3.4), .1, 85)
	for p: GPUParticles3D in [leaves, chips, thud]: p.one_shot = true; p.explosiveness = .85
	var lm := leaves.process_material as ParticleProcessMaterial; lm.damping_min = .8; lm.damping_max = 1.8; lm.emission_sphere_radius = 1.6; lm.angular_velocity_min = -300; lm.angular_velocity_max = 300; (thud.process_material as ParticleProcessMaterial).emission_sphere_radius = 1.8
	world.felled.connect(func(at: Vector3, k: float, con: bool) -> void: _pop(chips, at + Vector3(0, .6, 0), car.linear_velocity * .5 + Vector3.UP * 2.5, 5.0, Color(.55, .40, .24)); _pop(leaves, at + Vector3(0, 3.5 * k, 0), car.linear_velocity * .15, 3.0, Color(.10, .16, .05) if con else [Color(.25, .36, .08), Color(.20, .32, .07), Color(.55, .28, .05), Color(.22, .16, .10)][weather.season]))
	world.landed.connect(func(at: Vector3, _k: float) -> void: _pop(thud, Vector3(at.x, world.height(at.x, at.z) + .2, at.z), Vector3.UP, 2.4, Color(.45, .41, .33, .35) if weather.season < 3 else Color(.92, .94, .97, .6)))
	car.hit.connect(func(k: float, what: String) -> void: if what == "tree" and k > 1.0: _pop(leaves, car.global_position + car.global_basis.z * 2.6 + Vector3(0, 3, 0), Vector3.ZERO, 1.5, Color(.16, .24, .06)))
	exhaust = _emitter(40, 1.2, .16, true, Vector2(1, 4), .5, 10)
	car.splash.connect(func(at: Vector3, k: float) -> void:
		var b := burst[next_burst]; next_burst = (next_burst + 1) % 6; b.global_position = at; var m := b.process_material as ParticleProcessMaterial; m.initial_velocity_min = 1.5 * k + 1; m.initial_velocity_max = 5.5 * k + 2; m.direction = (Vector3.UP + car.linear_velocity * .07); m.color = Color(.85, .90, .93, .8); b.restart())

func _pop(p: GPUParticles3D, at: Vector3, dir: Vector3, v: float, c: Color) -> void: p.global_position = at; var m := p.process_material as ParticleProcessMaterial; m.direction = dir + Vector3.UP * .01; m.initial_velocity_min = v * .3; m.initial_velocity_max = v; m.color = c; p.restart(); p.emitting = true

func _put(p: GPUParticles3D, on: float, at: Vector3, dir: Vector3, v: float, c: Color) -> void:
	p.emitting = on > .02; p.amount_ratio = clampf(on, .02, 1); p.global_position = at; var m := p.process_material as ParticleProcessMaterial; m.direction = dir; m.initial_velocity_min = v * .35; m.initial_velocity_max = v; m.color = c

func _physics_process(_dt: float) -> void:
	if car.wheels.is_empty(): return
	var f := car.global_basis.z
	for i in 4:
		var w := car.wheels[i]; var at := w.point if w.contact else w.node.global_position - Vector3(0, w.r, 0); var back := -f.rotated(car.global_basis.y, w.turn) * signf(w.w + .01); var spin := absf(w.w * w.r); var slip := w.slip; var sf: Array = Vehicle.SURF[w.surf]; var col: Color = sf[4]; var dry := 1.0 - weather.wetness; var dst := 0.0; var cl := 0.0; var on := w.contact and w.water < .12
		if on:
			match w.surf:
				"dirt", "gravel": dst = (clampf((spin - 3.0) / 16.0, 0, 1) * .75 + clampf(slip / 6.0, 0, 1) * .5) * dry; cl = clampf(slip / 6.0, 0, 1) * .6 + clampf((spin - 9) / 25.0, 0, .25)
				"sand": dst = (clampf((spin - 2.0) / 12.0, 0, 1) + clampf(slip / 5.0, 0, 1) * .7) * lerpf(1, .35, weather.wetness); cl = clampf(slip / 4.0, 0, 1)
				"mud": cl = clampf((spin - 1.5) / 7.0, 0, 1) * .7 + clampf(slip / 3.0, 0, 1)
				"snow": dst = clampf((spin - 2.0) / 12.0, 0, 1) * .8 + clampf(slip / 5.0, 0, 1) * .6; cl = clampf(slip / 4.0, 0, 1) * .8
				"grass", "forest": cl = clampf((slip - .8) / 5.0, 0, 1) * .7; dst = clampf((slip - 2) / 10.0, 0, .3) * dry
				"rock": dst = clampf((slip - 2) / 8.0, 0, .4) * dry
			var amt := clampf(w.dig * 3.0 + {"mud": .95, "snow": .95, "sand": .85, "dirt": .5, "forest": .55, "grass": .62, "gravel": .3, "riverbed": .3, "ash": .7, "packed": .6, "asphalt": 0.0, "rock": .0}[w.surf] + slip * .05, 0, 1); var gone := last[i].distance_to(w.point); var fd := Vector2(f.x, f.z).normalized()
			if gone > .05 and amt > 0: # stamp every 12 cm along the path since the last frame
				if gone > 4.0: last[i] = w.point; gone = 0.0
				var steps := clampi(ceili(gone / .12), 1, 12)
				for k in steps: world.stamp(last[i].lerp(w.point, (k + 1.0) / steps), amt, .29, fd, odo[i] + gone * (k + 1.0) / steps)
				odo[i] += gone; last[i] = w.point
		var dig := clampf(slip / 5.0, 0, 1) * float({"mud": 1.0, "sand": .9, "snow": .9, "riverbed": .6, "ash": .8, "packed": .5, "asphalt": 0.0, "dirt": .55 + .45 * weather.wetness, "forest": .6, "grass": .5, "gravel": .25, "rock": 0.0}[w.surf]) if on else 0.0
		if on and w.surf == "mud": dig = maxf(dig, clampf((spin - 4.0) / 14.0, 0, .7)) # mud also comes off a rolling tyre
		var sc := col * (.8 if w.surf in ["mud", "dirt"] else .95); sc.a = .62 if w.surf != "snow" else .75; var veil := clampf(w.water * 4.0, 0, 1) * clampf(spin / 8.0, 0, 1); if veil > .05: dig = veil; sc = Color(.84, .89, .92, .34); at.y = maxf(at.y, world.water(at.x, at.z))
		_put(sheet[i], dig, at + Vector3(0, .05, 0) + back * w.r * .45, back + Vector3(0, .75 + .25 * dig, 0), 2.2 + maxf(spin, slip) * .46, sc)
		if w.water > .02 and w.water < .98:
			rung[i] += car.linear_velocity.length() * _dt + slip * _dt * .3
			if rung[i] > .55: rung[i] = 0.0; world.ripple(at, clampf(.25 + car.linear_velocity.length() * .10, 0, 1))
		col.a = .17 if w.surf != "snow" else .26
		_put(dust[i], dst, at + Vector3(0, .1, 0), back + Vector3(0, .45, 0), 1.0 + spin * .10, col); var cc := col * .75; cc.a = 1; _put(clods[i], cl, at + Vector3(0, .06, 0) + back * w.r * .6, back + Vector3(0, .85, 0), 2.0 + maxf(spin, slip) * .42, cc)
		var wet := clampf(w.water * 5.0, 0, 1) if w.water > .02 else (.45 * weather.wetness if on and w.surf in ["mud", "dirt", "riverbed"] else 0.0); _put(spray[i], wet * clampf(spin / 7.0, 0, 1), Vector3(at.x, maxf(at.y, world.water(at.x, at.z)) + .05, at.z), back * .7 + Vector3(0, .8, 0) + car.global_basis.x * (.55 if w.left else -.55), 1.5 + spin * .36, Color(.88, .92, .95, .62) if w.water > .02 else Color(.55, .50, .43, .4))
	_put(exhaust, .12 + car.throttle * .5, car.global_transform * Vector3(.55, .5, -2.3), -f, 1.2 + car.throttle * 1.5, Color(.5, .5, .52, .05 + .10 * car.throttle + (.12 if weather.season == 3 else 0.0)))
