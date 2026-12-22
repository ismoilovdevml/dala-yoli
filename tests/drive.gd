extends Node
## OFFROAD_TEST=drive CASE=<name> [CAR=id] : scripted drives, run headless with --fixed-fps 120 (faster than real time).
var g: Node
var c: Vehicle
func _wait(s: float) -> void:
	for i in int(s * 120): await get_tree().physics_frame
func _yaw_to(p: Vector3) -> float: var d := p - c.global_position; return wrapf(atan2(d.x, d.z) - atan2(c.global_basis.z.x, c.global_basis.z.z), -PI, PI)
func _tilt() -> float: return rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1)))
func _ready() -> void:
	c = g.car; c.auto_input = true; g.weather.day_minutes = 1e9; g.weather.kind = 0; g.weather.jump(); var k := OS.get_environment("CASE"); if OS.has_environment("CAR"): c.setup(OS.get_environment("CAR"))
	if OS.has_environment("POWER"): c.choose("power", int(OS.get_environment("POWER")))
	if OS.has_environment("SEASON"): g.weather.season = int(OS.get_environment("SEASON")); g.weather.kind = 2; g.weather.jump()
	call_deferred("_run", k)
func _run(k: String) -> void:
	var w: World = g.world; var tr: Array = w.info.trails
	match k:
		"rest": # settles, then must not creep or jitter
			c.place(w.poi("start"), .9); c.drive(0, 1, 0, 1); await _wait(3); var p := c.global_position; var lo := 1e9; var hi := -1e9
			for i in 360: await get_tree().physics_frame; lo = minf(lo, c.global_position.y); hi = maxf(hi, c.global_position.y)
			print("KM rest %s: drift %.3f m, vertical jitter %.4f m, tilt %.1f, ride %s" % [c.kind, p.distance_to(c.global_position), hi - lo, _tilt(), c.wheels.map(func(x: Vehicle.Wheel) -> String: return "%.2f" % x.s)])
		"slope": # steepest open ground near the lake that is 18-24 degrees
			var r := RandomNumberGenerator.new(); r.seed = 3; var n := 0
			while n < 3:
				var x := r.randf_range(-1300, 900); var z := r.randf_range(-1200, 1200); var nn := w.normal(x, z); var m := w.surface(x, z); var a := rad_to_deg(acos(nn.y))
				if a < 18 or a > 24 or m.b > .1 or w.water(x, z) > -900 or w.height(x, z) > 230: continue
				n += 1; var p0 := Vector3(x, 0, z); w.collide(p0); c.place(p0, atan2(-nn.x, -nn.z)); c.drive(0, 1, 0, 1); await _wait(1.5); var p := c.global_position; await _wait(4); var held := p.distance_to(c.global_position); p = c.global_position; c.low_range = true
				for i in 6 * 120: c.drive(.9, 0, 0, 0); await get_tree().physics_frame
				c.low_range = false; print("KM slope %.0f deg on %s: brake drift %.2f m in 4 s; low range climbed %.1f m up, tilt %.0f" % [a, c.wheels[0].surf, held, c.global_position.y - p.y, _tilt()])
		"park": # handbrake left on, engine off, on the steepest ground a car can stand on
			var r := RandomNumberGenerator.new(); r.seed = 3; var n := 0
			while n < 4:
				var x := r.randf_range(-1300, 900); var z := r.randf_range(-1200, 1200); var nn := w.normal(x, z); var m := w.surface(x, z); var a := rad_to_deg(acos(nn.y))
				if a < 12 + n * 3 or a > 15 + n * 3 or m.b > .1 or w.water(x, z) > -900 or w.height(x, z) > 230: continue
				var p0 := Vector3(x, 0, z); w.collide(p0); c.place(p0, atan2(-nn.x, -nn.z) + (PI if n % 2 == 1 else 0.0)); c.drive(0, 1, 0, 1); await _wait(1.5); c.parked = true; if c.ignition: c.toggle_engine()
				var p := c.global_position; for i in 8 * 120: c.drive(0, 0, 0, 0); await get_tree().physics_frame
				print("KM park %.0f deg on %s, nose %s: moved %.2f m in 8 s" % [a, c.wheels[2].surf, "down" if n % 2 == 1 else "up", p.distance_to(c.global_position)]); n += 1
		"descent": # engine braking: rolls down a 15-20 degree slope in 4L with both feet off the pedals
			var r := RandomNumberGenerator.new(); r.seed = 5; var n := 0
			while n < 2:
				var x := r.randf_range(-1300, 900); var z := r.randf_range(-1200, 1200); var nn := w.normal(x, z); var a := rad_to_deg(acos(nn.y)); var m := w.surface(x, z); var e := Vector3(x, 0, z) + Vector3(nn.x, 0, nn.z).normalized() * 30.0
				if a < 15 or a > 20 or m.b > .1 or w.water(x, z) > -900 or w.height(x, z) > 230 or rad_to_deg(acos(w.normal(e.x, e.z).y)) < 13: continue
				n += 1; var p0 := Vector3(x, 0, z); w.collide(p0); c.place(p0, atan2(nn.x, nn.z)); c.low_range = true; var top := 0.0
				for i in 5 * 120: c.drive(0, 0, 0, 0); await get_tree().physics_frame; top = maxf(top, c.speed)
				print("KM descent %.0f deg %s: top %.1f km/h in 5 s, gear %d, low range" % [a, c.kind, top * 3.6, c.gear])
		"river": # parks in the river sideways to the stream, brakes off, and measures what the water does
			var best := Vector3.ZERO; var bk := Vector2i.ZERO
			for q: Vector2i in w.current: var p := Vector3(q.x * 4 + 2, 0, q.y * 4 + 2); var d := w.water(p.x, p.z) - w.height(p.x, p.z); if d > .55 and d < 1.0 and w.current[q].length() > best.length(): best = w.current[q]; bk = q
			var at := Vector3(bk.x * 4 + 2, 0, bk.y * 4 + 2); w.collide(at); c.place(at, atan2(best.x, best.z) + PI / 2); var h0 := atan2(c.global_basis.z.x, c.global_basis.z.z); var p0 := c.global_position
			for i in 6 * 120: c.drive(0, 0, 0, 0); await get_tree().physics_frame
			var mv := c.global_position - p0; print("KM river current %.1f m/s, depth %.2f: moved %.1f m, downstream %.1f, turned %.0f deg" % [best.length(), w.water(at.x, at.z) - w.height(at.x, at.z), mv.length(), mv.dot(best.normalized()), rad_to_deg(wrapf(atan2(c.global_basis.z.x, c.global_basis.z.z) - h0, -PI, PI))])
		"surf": # stands axle-deep in the breakers
			var s := w.poi("surf"); var at := s
			for i in 60: var h := w.height(s.x + i * 2, s.z); if h < -.5: at = Vector3(s.x + i * 2, 0, s.z); break
			w.collide(at); c.place(at, .3); var p0 := c.global_position; var lo := 1e9; var hi := -1e9; var far := 0.0; var wh := 0.0; var t := 0.0
			while t < 14: w.clock += 0.0; c.drive(0, 0, 0, 0); await get_tree().physics_frame; t += 1 / 120.0; lo = minf(lo, c.global_position.y); hi = maxf(hi, c.global_position.y); far = maxf(far, p0.distance_to(c.global_position)); wh = maxf(wh, w.wave(c.global_position.x, c.global_position.z).x)
			print("KM surf at depth %.2f: waves up to %.2f m, car lifted %.2f m, carried up to %.1f m" % [-w.height(at.x, at.z), wh, hi - lo, far])
		"winch": # stuck across a slope: the cable alone has to bring the car up
			var t: Array = tr[4]; c.place(Vector3(t[3][0], 0, t[3][1]), 0.0); await _wait(1); var got := c.toggle_winch(); var p0 := c.global_position; var d0 := p0.distance_to(c.anchor)
			for i in 10 * 120: c.drive(0, 0, 0, 0); await get_tree().physics_frame
			print("KM winch to %s: %.1f m away, %.1f m after 10 s" % [got, d0, c.global_position.distance_to(c.anchor)])
		"accel":
			var L: Array = tr[int(OS.get_environment("TRAIL"))]; c.place(Vector3(L[2][0], 0, L[2][1]), atan2(L[3][0] - L[2][0], L[3][1] - L[2][1])); await _wait(1); var t := 0.0; var t50 := -1.0; var i := 3; var top := 0.0; var p := c.global_position
			while t < 14 and i < L.size() - 1:
				if Vector2(L[i][0] - c.global_position.x, L[i][1] - c.global_position.z).length() < 9: i += 1; continue
				c.drive(1, 0, clampf(_yaw_to(Vector3(L[i][0], 0, L[i][1])) * 2, -1, 1), 0); await get_tree().physics_frame; t += 1 / 120.0; top = maxf(top, c.speed); if t50 < 0 and c.speed > 13.9: t50 = t
			var v := c.speed; p = c.global_position; t = 0
			while c.speed > .5 and t < 9: c.drive(0, 1, 0, 0); await get_tree().physics_frame; t += 1 / 120.0
			print("KM accel %s: 0-50 km/h %.1f s, top %.0f km/h, braking from %.0f km/h: %.0f m, surface %s" % [c.kind, t50, top * 3.6, v * 3.6, p.distance_to(c.global_position), c.wheels[0].surf])
		"trail": # follow one trail for up to 75 s at a sensible pace
			var id := int(OS.get_environment("TRAIL")); var L: Array = tr[id]; c.place(Vector3(L[1][0], 0, L[1][1]), atan2(L[2][0] - L[1][0], L[2][1] - L[1][1])); await _wait(1); var i := 2; var t := 0.0; var dist := 0.0; var last := c.global_position; var maxd := 0.0; var tilt := 0.0; var resets := 0; var stuck := 0.0; var air := 0; var surf := {}
			while t < 75 and i < L.size() - 2:
				var p := c.global_position; var q := Vector2(p.x, p.z)
				while i < L.size() - 2 and Vector2(L[i][0], L[i][1]).distance_to(q) < 7.0 + c.speed * .35: i += 1
				var y := _yaw_to(Vector3(L[i][0], 0, L[i][1])); var y2 := _yaw_to(Vector3(L[mini(i + 2, L.size() - 1)][0], 0, L[mini(i + 2, L.size() - 1)][1])); var want := lerpf(15.0, 4.5, clampf(maxf(absf(y), absf(y2) * .8) * 1.5, 0, 1)); c.drive(clampf((want - c.speed) * .5, 0, 1), clampf((c.speed - want - 1.5) * .25, 0, 1), clampf(y * 2.2, -1, 1), 0)
				await get_tree().physics_frame; t += 1 / 120.0; dist += c.global_position.distance_to(last); last = c.global_position; tilt = maxf(tilt, _tilt()); surf[c.wheels[0].surf] = surf.get(c.wheels[0].surf, 0) + 1; var near := 1e9
				for j in range(maxi(i - 6, 0), i + 1): near = minf(near, Vector2(L[j][0], L[j][1]).distance_to(q))
				maxd = maxf(maxd, near); if not c.wheels.any(func(x: Vehicle.Wheel) -> bool: return x.contact): air += 1
				if OS.has_environment("TRACE") and _tilt() > 28 and Engine.get_physics_frames() % 12 == 0:
					var n := w.normal(p.x, p.z); print("KM   t%.1f at %.1f,%.1f tilt %.0f ground %.0f v %.1f steer %.2f h-g %.2f loads %s surf %s hits %s" % [t, p.x, p.z, _tilt(), rad_to_deg(acos(n.y)), c.speed, c.steer, p.y - w.height(p.x, p.z), c.wheels.map(func(x: Vehicle.Wheel) -> int: return int(x.load / 100) if x.contact else -1), c.wheels.map(func(x: Vehicle.Wheel) -> String: return x.surf), c.get_colliding_bodies().map(func(b: Node) -> String: return b.get_class())])
				stuck = stuck + 1 / 120.0 if absf(c.speed) < .4 and t > 3 else 0.0
				if stuck > 3 or _tilt() > 80: resets += 1; stuck = 0; print("KM   trouble at %.0f,%.0f tilt %.0f speed %.1f gear %d throttle %.1f touching %s | %s" % [q.x, q.y, _tilt(), c.speed, c.gear, c.throttle, c.get_colliding_bodies().map(func(b: Node) -> String: return b.name), c.wheels.map(func(x: Vehicle.Wheel) -> String: return "%s v%.0f load%.1f dig%.2f s%.2f water%.1f" % [x.surf, x.w * x.r, x.load / 1000, x.dig, x.s, x.water])]); i = mini(i + 3, L.size() - 2); c.place(Vector3(L[i - 1][0], 0, L[i - 1][1]), atan2(L[i][0] - L[i - 1][0], L[i][1] - L[i - 1][1])); last = c.global_position
			print("KM trail %d %s: %.0f m in %.0f s = %.0f km/h, off line max %.1f m, tilt max %.0f, airborne %.1f s, resets %d, surfaces %s, mud %.2f" % [id, c.kind, dist, t, dist / t * 3.6, maxd, tilt, air / 120.0, resets, surf.keys(), c.mud])
	get_tree().quit()
