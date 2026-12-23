class_name Livestock extends Node3D
## Sheep and cattle of the green map. They graze between the walls, look at a car, step aside when it comes close and call now and then.
var world: World
var car: Vehicle
var weather: Weather
var sound: Sound
var all: Array[Beast] = []
var groups := []            # what stands in each: kind, how many
var call_t := 6.0
var tries := 0
const KINDS := {sheep = [.49, 2.25, 6.5, 1.0], cow = [.71, 3.28, 3.5, 2.0], highland = [.61, 2.8, 4.0, 1.8]} # speeds at which the clips do not slide; how close it lets a car, m; room it needs

class Beast:
	var kind := ""
	var group := 0
	var node := Node3D.new()
	var anim: AnimationPlayer
	var coat: MeshInstance3D
	var slot := 0
	var near := false
	var pos := Vector3(1e6, 0, 0)
	var yaw := 0.0
	var goal := 0.0
	var speed := 0.0
	var want := 0.0
	var state := "eat"
	var t := 0.0
	var size := 1.0

func build() -> void:
	groups = [["sheep", 9], ["sheep", 8], ["sheep", 7], ["cow", 6], ["cow", 5], ["highland", 4]]
	for g in groups.size(): for i in groups[g][1]: all.append(_make(groups[g][0], g, randf_range(.90, 1.08) if i % 5 != 4 else .62))

var plain := {}
var shaggy := {}
func _coat(kind: String, h: float) -> ShaderMaterial: var s := ShaderMaterial.new(); s.shader = load("res://shaders/fur.gdshader"); s.set_shader_parameter("h", h); s.set_shader_parameter("dens", {sheep = 95.0, cow = 260.0, highland = 120.0}[kind]); return s
func _make(kind: String, g: int, size: float) -> Beast:
	var b := Beast.new(); b.kind = kind; b.group = g; b.size = size; var m: Node3D = (load("res://assets/animals/%s.glb" % kind) as PackedScene).instantiate(); m.scale = Vector3.ONE * size; b.node.add_child(m); b.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; b.node.visible = false; add_child(b.node); b.anim = m.find_child("AnimationPlayer", true, false)
	for a in b.anim.get_animation_list(): b.anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	if not plain.has(kind):
		plain[kind] = _coat(kind, -1.0); var next: ShaderMaterial = null
		for i in range(6, -1, -1): var s := _coat(kind, i / 6.0); s.next_pass = next; next = s
		shaggy[kind] = next
	for o: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.visibility_range_end = 420
		for i in o.mesh.get_surface_count():
			var n := o.mesh.surface_get_material(i).resource_name if o.mesh.surface_get_material(i) else ""
			if n == "fur": b.coat = o; b.slot = i; o.set_surface_override_material(i, plain[kind])
			else: var s := StandardMaterial3D.new(); s.albedo_color = {eye = Color(.03, .02, .015), nose = Color(.10, .07, .07), horn = Color(.62, .54, .40)}.get(n, Color(.2, .2, .2)); s.roughness = {eye = .06, nose = .3}.get(n, .55); o.set_surface_override_material(i, s)
	return b

func ok(p: Vector3) -> bool:
	if absf(p.x) > 1980 or absf(p.z) > 1980 or p.y < 7: return false
	var m := world.surface(p.x, p.z); return m.r < .12 and m.b < .3 and world.normal(p.x, p.z).y > .90 and world.water(p.x, p.z) < -900 and world.shore_at(p.x, p.z).x > 45.0

## Sets a herd down around a point; false when the ground is no good.
func settle(g: int, c: Vector3) -> bool:
	var spots: Array[Vector3] = []; var n: int = groups[g][1]; var room: float = KINDS[groups[g][0]][3]
	for k in 90:
		var a := randf() * TAU; var r := sqrt(randf()) * (9.0 + n * room); var p := c + Vector3(cos(a) * r, 0, sin(a) * r); p.y = world.height(p.x, p.z)
		if ok(p) and spots.all(func(q: Vector3) -> bool: return q.distance_to(p) > room * 1.3): spots.append(p)
		if spots.size() == n: break
	if spots.size() < n: return false
	var i := 0
	for b in all: if b.group == g: b.pos = spots[i]; b.yaw = randf() * TAU; b.goal = b.yaw; b.state = "eat"; b.t = randf_range(1, 12); b.speed = 0; b.want = 0; i += 1
	return true

