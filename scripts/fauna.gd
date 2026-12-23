class_name Fauna extends Node3D
## The rarer animals: a bear with her cub, a curious fox, eagles on the wind and a humpback whale in the fjord.
signal met(title: String, text: String)
var world: World
var car: Vehicle
var weather: Weather
var sound: Sound
var fx: Fx
var bears: Array[Beast] = []
var fox: Beast
var eagles: Array[Beast] = []
var whale: Beast
var blow: GPUParticles3D
var crash: GPUParticles3D
var still := 0.0           # seconds the car has stood
var coy := 0.0             # seconds the fox keeps its distance
var known := {}
var rest := {bear = 45.0, fox = 20.0, whale = 6.0} # seconds until the animal may turn up
const LAYERS := 12

class Beast:
	var node := Node3D.new()
	var anim: AnimationPlayer
	var coat: MeshInstance3D
	var slot := -1
	var near_mat: Material
	var far_mat: Material
	var furry := false
	var pos := Vector3(1e6, 0, 0)
	var yaw := 0.0
	var goal := 0.0
	var speed := 0.0
	var want := 0.0
	var state := ""
	var t := 0.0
	var bank := 0.0
	var dodge := 0.0       # how far it turns aside from what blocks the way
	var size := 1.0
	var kind := ""
	var here := false
	func play(n: String, k := 1.0) -> void:
		if anim.current_animation != n: anim.play(n, .45)
		anim.speed_scale = k
	func fwd() -> Vector3: return Vector3(sin(yaw), 0, cos(yaw))

func _make(kind: String, size: float) -> Beast:
	var b := Beast.new(); b.kind = kind; b.size = size; var m: Node3D = (load("res://assets/animals/%s.glb" % kind) as PackedScene).instantiate(); m.scale = Vector3.ONE * size; b.node.add_child(m); b.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; b.node.visible = false; add_child(b.node)
	b.anim = m.find_child("AnimationPlayer", true, false)
	for a in b.anim.get_animation_list(): b.anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; g.extra_cull_margin = 3.0 if kind == "whale" else .5
		for i in g.mesh.get_surface_count():
			var n := g.mesh.surface_get_material(i).resource_name if g.mesh.surface_get_material(i) else ""
			match n:
				"fur": b.coat = g; b.slot = i; b.far_mat = _coat(-1.0, kind); b.near_mat = _coats(kind); g.set_surface_override_material(i, b.far_mat)
				"feather", "whale": var s := ShaderMaterial.new(); s.shader = load("res://shaders/hide.gdshader"); s.set_shader_parameter("kind", int(n == "whale")); g.set_surface_override_material(i, s)
				_:
					var s := StandardMaterial3D.new(); s.albedo_color = {eye = Color(.05, .03, .02), eyey = Color(.85, .65, .12), nose = Color(.05, .045, .045), claw = Color(.16, .13, .10), beak = Color(.88, .62, .10)}.get(n, Color(.2, .2, .2)); s.roughness = {eye = .05, eyey = .08, nose = .3}.get(n, .5); g.set_surface_override_material(i, s)
	return b

func _coat(h: float, kind: String) -> ShaderMaterial:
	var s := ShaderMaterial.new(); s.shader = load("res://shaders/fur.gdshader"); s.set_shader_parameter("h", h); s.set_shader_parameter("dens", 150.0 if kind == "bear" else 330.0); return s

func _coats(kind: String) -> ShaderMaterial:
	var n := 6 if weather.gl else LAYERS; var next: ShaderMaterial = null
	for i in range(n, -1, -1): var s := _coat(float(i) / n, kind); s.next_pass = next; next = s
	return next

func build() -> void:
	bears = [_make("bear", 1.12), _make("bear", .52)]; fox = _make("fox", 1.0); eagles = [_make("eagle", 1.0), _make("eagle", .94)]; whale = _make("whale", 1.0)
	blow = fx._emitter(110, 2.6, 1.0, true, Vector2(.5, 3.4), -1.6, 9); blow.one_shot = true; blow.explosiveness = .55
	crash = fx._water(fx._emitter(420, 2.4, 1.9, true, Vector2(.6, 2.6), -9.8, 48), fx._spatter()); crash.one_shot = true; crash.explosiveness = .8; (crash.process_material as ParticleProcessMaterial).emission_sphere_radius = 2.6
	for p: GPUParticles3D in [blow, crash]: ((p.draw_pass_1 as QuadMesh).material as StandardMaterial3D).render_priority = 1; p.visibility_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 40, 60)); (p.process_material as ParticleProcessMaterial).turbulence_enabled = false

