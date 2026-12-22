extends Node
## OFFROAD_TEST=stuck [CAR=hilux] [N=40] [WET=0..1] [LOCK=1] [TRACE=1] [STEEP=1: up to 30 degrees] : full throttle in 4H from random spots all over the map, the way a player leaves the trail.
## Counts how often the car gets stuck, on what and why (headless, --fixed-fps 120).
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; var c: Vehicle = g.car; c.auto_input = true; c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux"); var we: Weather = g.weather; we.day_minutes = 1e9; we.season = 1; we.kind = 0; we.jump(); we.set_process(false); we.wetness = float(OS.get_environment("WET")) if OS.has_environment("WET") else 0.0
	c.lock = OS.has_environment("LOCK"); var r := RandomNumberGenerator.new(); r.seed = 21; var n := int(OS.get_environment("N")) if OS.has_environment("N") else 40; var done := 0; var bad := 0; var lost := 0; var sum := 0.0; var by := {}; var v5 := 0.0; g.set_physics_process(true)
	while done < n:
		var p := Vector3(r.randf_range(-1300, 1100), 0, r.randf_range(-1300, 1700)); var a := r.randf() * TAU; var f := Vector3(sin(a), 0, cos(a)); var ok := true
		for k in 8: var q := p + f * k * 8.0; if w.water(q.x, q.z) > -900 or w.normal(q.x, q.z).y < (.87 if OS.has_environment("STEEP") else .93) or w.lava(q.x, q.z) or w.surface(q.x, q.z).b > .35: ok = false
		if not ok: continue
		done += 1; w.collide(p); c.place(p, a); c.drive(0, 1, 0, 0); for i in 60: await get_tree().physics_frame
		var p0 := c.global_position; var s := c.wheels[0].surf; var hit := 0; var why := {}; var fast := 0.0
		for i in 6 * 120:
			var yaw := wrapf(a - atan2(c.global_basis.z.x, c.global_basis.z.z), -PI, PI); c.drive(1, 0, clampf(yaw * 2.0, -1, 1), 0); await get_tree().physics_frame; fast = maxf(fast, c.speed)
			for b in c.get_colliding_bodies(): why[b.get_class()] = why.get(b.get_class(), 0) + 1
			hit += int(c.get_contact_count() > 0)
		var d := Vector2(c.global_position.x - p0.x, c.global_position.z - p0.z).length(); sum += d; v5 += fast; var rise := (c.global_position.y - p0.y) / maxf(d, 1.0)
		if d < 22.0 or absf(c.speed) < 1.0:
			var q0 := c.global_position; for i in 5 * 120: c.drive(0, 1, .4, 0); await get_tree().physics_frame
			var back := c.global_position.distance_to(q0); lost += int(back < 4.0); if OS.has_environment("TRACE"): print("KM  reverse from there: %.1f m in 5 s" % back)
			bad += 1; by[s] = by.get(s, 0) + 1
			if OS.has_environment("TRACE"): print("KM  stuck at %.0f,%.0f heading %.1f on %s: %.0f m, now %.1f m/s, rise %.2f, tilt %.0f, body touching %d%% of %s | %s" % [p0.x, p0.z, a, s, d, c.speed, rise, rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1))), hit * 100 / 720, why, c.wheels.map(func(q: Vehicle.Wheel) -> String: return "%s v%.0f N%.1f dig%.2f" % [q.surf, q.w * q.r, q.load / 1000, q.dig] if q.contact else "air v%.0f" % (q.w * q.r))])
	print("KM %s wet %.1f lock %s: stuck %d of %d (%d could not reverse out), mean way in 6 s %.0f m, mean top %.0f km/h, on %s" % [c.kind, we.wetness, c.lock, bad, n, lost, sum / n, v5 / n * 3.6, by]); get_tree().quit()
