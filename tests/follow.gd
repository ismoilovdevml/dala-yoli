extends Node
## Drives whole trails on its own: TRAILS=16,0 [CAR=hilux] [BACK=1] [MAX=seconds of game time per trail]. Reports the time, the slowest place and where it got stuck.
var g: Node
func _ready() -> void:
	var c: Vehicle = g.car; var w: World = g.world; c.auto_input = true; g.weather.flow = false; g.weather.day_minutes = 1e9; g.weather.kind = 0; g.weather.hour = 11; g.weather.jump(); c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux")
	for id in OS.get_environment("TRAILS").split(","):
		var L: Array = w.info.trails[int(id)].duplicate(); if OS.has_environment("BACK"): L.reverse()
		if OS.has_environment("PART"): var n3 := L.size() / 3; var k := int(OS.get_environment("PART")); L = L.slice(k * n3, (k + 1) * n3 + 4) # thirds, to run side by side
		var P: Array[Vector2] = []; for q: Array in L: P.append(Vector2(q[0], q[1]))
		var len := 0.0; for i in P.size() - 1: len += P[i].distance_to(P[i + 1])
		var p0 := Vector3(P[1].x, 0, P[1].y); w.stream(p0, 1 << 30); w.collide(p0); c.place(p0, atan2(P[3].x - P[1].x, P[3].y - P[1].y)); c.low_range = false
		var at := 1; var t := 0.0; var held := 0.0; var stuck: Array[String] = []; var off := 0.0; var top := 0.0; var lim := float(OS.get_environment("MAX")) if OS.has_environment("MAX") else 700.0; var hits := [0]; var on_hit := func(k: float, _x: String) -> void: if k > 1.5: hits[0] += 1
		c.hit.connect(on_hit)
		while at < P.size() - 2 and t < lim:
			var p := Vector2(c.global_position.x, c.global_position.z)
			while at < P.size() - 2 and p.distance_to(P[at]) > p.distance_to(P[at + 1]): at += 1; held = 0.0
			var v := absf(c.speed); var aim := P[mini(at + 1 + int(v * .09), P.size() - 1)]; var d := aim - p; var e := wrapf(atan2(d.x, d.y) - atan2(c.global_basis.z.x, c.global_basis.z.z), -PI, PI)
			var bend := 0.0; for i in range(at, mini(at + 5, P.size() - 2)): bend = maxf(bend, absf((P[i + 1] - P[i]).angle_to(P[i + 2] - P[i + 1])))
			var goal := clampf(3.4 / maxf(bend, .15), 4.0, 19.0); var dv := goal - c.speed
			c.drive(clampf(dv * .35 + .12, 0, 1), clampf(-dv * .2 - .1, 0, 1), clampf(e * 1.9, -1, 1), 0); await get_tree().physics_frame
			t += 1 / 120.0; held += 1 / 120.0; top = maxf(top, v); off = maxf(off, p.distance_to(Geometry2D.get_closest_point_to_segment(p, P[at], P[at + 1])))
			c.low_range = held > 3.0
			if held > 14: stuck.append("%d,%d (%s)" % [p.x, p.y, c.wheels[0].surf]); at += 2; var n := Vector3(P[mini(at, P.size() - 2)].x, 0, P[mini(at, P.size() - 2)].y); w.collide(n); c.place(n, atan2(P[mini(at + 1, P.size() - 1)].x - n.x, P[mini(at + 1, P.size() - 1)].y - n.z)); held = 0
		c.hit.disconnect(on_hit)
		print("KM trail %s %s: %.0f of %.0f m in %.0f s, mean %.0f km/h, top %.0f, furthest off the line %.1f m, hard knocks %d, stuck %d %s" % [id, w.info.trail_kinds[int(id)] if w.info.has("trail_kinds") else "", len * at / (P.size() - 2), len, t, len * at / (P.size() - 2) / t * 3.6, top * 3.6, off, hits[0], stuck.size(), stuck])
	get_tree().quit()
