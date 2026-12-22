extends Node
## OFFROAD_TEST=crater [CAR] : drives the last stretch of the volcano road onto the lookout, then pushes at full throttle against the edge. With OUT=<dir> it only takes pictures.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.kind = 0; we.season = 1; we.hour = 19.2; we.jump(); c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux"); var L: Dictionary = w.info.lookout; var v := Vector3(w.info.volcano[0], 0, w.info.volcano[2]); var T: Array = w.info.trails[46]
	if OS.has_environment("OUT"):
		g.hud.root.visible = false
		for q: Array in [["dusk", 19.2, 5.0, 74.0, 0], ["night", 23.0, 0.0, 75.0, 0], ["day", 11.0, -6.0, 80.0, 0], ["over", 17.0, 3.0, 78.0, 1]]:
			we.hour = q[1]; we.jump(); var a: float = deg_to_rad(L.angle + q[2]); var p: Vector3 = v + Vector3(cos(a), 0, sin(a)) * q[3]; p.y = w.height(p.x, p.z); w.stream(p, 1 << 30); w.collide(p); c.place(p, atan2(v.x - p.x, v.z - p.z)); g._snap(); g.cam_yaw = g.heading(); c.drive(0, 1, 0, 1); g.fixed = q[4] == 1
			if q[4] == 1: g.set_process(false); g.cam.fov = 60; g.cam.look_at_from_position(p + (p - v).normalized() * 34 + Vector3(0, 17, 0), p.lerp(v, .3))
			for i in 70: await tick()
			get_viewport().get_texture().get_image().save_jpg("%s/crater_%s.jpg" % [OS.get_environment("OUT"), q[0]], .92)
		print("KM done"); get_tree().quit(); return
	var i := T.size() - 34; var s := Vector3(T[i][0], 0, T[i][1]); w.collide(s); c.place(s, atan2(T[i + 1][0] - s.x, T[i + 1][1] - s.z)); var t := 0.0; var end := Vector2(T[-1][0], T[-1][1]); var slow := 99.0
	while t < 60:
		var p := Vector2(c.global_position.x, c.global_position.z); while i < T.size() - 1 and Vector2(T[i][0], T[i][1]).distance_to(p) < 7: i += 1
		if p.distance_to(end) < 6: break
		var yaw := wrapf(atan2(T[i][0] - p.x, T[i][1] - p.y) - g.heading(), -PI, PI); c.drive(clampf((7.0 - c.speed) * .5, 0, 1), 0, clampf(yaw * 2.2, -1, 1), 0); await get_tree().physics_frame; t += 1 / 120.0; if t > 4: slow = minf(slow, c.speed)
	print("KM %s on the lookout after %.0f s, slowest %.0f km/h, place found: %s" % [c.kind, t, slow * 3.6, Vector2(w.info.poi.volcano[0], w.info.poi.volcano[2]).distance_to(end) < 10])
	for q: Array in [[0.0, "straight at the lava"], [10.0, "at the left end"], [-13.0, "at the right end"], [0.0, "sideways into the breach, near the lava", 78.0], [0.0, "sideways into the breach, far from it", 90.0]]:
		var a: float = deg_to_rad(L.angle + q[0]); var p: Vector3 = v + Vector3(cos(a), 0, sin(a)) * (q[2] if q.size() > 2 else L.r1 - 4.0); var b: float = deg_to_rad(L.angle - L.half - 5.0); var to: Vector3 = v + Vector3(cos(b), 0, sin(b)) * q[2] if q.size() > 2 else v; w.collide(p); c.place(p, atan2(to.x - p.x, to.z - p.z)); var low := 999.0
		for k in 8 * 120:
			c.drive(1, 0, 0, 0); await get_tree().physics_frame; low = minf(low, c.global_position.y)
			if k % 60 == 0 and OS.has_environment("TRACE"): print("KM   %.1f s: %.0f m, %.0f deg, y %.1f, %.0f km/h, up %.2f" % [k / 120.0, Vector2(c.global_position.x - v.x, c.global_position.z - v.z).length(), rad_to_deg(atan2(c.global_position.z - v.z, c.global_position.x - v.x)), c.global_position.y, c.speed * 3.6, c.global_basis.y.y])
		var d: float = Vector2(c.global_position.x - v.x, c.global_position.z - v.z).length(); print("KM 8 s of full throttle %s: stopped %.0f m from the middle, lowest %.1f m, %s" % [q[1], d, low, "SAFE" if low > L.y - 2.5 else "FELL IN"])
	get_tree().quit()
