class_name Wildlife extends Node3D
## Deer herds that graze, look up and flee; flocks of birds overhead.
var world: World
var car: Vehicle
var weather: Weather
var sound: Sound
var herd: Array[Deer] = []
var birds: MultiMeshInstance3D
var flock: Array[Dictionary] = []
var call_t := 20.0

class Deer:
	var node: Node3D
	var anim: AnimationPlayer
	var pos := Vector3.ZERO
	var yaw := 0.0
	var speed := 0.0
	var want := 0.0
	var goal := 0.0
	var state := "eat"
	var t := 0.0
	var group := 0
	func play(n: String, k := 1.0) -> void:
		if anim.current_animation != n: anim.play(n, .35)
		anim.speed_scale = k

func build(count := 18) -> void:
	var sc: PackedScene = load("res://assets/animals/deer.glb")
	for i in count:
		var d := Deer.new(); d.group = i / 6; d.node = Node3D.new(); var m: Node3D = sc.instantiate(); var stag := i % 6 == 0; m.scale = Vector3.ONE * (.30 if stag else randf_range(.23, .27)); d.node.add_child(m); add_child(d.node); d.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		d.anim = m.find_child("AnimationPlayer", true, false)
		for a in ["idle", "eat", "look", "run"]: if d.anim.has_animation(a): d.anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if not stag: var h := m.find_child("Horns*", true, false); if h: h.visible = false
		for g in m.find_children("*", "GeometryInstance3D", true, false): g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; g.visibility_range_end = 420
		d.pos = Vector3(1e6, 0, 0); herd.append(d)
	_birds()

func ok(p: Vector3) -> bool:
	if absf(p.x) > 2000 or absf(p.z) > 2000: return false
	var m := world.surface(p.x, p.z); return world.normal(p.x, p.z).y > .84 and world.water(p.x, p.z) < -900 and m.r < .3 and p.y > 6

func gather(g: int, c: Vector3) -> void: # put a herd at a spot
	for d in herd:
		if d.group == g:
			for k in 12:
				var p := c + Vector3(randf_range(-13, 13), 0, randf_range(-13, 13)); p.y = world.height(p.x, p.z)
				if ok(p) or k == 11: d.pos = p; break
			d.yaw = randf() * TAU; d.goal = d.yaw; d.state = "eat"; d.t = randf() * 6

func _process(dt: float) -> void:
	var cp := car.global_position; var noise := clampf(absf(car.speed) / 14.0, 0, 1) * 30.0 + 16.0
	for g in herd.size() / 6: # bring herds along with the traveller, always out of sight at first
		var near := 1e9; for d in herd: if d.group == g: near = minf(near, d.pos.distance_to(cp))
		if near > 380.0:
			for k in 10:
				var a := randf() * TAU; var r := randf_range(150, 260); var c := cp + Vector3(cos(a) * r, 0, sin(a) * r); c.y = world.height(c.x, c.z)
				if ok(c) and world.surface(c.x, c.z).b < .35: gather(g, c); break
	for d in herd:
		d.t -= dt; var away := d.pos - cp; away.y = 0; var dist := away.length()
		if dist < noise and d.state != "flee": d.state = "flee"; d.t = randf_range(5, 9)
		match d.state:
			"flee":
				d.want = randf_range(9.5, 11.5); d.goal = atan2(away.x, away.z) + sin(d.t * 1.3 + d.pos.x) * .35
				if d.t < 0 and dist > 70: d.state = "look"; d.t = randf_range(3, 6); d.want = 0
			"walk": d.want = 1.3; if d.t < 0: d.state = "eat"; d.t = randf_range(6, 16); d.want = 0
			_:
				d.want = 0
				if d.t < 0: d.state = ["eat", "eat", "look", "walk", "idle"].pick_random(); d.t = randf_range(4, 13); d.goal = d.yaw + randf_range(-1.4, 1.4) if d.state == "walk" else d.yaw
		if d.want > 0:
			var f := Vector3(sin(d.goal), 0, cos(d.goal)); var n := d.pos + f * (d.want * .9 + 1.5); n.y = world.height(n.x, n.z)
			if not ok(n) and world.surface(n.x, n.z).r < .3: d.goal += dt * 7.0
		d.speed = move_toward(d.speed, d.want, dt * 9); d.yaw = lerp_angle(d.yaw, d.goal, 1.0 - exp(-dt * (4.0 if d.speed > 3 else 1.5)))
		if dist > 430: continue
		d.pos += Vector3(sin(d.yaw), 0, cos(d.yaw)) * d.speed * dt; d.pos.y = world.height(d.pos.x, d.pos.z)
		var up := world.normal(d.pos.x, d.pos.z).lerp(Vector3.UP, .45).normalized(); var fw := Vector3(sin(d.yaw), 0, cos(d.yaw)); fw = (fw - up * fw.dot(up)).normalized(); d.node.global_transform = Transform3D(Basis(up.cross(fw), up, fw), d.pos)
		if d.speed > .4: d.play("run", clampf(d.speed / 9.5, .3, 1.2))
		else: d.play({"look": "look", "idle": "idle", "walk": "idle", "eat": "eat", "flee": "look"}[d.state])
	call_t -= dt
	if call_t < 0: call_t = randf_range(35, 110); if weather.rain < .3 and (weather.season == 2 or weather.hour < 8 or weather.hour > 18): sound.once("elk", .07, randf_range(.85, 1.1))
	_fly(dt)

