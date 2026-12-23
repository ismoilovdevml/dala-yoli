extends Node
## OFFROAD_TEST=feel [ONLY=hilux,tacoma] : what a player with a keyboard feels: a full turn of the wheel at speed, letting go, a flick left and right, the first moments of braking.
## slide: angle between where the car points and where it goes; side: sideways pull, g. Headless with --fixed-fps 120.
var g: Node
var cars: Array[Vehicle] = []
func _ready() -> void: call_deferred("_run")
func _press(c: Vehicle, gas: float, brk: float, turn: float) -> void:
	if c.has_method("keys"): c.call("keys", gas, brk, turn, 0.0, 1 / 120.0)
	else: c.drive(gas, brk, turn, 0)
func _start(ground: String, v: float) -> void:
	for i in cars.size():
		var c := cars[i]; c.ground = ground; c.global_transform = Transform3D(Basis(), Vector3((i - 3) * 700.0, 1500.5, -1500)); c.linear_velocity = Vector3(0, 0, v); c.angular_velocity = Vector3.ZERO; c.prev_v = c.linear_velocity; c.steer = 0; c.gear = 1; c.drive(0, 0, 0, 0)
		for w in c.wheels: w.w = v / w.r; w.z = Vector2.ZERO; w.s = 0; w.ps = 0
	for i in 100:
		for c in cars: _press(c, .3, 0, 0); c.linear_velocity.z = maxf(c.linear_velocity.z, v)
		await get_tree().physics_frame
func _slide(c: Vehicle) -> float: var v := c.global_basis.inverse() * c.linear_velocity; return absf(rad_to_deg(atan2(v.x, maxf(v.z, .5)))) if c.linear_velocity.length() > 3 else 0.0
func _run() -> void:
	g.weather.day_minutes = 1e9; g.weather.flow = false; g.weather.kind = 0; g.weather.jump(); g.car.auto_input = true; g.car.freeze = true
	var pad := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(12000, 20, 6000); cs.shape = bx; pad.add_child(cs); pad.position = Vector3(0, 1490, 0); g.add_child(pad)
	var only := OS.get_environment("ONLY").split(",", false); if only.is_empty(): only = PackedStringArray(["tacoma", "hilux", "lc300", "wrangler", "challenger", "huracan"])
	for k in only: var c := Vehicle.new(); c.world = g.world; c.weather = g.weather; c.auto_input = true; g.add_child(c); c.setup(k); cars.append(c)
	for ground: String in ["dirt", "grass", "asphalt"]:
		for kmh: float in [40.0, 70.0]:
			await _start(ground, kmh / 3.6); var r := {}
			for c in cars: r[c] = {side = 0.0, slide = 0.0, t = -1.0, yaw = 0.0, tilt = 0.0, flick = 0.0, sum = 0.0}
			for i in 240: # two seconds of full left with half the throttle
				for c in cars:
					_press(c, .5, 0, 1); var q: Dictionary = r[c]; var yr := c.angular_velocity.y; q.slide = maxf(q.slide, _slide(c)); q.yaw = maxf(q.yaw, yr); q.tilt = maxf(q.tilt, rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1)))); if q.t < 0 and yr * c.linear_velocity.length() > 3.0: q.t = i / 120.0
					if i >= 120: q.sum += c.angular_velocity.y * c.linear_velocity.length() / 9.81 / 120.0
				await get_tree().physics_frame
			await _start(ground, kmh / 3.6)
			for i in 260: # left, right, hands off
				for c in cars: _press(c, .4, 0, 1.0 if i < 60 else -1.0 if i < 130 else 0.0); r[c].flick = maxf(r[c].flick, _slide(c))
				await get_tree().physics_frame
			for c in cars: var q: Dictionary = r[c]; print("KM %-7s %d %-10s bend %.2f g, slide %4.1f deg, pull .3 g after %.2f s, leans %.1f deg | flick slide %4.1f deg, left over %.1f" % [ground, kmh, c.kind, q.sum, q.slide, q.t, q.tilt, q.flick, _slide(c)])
	for ground: String in ["dirt", "asphalt"]:
		await _start(ground, 60 / 3.6); var r := {}; for c in cars: r[c] = {z = c.global_position.z, half = -1.0, stop = -1.0, pk = 0.0, v = c.speed}
		for i in 720:
			for c in cars: var q: Dictionary = r[c]; if q.stop < 0: _press(c, 0, 1, 0); var a := -c.g_force.z; q.pk = maxf(q.pk, a); if q.half < 0 and a > .4: q.half = i / 120.0
			for c in cars: var q: Dictionary = r[c]; if q.stop < 0 and c.speed < .5: q.stop = c.global_position.z - q.z; c.drive(0, 0, 0, 1)
			await get_tree().physics_frame
		for c in cars: var q: Dictionary = r[c]; print("KM brake %-7s 60 %-10s stops in %.1f m, .4 g after %.2f s, most %.2f g" % [ground, c.kind, q.stop, q.half, q.pk])
	get_tree().quit()
