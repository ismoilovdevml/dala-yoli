extends Node
## OFFROAD_TEST=audit : every car on flat asphalt and on a 30 % slope: 0-100 km/h, coasting, reverse, a drop from 1.5 m, standing on the handbrake, trembling at rest. Headless with --fixed-fps 120; ONLY=a,b picks cars.
var g: Node
var cars: Array[Vehicle] = []
var out := {}
func _ready() -> void:
	g.weather.day_minutes = 1e9; g.weather.flow = false; g.weather.kind = 0; g.weather.jump(); g.car.auto_input = true; g.car.freeze = true
	_pad(Vector3(0, 1490, 5000), 0.0); _pad(Vector3(0, 2490, 0), atan(.30)); var only := OS.get_environment("ONLY").split(",", false)
	for k: String in Vehicle.garage():
		if only.size() > 0 and not k in only: continue
		var c := Vehicle.new(); c.world = g.world; c.weather = g.weather; c.auto_input = true; c.ground = "asphalt"; g.add_child(c); c.setup(k); cars.append(c); out[c] = []
	_run.call_deferred()
func _pad(at: Vector3, tilt: float) -> void:
	var pad := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(4000, 20, 14000 if tilt == 0 else 400); cs.shape = bx; pad.add_child(cs); pad.position = at; pad.rotation.x = tilt; g.add_child(pad)
func _put(y: float, z: float, v := 0.0, tilt := 0.0) -> void:
	for i in cars.size():
		var c := cars[i]; c.global_transform = Transform3D(Basis(Vector3.RIGHT, tilt), Vector3((i - 13) * 60.0, y, z)); c.linear_velocity = Vector3(0, 0, v); c.angular_velocity = Vector3.ZERO; c.prev_v = c.linear_velocity; c.steer = 0; c.gear = 1; c.drive(0, 0, 0, 0)
		for w in c.wheels: w.w = v / w.r; w.z = Vector2.ZERO; w.s = 0; w.ps = 0
func _go(n: int, f: Callable) -> void:
	for i in n:
		for c in cars: f.call(c, i)
		await get_tree().physics_frame
func _run() -> void:
	_put(1500.4, -1500); await _go(600, func(c: Vehicle, _i: int) -> void: c.drive(0, 0, 0, 1))
	var a := {}; for c in cars: a[c] = [0.0, 0.0]
	await _go(240, func(c: Vehicle, _i: int) -> void: c.drive(0, 0, 0, 1); a[c][0] = maxf(a[c][0], c.linear_velocity.length()); a[c][1] = maxf(a[c][1], c.angular_velocity.length()))
	for c in cars: out[c].append("rest %.1f mm/s %.2f deg/s" % [a[c][0] * 1000, rad_to_deg(a[c][1])])
	var t := {}; await _go(120 * 16, func(c: Vehicle, i: int) -> void: c.drive(1, 0, 0, 0); if c.speed * 3.6 >= 100 and not t.has(c): t[c] = i / 120.0)
	for c in cars: out[c].append("0-100 %.1f s" % t.get(c, -1.0))
	_put(1500.4, -1500, 27.8); await _go(1200, func(c: Vehicle, _i: int) -> void: c.drive(0, 0, 0, 0))
	for c in cars: out[c].append("coast 100 > %.0f in 10 s" % (c.speed * 3.6))
	_put(1500.4, 0); await _go(840, func(c: Vehicle, _i: int) -> void: c.drive(0, 1, 0, 0))
	for c in cars: out[c].append("reverse %.0f" % (c.linear_velocity.z * 3.6))
	_put(1501.5, 0, 12.0); var top := {}; for c in cars: top[c] = 0.0
	await _go(420, func(c: Vehicle, i: int) -> void: c.drive(0, 0, 0, 0); if i > 100: top[c] = maxf(top[c], c.global_position.y - 1500.0))
	for c in cars: out[c].append("drop: bounce %.2f m, tilt %.0f" % [top[c], rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1)))])
	_put(2500.9, 0, 0, atan(.30)); await _go(300, func(c: Vehicle, _i: int) -> void: c.drive(0, 0, 0, 1)); var p := {}; for c in cars: p[c] = c.global_position
	await _go(600, func(c: Vehicle, _i: int) -> void: c.drive(0, 0, 0, 1))
	for c in cars: out[c].append("slope creep %.0f mm" % (p[c].distance_to(c.global_position) * 1000)); print("KM %-16s %s" % [c.kind, " | ".join(out[c])])
	get_tree().quit()