func _birds() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES) # COLOR.r marks how far out on the wing a vertex is
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void: for p: Vector3 in [a, b, c]: st.set_color(Color(clampf((absf(p.x) - .06) / .55, 0, 1), 0, 0)); st.add_vertex(p)
	var pr := [Vector3(0, 0, .30), Vector3(.06, .03, .12), Vector3(.055, .02, -.12), Vector3(0, .015, -.22)]
	for s: float in [1.0, -1.0]:
		var q := func(v: Vector3) -> Vector3: return Vector3(v.x * s, v.y, v.z)
		tri.call(pr[0], q.call(pr[1]), Vector3(0, .07, .1)); tri.call(Vector3(0, .07, .1), q.call(pr[1]), q.call(pr[2])); tri.call(Vector3(0, .07, .1), q.call(pr[2]), pr[3]); tri.call(pr[0], q.call(pr[1]), Vector3(0, -.05, .05)); tri.call(Vector3(0, -.05, .05), q.call(pr[1]), q.call(pr[2])); tri.call(Vector3(0, -.05, .05), q.call(pr[2]), pr[3])
		tri.call(pr[3] + Vector3(0, 0, .04), Vector3(.07 * s, .01, -.36), Vector3(0, .01, -.33))
		tri.call(q.call(Vector3(.05, .03, .13)), q.call(Vector3(.34, .03, .17)), q.call(Vector3(.05, .02, -.08))); tri.call(q.call(Vector3(.34, .03, .17)), q.call(Vector3(.32, .02, -.03)), q.call(Vector3(.05, .02, -.08))); tri.call(q.call(Vector3(.34, .03, .17)), q.call(Vector3(.66, .03, .02)), q.call(Vector3(.32, .02, -.03)))
	st.generate_normals(); var sh := Shader.new(); sh.code = "shader_type spatial; render_mode cull_disabled; void vertex(){ float t=TIME*INSTANCE_CUSTOM.x+INSTANCE_CUSTOM.y; float g=smoothstep(-.35,.35,sin(TIME*.5+INSTANCE_CUSTOM.y*3.0)); float a=mix(.12,sin(t)*.75,g); VERTEX.y+=a*COLOR.r*.42+a*COLOR.r*COLOR.r*.18; } void fragment(){ ALBEDO=vec3(.045,.043,.045); ROUGHNESS=.8; }"
	var m := ShaderMaterial.new(); m.shader = sh; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = st.commit(); mm.instance_count = 66; birds = MultiMeshInstance3D.new(); birds.multimesh = mm; birds.material_override = m; birds.custom_aabb = AABB(Vector3(-9000, -100, -9000), Vector3(18000, 3000, 18000)); birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; birds.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(birds)
	for i in 66: mm.set_instance_custom_data(i, Color(randf_range(8, 13), randf() * TAU, 0, 0))
	for f in 3:
		for i in 22: flock.append({f = f, p = Vector3(randf_range(-20, 20), randf_range(-4, 6), randf_range(-20, 20)), v = Vector3(randf_range(-6, 6), 0, 8), c = Vector3.ZERO})

func _fly(dt: float) -> void:
	var t := Time.get_ticks_msec() * .001; var c := car.global_position; var centres: Array[Vector3] = []
	for f in 3: var a := t * (.045 + f * .012) + f * 2.1; var q := c + Vector3(cos(a) * (90 + f * 45), 0, sin(a * 1.3) * (80 + f * 50)); q.y = maxf(world.height(q.x, q.z), 0) + 26 + f * 13; centres.append(q)
	for i in flock.size():
		var b := flock[i]; var near: Vector3 = centres[b.f]; if b.c == Vector3.ZERO or b.p.distance_to(near) > 500: b.p = near + Vector3(randf_range(-20, 20), randf_range(-4, 6), randf_range(-20, 20)); b.c = near
		var o := flock[(i / 22) * 22 + (i + 7) % 22]; var acc: Vector3 = (near - b.p) * .16 + (o.v - b.v) * .5; var df: Vector3 = b.p - o.p; if df.length() < 3.5: acc += df.normalized() * 9
		acc += Vector3(sin(t * .9 + i), sin(t * 1.4 + i * 2.0) * .6, cos(t * .8 + i * 1.7)) * 3.0; b.v = (b.v + acc * dt).limit_length(12.5); if b.v.length() < 6: b.v = b.v.normalized() * 6
		b.p += b.v * dt; var fw: Vector3 = b.v.normalized(); var rt := Vector3.UP.cross(fw).normalized(); birds.multimesh.set_instance_transform(i, Transform3D(Basis(rt, fw.cross(rt), fw) * 1.15, b.p))
