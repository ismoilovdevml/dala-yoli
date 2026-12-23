extends Node
## Road cars side by side on an endless flat asphalt pad high above the map: acceleration, top speed, braking, cornering and drifting.
## PART=line|turn|drift, ONLY=a,b picks cars. Run headless with --fixed-fps 120.
const REAL := {"porsche": [3.9, 318], "mustang": [3.6, 320], "cobra": [4.3, 265], "hummer": [3.7, 170], "challenger": [3.9, 320], "huracan": [3.2, 325], "ferrari": [3.0, 330], "m4": [4.1, 250], "lc300": [6.8, 210]}
var g: Node
var cars: Array[Vehicle] = []
func _ready() -> void:
	g.weather.day_minutes = 1e9; g.weather.flow = false; g.weather.kind = 0; g.weather.jump(); g.car.auto_input = true; g.car.freeze = true
	var pad := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(9000, 20, 18000); cs.shape = bx; pad.add_child(cs); pad.position = Vector3(0, 1490, 5000); g.add_child(pad)
	var only := OS.get_environment("ONLY").split(",", false); var ids: Array = Vehicle.SPORTS.keys() + ["lc300", "hummer"]
	for k: String in ids:
		if only.size() > 0 and not k in only: continue
		var c := Vehicle.new(); c.world = g.world; c.weather = g.weather; c.auto_input = true; c.ground = "asphalt"; g.add_child(c); c.setup(k); cars.append(c)
	call_deferred("_run", OS.get_environment("PART"))
func _reset(v := 0.0) -> void:
	for i in cars.size():
		var c := cars[i]; c.global_transform = Transform3D(Basis(), Vector3((i - 4) * 400.0, 1500.35, -1500)); c.linear_velocity = Vector3(0, 0, v); c.angular_velocity = Vector3.ZERO; c.prev_v = c.linear_velocity; c.steer = 0; c.gear = 1; c.drive(0, 0, 0, 0)
		for w in c.wheels: w.w = v / w.r; w.z = Vector2.ZERO; w.s = 0; w.ps = 0
func _step() -> void: await get_tree().physics_frame
func _tail(c: Vehicle) -> float: var v := c.global_basis.inverse() * c.linear_velocity; return rad_to_deg(atan2(v.x, maxf(v.z, .5)))
func _run(part: String) -> void:
	if part != "turn" and part != "drift":
		_reset(); for i in 120: await _step()
		var t100 := {}; var t200 := {}; var q := {}; var top := {}; var z0 := {}; for c in cars: z0[c] = c.global_position.z
		for i in 120 * 75:
			for c in cars:
				c.drive(1, 0, 0, 0); var kmh := c.speed * 3.6
				if kmh >= 100 and not t100.has(c): t100[c] = i / 120.0
				if kmh >= 200 and not t200.has(c): t200[c] = i / 120.0
				if c.global_position.z - z0[c] > 402 and not q.has(c): q[c] = [i / 120.0, kmh]
				top[c] = kmh
			await _step()
		_reset(100 / 3.6); for i in 30: await _step()
		var b := {}; for c in cars: b[c] = [c.global_position.z, c.speed]
		for i in 720:
			for c in cars: c.drive(0, 1 if c.speed > .3 else 0.0, 0, 0 if c.speed > .3 else 1); if c.speed < .5 and b[c].size() == 2: b[c].append(c.global_position.z)
			await _step()
		for c in cars: print("KM %-10s 0-100 %.1f s (real %.1f)  0-200 %.1f s  402 m %.1f s at %.0f  top %.0f km/h (real %d)  100-0 in %.1f m" % [c.kind, t100.get(c, -1), REAL[c.kind][0], t200.get(c, -1), q.get(c, [-1, 0])[0], q.get(c, [-1, 0])[1], top[c], REAL[c.kind][1], (b[c][2] - b[c][0]) * pow(100 / 3.6 / b[c][1], 2) if b[c].size() > 2 else -1.0])
	if part != "line" and part != "drift":
		var best := {}; var tail := {}; var roll := {}; _reset(18); for c in cars: best[c] = 0.0; tail[c] = 0.0; roll[c] = 0.0
		for i in 120 * 16: # a steady bend, slowly tighter
			for c in cars:
				c.drive(clampf((18.0 - c.speed) * .5 + .15, 0, 1), 0, minf(i / 1400.0, 1), 0); var av := absf(c.angular_velocity.y * c.speed) / 9.81
				if i > 240: best[c] = maxf(best[c], lerpf(best[c], av, .05)); tail[c] = maxf(tail[c], absf(_tail(c))); roll[c] = maxf(roll[c], rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1))))
			await _step()
		for c in cars: print("KM %-10s holds %.2f g in a bend, tail out %.0f deg, leans %.1f deg" % [c.kind, best[c], tail[c], roll[c]])
		_reset(27.8); var spun := {}; for c in cars: spun[c] = 0.0
		for i in 120 * 5: # full lock at 100 km/h, left, right, then hands off: the aids must keep it straight
			var t := i / 120.0; for c in cars: c.drive(.2, 0, 1.0 if t < .7 else (-1.0 if t < 1.7 else 0.0), 0); spun[c] = maxf(spun[c], absf(_tail(c)))
			await _step()
		for c in cars: print("KM %-10s swerve at 100: tail out %.0f deg, at the end %.0f deg, tilt %.0f" % [c.kind, spun[c], absf(_tail(c)), rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1)))])
	if part != "line" and part != "turn":
		var held := {}; var mx := {}; var dir := {}; _reset(16.7); for c in cars: c.aids = false; held[c] = 0.0; mx[c] = 0.0; dir[c] = 0.0
		for i in 120 * 9: # flick with the handbrake, then full throttle: a keyboard player steers against the slide
			var t := i / 120.0
			for c in cars:
				var a := _tail(c); mx[c] = maxf(mx[c], absf(a)); if t > 1.5 and absf(a) > 12 and absf(a) < 65 and c.speed > 6: held[c] += 1 / 120.0
				if t < .9: c.drive(.3, 0, 1, 1.0 if t > .3 and t < .75 else 0.0)
				else: c.drive(1.0 if absf(a) < 32 else .55, 0, 1.0 if absf(a) < 22 else (0.0 if absf(a) < 36 else -1.0), 0)
			await _step()
		for c in cars: print("KM %-10s drift: held %.1f of 7.5 s, largest angle %.0f deg, speed at the end %.0f km/h" % [c.kind, held[c], mx[c], c.speed * 3.6])
	get_tree().quit()