func ok(p: Vector3) -> bool:
	if absf(p.x) > 1980 or absf(p.z) > 1980 or p.y < 3 or p.y > 420: return false
	var m := world.surface(p.x, p.z); return world.normal(p.x, p.z).y > .84 and world.water(p.x, p.z) < -900 and m.r < .35 and not world.lava(p.x, p.z)

## Ground an animal can cross, though it would not settle there.
func way(p: Vector3) -> bool: return absf(p.x) < 2000 and absf(p.z) < 2000 and world.normal(p.x, p.z).y > .74 and world.water(p.x, p.z) < world.height(p.x, p.z) + .15 and not world.lava(p.x, p.z)

func _voice(b: Beast, n: String, v: float, near := 12.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new(); p.stream = sound._stream(n); p.volume_db = linear_to_db(v); p.unit_size = near; p.max_distance = 500; p.pitch_scale = pitch * randf_range(.94, 1.06); add_child(p); p.global_position = b.pos; p.finished.connect(p.queue_free); p.play()

## The first time an animal is really in view, say what it is.
func _meet(b: Beast, dist: float, title: String, text: String) -> void:
	var c := get_viewport().get_camera_3d()
	if known.has(b.kind) or c == null or c.global_position.distance_to(b.pos) > dist or not c.is_position_in_frustum(b.pos + Vector3.UP * .4): return
	var q := PhysicsRayQueryParameters3D.create(c.global_position, b.pos + Vector3.UP * .8 * b.size); q.exclude = [car.get_rid()]; if get_world_3d().direct_space_state.intersect_ray(q).is_empty(): known[b.kind] = true; met.emit(title, text)

func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 30 != 0: return
	if bears[0].here: _meet(bears[0], 70, "Qo'ng'ir ayiq", "Tinch turing, u o'z yo'lida ketadi")
	if fox.here: _meet(fox, 38, "Tulki", "Jim tursangiz, yoningizga kelishi mumkin")
	_meet(eagles[0], 95, "Oqbosh burgut", "")

func _process(dt: float) -> void:
	still = still + dt if absf(car.speed) < .6 else 0.0; if not World.tropic: _bears(dt); _fox(dt)
	_eagles(dt); _whale(dt)

## A place out of sight, 70 to 170 m away and preferably ahead.
func _place(r0: float, r1: float) -> Vector3:
	var cp := car.global_position; var ahead := atan2(car.global_basis.z.x, car.global_basis.z.z)
	for k in 14:
		var a := ahead + randf_range(-1.3, 1.3); var r := randf_range(r0, r1); var p := cp + Vector3(sin(a) * r, 0, cos(a) * r); p.y = world.height(p.x, p.z)
		if ok(p) and world.surface(p.x, p.z).b < .45: return p
	return Vector3.INF

func _show(b: Beast, p: Vector3, st: String) -> void: b.pos = p; b.yaw = randf() * TAU; b.goal = b.yaw; b.speed = 0; b.want = 0; b.state = st; b.t = randf_range(4, 9); b.here = true

func _walk(b: Beast, dt: float, natural: Dictionary) -> void: # move, keep to good ground and play the clip that fits the speed
	var blocked := false
	if b.want > 0:
		var f := Vector3(sin(b.goal + b.dodge), 0, cos(b.goal + b.dodge)); var n := b.pos + f * (b.want * .8 + 2.0 * b.size); n.y = world.height(n.x, n.z); blocked = not way(n)
		b.dodge = b.dodge + dt * 3.0 if blocked else move_toward(b.dodge, 0, dt * .35); if b.dodge > TAU: b.dodge -= TAU
	b.speed = move_toward(b.speed, b.want, dt * (7.0 if b.want > 3 or b.speed > 3 else 1.6)); b.yaw = lerp_angle(b.yaw, b.goal + b.dodge, 1.0 - exp(-dt * (3.5 if b.speed > 3 else 1.4) * (1.0 if b.speed > .1 else 0.0)))
	var to := b.pos + b.fwd() * b.speed * dt; to.y = world.height(to.x, to.z)
	if way(to) or not way(b.pos): b.pos = to
	else: b.speed = minf(b.speed, .3)
	b.pos.y = world.height(b.pos.x, b.pos.z)
	var up := world.normal(b.pos.x, b.pos.z).lerp(Vector3.UP, .35).normalized(); if b.state in ["up", "sit"]: up = Vector3.UP
	var fw := b.fwd(); fw = (fw - up * fw.dot(up)).normalized(); b.node.global_transform = Transform3D(Basis(up.cross(fw), up, fw), b.pos)
	if b.speed > natural.walk * b.size * 2.6: b.play("run", b.speed / (natural.run * b.size))
	elif b.speed > .12: b.play("walk", b.speed / (natural.walk * b.size))
	else: b.play({flee = "look", come = "look", walk = "idle"}.get(b.state, b.state))
	var c := get_viewport().get_camera_3d(); var d := c.global_position.distance_to(b.pos) if c else 1e9; b.node.visible = b.here and d < 420
	var close := d < 32.0 * b.size + 14.0
	if close != b.furry and b.coat: b.furry = close; b.coat.set_surface_override_material(b.slot, b.near_mat if close else b.far_mat)

func _bears(dt: float) -> void:
	var a := bears[0]; var cub := bears[1]; var cp := car.global_position
	if not a.here:
		rest.bear -= dt
		if rest.bear < 0:
			rest.bear = 8.0
			if weather.season != 3: # they sleep through the winter
				var p := _place(90, 170)
				if p != Vector3.INF: _show(a, p, "eat"); if randf() < .6: _show(cub, p, "idle")
		return
	var away := a.pos - cp; away.y = 0; var d := away.length()
	if d > 330: a.here = false; cub.here = false; a.node.visible = false; cub.node.visible = false; rest.bear = randf_range(70, 180); return
	a.t -= dt; var fast := absf(car.speed)
	if a.state != "flee" and (d < 14 or (d < 34 and fast > 6)): a.state = "flee"; a.t = randf_range(6, 10); _voice(a, "bear", .8)
	elif a.state not in ["flee", "up"] and d < 46 and a.t < 3 and not known.has("bear_up"): known.bear_up = true; a.state = "up"; a.t = 9.0; a.want = 0; a.goal = atan2(-away.x, -away.z); a.yaw = a.goal if d > 40 else a.yaw; _voice(a, "bear", .45, 12, .9)
	match a.state:
		"flee": a.want = 7.6; a.goal = lerp_angle(a.goal, atan2(away.x, away.z), 1.0 - exp(-dt * 1.2)); if a.t < 0 and d > 60: a.state = "look"; a.t = 6; a.want = 0
		"walk": a.want = .94; if a.t < 0: a.state = "eat"; a.t = randf_range(8, 16); a.want = 0
		_:
			a.want = 0
			if a.t < 0: a.state = ["eat", "walk", "walk", "look", "idle"].pick_random(); a.t = randf_range(5, 14); if a.state == "walk": a.goal = a.yaw + randf_range(-1.2, 1.2)
	_walk(a, dt, {walk = .84, run = 5.51})
	if cub.here: # stays by its mother's side
		var to := a.pos + Vector3(cos(a.yaw), 0, -sin(a.yaw)) * 2.3 - a.fwd() * 1.5 - cub.pos; to.y = 0; var l := to.length(); cub.t -= dt
		if l > 2.0 or (l > .8 and cub.want > 0): cub.goal = atan2(to.x, to.z); cub.want = clampf(l * .9, .5, 8.4); cub.state = "walk"
		else:
			cub.want = 0
			if cub.state == "walk" or cub.t < 0: cub.state = ["eat", "look", "idle", "up"].pick_random(); cub.t = randf_range(3, 7)
		_walk(cub, dt, {walk = .84, run = 5.51})

func _fox(dt: float) -> void:
	var f := fox
	if not f.here:
		rest.fox -= dt
		if rest.fox < 0: rest.fox = 6.0; var p := _place(60, 120); if p != Vector3.INF: _show(f, p, "eat")
		return
	var away := f.pos - car.global_position; away.y = 0; var d := away.length()
	if d > 260: f.here = false; f.node.visible = false; rest.fox = randf_range(50, 140); return
	f.t -= dt; coy -= dt; var fast := absf(car.speed); var back := atan2(-away.x, -away.z)
	if f.state != "flee" and (d < 6 or d < fast * 3.2): f.state = "flee"; f.t = randf_range(3, 6); if randf() < .5: _voice(f, "fox", .5)
	match f.state:
		"flee": f.want = 7.8; f.goal = atan2(away.x, away.z) + sin(f.t * 2.1) * .5; if f.t < 0 and d > 45: f.state = "look"; f.t = 5; f.want = 0
		"come": # trots nearer, then steps carefully; gives up if something is in the way
			f.want = 2.5 if d > 30 else 1.15 if d > 11.5 else 0.0; f.goal = back
			if f.want == 0.0: f.state = "sit"; f.t = randf_range(14, 30)
			elif f.t < 0: f.state = "walk"; f.t = 10; f.goal = back + randf_range(1.0, 2.2); coy = 60.0
		"sit": f.want = 0; if f.t < 0: f.state = "walk"; f.t = 8; coy = 40.0; f.goal = back + randf_range(1.2, 2.2)
		"walk": f.want = 1.15; if f.t < 0: f.state = "eat"; f.t = randf_range(4, 9); f.want = 0
		_:
			f.want = 0
			if still > 5.0 and coy < 0 and d < 110 and d > 13: f.state = "come"; f.t = 75
			elif f.t < 0: f.state = ["eat", "walk", "walk", "look", "sit", "idle"].pick_random(); f.t = randf_range(4, 11); if f.state == "walk": f.goal = f.yaw + randf_range(-1.5, 1.5)
	_walk(f, dt, {walk = 1.0, run = 5.56})

func _eagles(dt: float) -> void:
	var cp := car.global_position; var out := weather.night < .6 and weather.kind not in [3, 6, 7]
	for i in eagles.size():
		var e := eagles[i]; e.t -= dt
		if e.pos.distance_to(cp) > 420: var a := randf() * TAU; e.pos = cp + Vector3(cos(a) * 160, 0, sin(a) * 160); e.pos.y = maxf(world.height(e.pos.x, e.pos.z), 0) + 45; e.yaw = randf() * TAU; e.speed = 11; e.state = "soar"
		e.here = out; e.node.visible = out; if not out: continue
		if e.t < 0: e.state = "flap" if e.state == "soar" else "soar"; e.t = randf_range(1.8, 3.4) if e.state == "flap" else randf_range(6, 15); if randf() < .22 and e.pos.distance_to(cp) < 200: _voice(e, "eagle", .5, 30)
		var hub := cp + Vector3(sin(i * 2.4 + 1.0) * 50, 0, cos(i * 2.4 + 1.0) * 50); var to := hub - e.pos; var far := Vector2(to.x, to.z).length(); var r := 52.0 + i * 26.0; var side := 1.0 if i == 0 else -1.0
		var tangent := atan2(to.x, to.z) + side * clampf(PI * .5 - (far - r) / r * 1.1, .15, 2.4); var err := wrapf(tangent - e.yaw, -PI, PI); var turn := clampf(err * .8, -.42, .42); e.yaw += turn * dt; e.bank = lerpf(e.bank, -turn * 1.45, 1.0 - exp(-dt * 1.5))
		var floor_y := maxf(world.height(e.pos.x, e.pos.z), world.height(e.pos.x + e.fwd().x * 40, e.pos.z + e.fwd().z * 40)); var hy := maxf(floor_y, 0) + 24.0 + i * 15.0; var climb := clampf((hy - e.pos.y) * .25, -2.2, 4.0 if e.state == "flap" else 1.4); if hy - e.pos.y > 14: e.state = "flap"; e.t = 2.0
		e.speed = lerpf(e.speed, climb, 1.0 - exp(-dt * 1.2)); e.pos += e.fwd() * 11.0 * dt + Vector3(0, e.speed * dt, 0); e.pos.y = maxf(e.pos.y, floor_y + 7)
		e.node.global_transform = Transform3D(Basis(Vector3.UP, e.yaw) * Basis(Vector3.RIGHT, -atan2(e.speed, 11.0) * .8) * Basis(Vector3.BACK, e.bank), e.pos); e.play(e.state)

## Room for thirteen metres of whale. Only the fjord is that deep; the bay in the east is a sand flat.
func _deep(p: Vector3) -> bool:
	if absf(p.x) > 2030 or absf(p.z) > 2030 or world.shore_at(p.x, p.z).x > -34 or absf(world.water(p.x, p.z)) > 2.0: return false
	for o: Vector3 in [Vector3.ZERO, Vector3(13, 0, 0), Vector3(-13, 0, 0), Vector3(0, 0, 13), Vector3(0, 0, -13)]:
		if world.height(clampf(p.x + o.x, -2040, 2040), clampf(p.z + o.z, -2040, 2040)) > -6.5: return false
	return true

func _whale(dt: float) -> void:
	var w := whale; var cp := car.global_position
	if not w.here:
		rest.whale -= dt
		if rest.whale > 0: return
		rest.whale = 4.0; if cp.y > 200: return
		for k in 24:
			var a := randf() * TAU; var r := randf_range(60, 280); var p := Vector3(cp.x + cos(a) * r, 0, cp.z + sin(a) * r)
			if not _deep(p): continue
			w.here = true; w.pos = p; w.yaw = randf() * TAU; w.state = "roll" if randf() < .65 else "breach"; w.t = 0; w.size = randi_range(2, 3)
			for j in 12: # head for open water
				if _deep(p + w.fwd() * 45): break
				w.yaw += TAU / 12
			break
		return
	var was := w.t; w.t += dt; var t := w.t; var pitch := 0.0; var roll := 0.0; var y := -9.0; var v := 2.4; var sea := world.wave(w.pos.x, w.pos.z).x * .5
	var at := func(s: float) -> bool: return was < s and t >= s
	match w.state:
		"roll": # comes up, blows, shows its back and slides under again
			var k := t / 9.0; y = -4.6 + 3.9 * sin(PI * clampf(k, 0, 1)); pitch = .30 * cos(PI * k); w.play("swim")
			if at.call(2.6): _spout(w, y, pitch)
			if k >= 1: w.size -= 1; w.t = 0; w.state = "roll" if w.size > 0 else "dive"
		"dive": # arches its back and lifts the flukes
			y = -4.6 + 3.9 * sin(PI * .5 * World.ss(0, 3.4, t)) - 2.0 * World.ss(3.6, 6.4, t) - 11.0 * World.ss(6.2, 11.5, t); pitch = .30 * (1.0 - World.ss(0, 3.2, t)) - 1.12 * World.ss(3.0, 7.0, t); w.play("dive"); v = 2.2 - 1.2 * World.ss(4, 7, t)
			if at.call(2.4): _spout(w, y, pitch)
			if t > 11.5: _gone(w)
		"breach": # leaps out and falls on its back
			var u := maxf(t - 1.0, 0); y = -9.5 + 15.6 * u - 4.9 * u * u; pitch = lerpf(1.22, -.25, World.ss(.5, 3.0, u)); roll = 2.3 * World.ss(.9, 2.7, u); v = 3.4; w.play("breach")
			if u > 2.6: y = maxf(y, -2.4 - 2.2 * (u - 2.6))
			if at.call(1.75): _splash(w, 7.0, .5)
			if at.call(3.55): _splash(w, 13.0, 1.0)
			if t > 7.0: _gone(w)
	if not w.here: return
	w.pos += w.fwd() * v * dt; w.pos.y = y + sea; w.node.visible = true; world.waters[0].set_shader_parameter("beast", Vector3(w.pos.x, w.pos.z, 1))
	w.node.global_transform = Transform3D(Basis(Vector3.UP, w.yaw) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll), w.pos)
	if y > -2.5 and not known.has("whale") and get_viewport().get_camera_3d().is_position_in_frustum(w.pos): known.whale = true; met.emit("Bukri kit", "Qirg'oqda to'xtab, tomosha qiling")

func _gone(w: Beast) -> void: w.here = false; w.node.visible = false; world.waters[0].set_shader_parameter("beast", Vector3.ZERO); rest.whale = randf_range(14, 40)

func _spout(w: Beast, y: float, pitch: float) -> void:
	var p := w.pos + w.fwd() * 4.0 * cos(pitch); p.y = maxf(y + 4.0 * sin(pitch) + 1.0, .3); fx._pop(blow, p, Vector3.UP, 9.0, Color(.93, .96, .98, .55)); (blow.process_material as ParticleProcessMaterial).initial_velocity_min = 2.5; _voice(w, "blow", .8, 34)

func _splash(w: Beast, v: float, k: float) -> void:
	var p := Vector3(w.pos.x, .3, w.pos.z) + w.fwd() * 1.5; fx._pop(crash, p, Vector3.UP, v, Color(.88, .93, .96, .85)); _voice(w, "splash%d" % randi_range(1, 3), .9, 30.0 + 30.0 * k, .55)
	for i in 5: world.ripple(p + w.fwd() * (i - 2) * 2.4, 1.0)