func _process(dt: float) -> void:
	var cp := car.global_position; tries += 1
	if tries % 20 == 0:
		var g := (tries / 20) % groups.size(); var near := 1e9; for b in all: if b.group == g: near = minf(near, b.pos.distance_to(cp))
		if near > 360.0: var a := randf() * TAU; var r := randf_range(110, 270); var c := cp + Vector3(cos(a) * r, 0, sin(a) * r); if all.all(func(b: Beast) -> bool: return b.group == g or b.pos.distance_to(c) > 45.0): settle(g, c)
	var cam := get_viewport().get_camera_3d(); var eye := cam.global_position if cam else cp
	for b in all:
		var away := b.pos - cp; away.y = 0; var dist := away.length(); b.node.visible = dist < 420; if dist > 420: continue
		var K: Array = KINDS[b.kind]; b.t -= dt; var fear: float = K[2] + absf(car.speed) * .55
		if dist < fear and b.state != "run": b.state = "run"; b.t = randf_range(1.6, 3.4)
		elif dist < fear * 2.6 and b.state == "eat" and absf(car.speed) > 1.0: b.state = "look"; b.t = randf_range(3, 7)
		match b.state:
			"run": b.want = K[1] * (1.0 if b.kind != "sheep" else 1.35); b.goal = atan2(away.x, away.z) + sin(b.pos.x * 3.0) * .4; if b.t < 0 and dist > fear * 1.4: b.state = "look"; b.t = randf_range(2, 6)
			"walk": b.want = K[0] * .8; if b.t < 0: b.state = "eat"; b.t = randf_range(8, 24)
			_: b.want = 0; if b.t < 0: b.state = ["eat", "eat", "eat", "idle", "look", "walk"].pick_random(); b.t = randf_range(5, 16) if b.state != "walk" else randf_range(2, 6); b.goal = b.yaw + randf_range(-1.6, 1.6) if b.state == "walk" else b.yaw
		if b.want > 0:
			var f := Vector3(sin(b.goal), 0, cos(b.goal)); var n := b.pos + f * (b.want * .8 + 1.4); n.y = world.height(n.x, n.z)
			if not ok(n): b.goal += dt * 6.0; if b.state == "walk": b.state = "eat"; b.t = 6.0
		b.speed = move_toward(b.speed, b.want, dt * 5.0); b.yaw = lerp_angle(b.yaw, b.goal, 1.0 - exp(-dt * (4.0 if b.speed > 1.5 else 1.4) * float(b.speed > .05 or b.want > 0))); var to := b.pos + Vector3(sin(b.yaw), 0, cos(b.yaw)) * b.speed * dt; to.y = world.height(to.x, to.z)
		if world.normal(to.x, to.z).y > .8 and world.water(to.x, to.z) < -900: b.pos = to
		b.pos.y = world.height(b.pos.x, b.pos.z); var up := world.normal(b.pos.x, b.pos.z).lerp(Vector3.UP, .4).normalized(); var fw := Vector3(sin(b.yaw), 0, cos(b.yaw)); fw = (fw - up * fw.dot(up)).normalized(); b.node.global_transform = Transform3D(Basis(up.cross(fw), up, fw), b.pos)
		var clip := b.state if b.speed < .12 else "run" if b.speed > K[0] * 1.5 else "walk"; if clip == "run" and b.speed < .12 or clip == "walk" and b.speed < .12: clip = "look"
		if b.anim.current_animation != clip: b.anim.play(clip, .4); b.anim.seek(randf() * b.anim.current_animation_length)
		b.anim.speed_scale = b.speed / (K[1] * b.size) if clip == "run" else b.speed / (K[0] * b.size) if clip == "walk" else 1.0
		var d := eye.distance_to(b.pos); var close := d < (22.0 if b.near else 19.0); if close != b.near: b.near = close; b.coat.set_surface_override_material(b.slot, shaggy[b.kind] if close else plain[b.kind])
	call_t -= dt
	if call_t < 0:
		call_t = randf_range(5, 17); var who := all.filter(func(b: Beast) -> bool: return b.pos.distance_to(cp) < 170)
		if who.size() > 0 and weather.night < .6:
			var b: Beast = who.pick_random(); var p := AudioStreamPlayer3D.new(); p.stream = sound._stream("sheep%d" % randi_range(1, 3) if b.kind == "sheep" else "cow%d" % randi_range(1, 2)); p.volume_db = -9; p.unit_size = 13; p.max_distance = 260; p.pitch_scale = randf_range(.92, 1.08) * (1.25 if b.size < .7 else 1.0); add_child(p); p.global_position = b.pos + Vector3.UP; p.finished.connect(p.queue_free); p.play()
