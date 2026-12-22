extends Node
## OFFROAD_TEST=peak [CAR] [SEASON=3] [LEG=0|1] : drives the last 260 m up to the white peak (0) or down from it (1) in 4H the way a player does. With OUT=<dir> it only takes pictures.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.kind = 0; we.season = int(OS.get_environment("SEASON")) if OS.has_environment("SEASON") else 0; we.hour = 9.5; we.jump(); c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux")
	var top := Vector2(w.info.poi.snow[0], w.info.poi.snow[2]); var down := OS.get_environment("LEG") == "1"; var T: Array = w.info.trails[21 if down else 20]; var P: Array[Vector2] = []
	for q: Array in T: if Vector2(q[0], q[1]).distance_to(top) < 260: P.append(Vector2(q[0], q[1]))
	if OS.has_environment("OUT"):
		g.hud.root.visible = false; var k := 0
		for back: int in [2, 9, 22]:
			var a := P[P.size() - 1 - back]; var b := P[P.size() - back]; var p := Vector3(a.x, w.height(a.x, a.y), a.y); w.stream(p, 1 << 30); w.collide(p); c.place(p, atan2(b.x - a.x, b.y - a.y)); g._snap(); g.cam_yaw = g.heading(); c.drive(0, 1, 0, 1)
			for i in 60: await tick()
			get_viewport().get_texture().get_image().save_jpg("%s/peak_%d.jpg" % [OS.get_environment("OUT"), k], .92); k += 1
		var e := Vector3(top.x + 190, 0, top.y - 230); e.y = maxf(w.height(e.x, e.z) + 30, 440); g.fixed = true; g.cam.fov = 60; g.cam.look_at_from_position(e, Vector3(top.x, w.info.poi.snow[1] - 25, top.y)); w.stream(e, 1 << 30)
		for i in 60: await tick()
		get_viewport().get_texture().get_image().save_jpg("%s/peak_far.jpg" % OS.get_environment("OUT"), .92); print("KM done"); get_tree().quit(); return
	var i := 1; var s := Vector3(P[0].x, 0, P[0].y); w.collide(s); c.place(s, atan2(P[1].x - s.x, P[1].y - s.z)); var t := 0.0; var slow := 0.0; var tilt := 0.0; var at := Vector2.ZERO; var off := 0.0; var end := P[-1]
	while t < 110:
		var p := Vector2(c.global_position.x, c.global_position.z); while i < P.size() - 1 and P[i].distance_to(p) < 7: i += 1
		if p.distance_to(end) < 7: break
		var want := 6.0; var yaw := wrapf(atan2(P[i].x - p.x, P[i].y - p.y) - g.heading(), -PI, PI); if absf(yaw) > .5: want = 3.5
		c.drive(clampf((want - c.speed) * .5, 0, 1), clampf((c.speed - want - 1.0) * .4, 0, 1), clampf(yaw * 2.2, -1, 1), 0); await get_tree().physics_frame; t += 1 / 120.0; off = maxf(off, Geometry2D.get_closest_point_to_segment(p, P[i - 1], P[i]).distance_to(p))
		if t > 4 and c.speed < .5: slow += 1 / 120.0
		var now := absf(rad_to_deg(asin(clampf(c.global_basis.x.y, -1, 1)))); if t > 2 and now > tilt: tilt = now; at = p
	print("KM %s %s, %s, %s: %.0f s, standing still %.1f s, tilted sideways at most %.0f degrees at %s, off the line at most %.1f m, %.0f m from the end, stakes %d" % ["ok  " if t < 110 else "FAIL", c.kind, "down" if down else "up", Weather.SEASONS[we.season], t, slow, tilt, at.round(), off, Vector2(c.global_position.x, c.global_position.z).distance_to(end), g.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return "stakes" in n)[0].stakes.size()]); get_tree().quit()
