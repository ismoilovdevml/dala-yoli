extends Node
## OFFROAD_TEST=border [CAR] : full throttle at the edge of the map from several places; the car must stay there, on its wheels. With OUT=<dir> it only photographs the edge.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.kind = 1; we.season = 0; we.hour = 9.3; we.jump(); c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux")
	var spots := []
	for side in 4:
		var best := 1e9; var at := Vector3.ZERO # the gentlest dry run-up on each side
		for q in range(-1900, 1901, 20):
			var worst := 0.0
			for d in range(1840 if side in [0, 2] else 1970, 2036, 6):
				var p := Vector3(q, 0, d * (1 if side == 0 else -1)) if side < 2 else Vector3(d * (1 if side == 2 else -1), 0, q); var h := w.height(p.x, p.z); worst = maxf(worst, absf(h - w.height(p.x + 3, p.z + 3)) + (99.0 if h < 1.5 else 0.0))
			if worst < best: best = worst; at = Vector3(q, 0, 0)
		var n: Vector3 = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)][side]; spots.append([["south", "north", "east", "west"][side], (at if side < 2 else Vector3(0, 0, at.x)) + n * (1850.0 if side in [0, 2] else 1975.0), n, best])
	if OS.has_environment("AT"): spots = [["at", Vector3(float(OS.get_environment("AT")) - 130.0, 0, -2030), Vector3(1, 0, 0), 0.0]]
	if OS.has_environment("OUT"):
		g.hud.root.visible = false; g.fixed = true; g.cam.fov = 70
		for q: Array in spots:
			var p: Vector3 = q[1] + q[2] * 130.0; p.y = w.height(p.x, p.z); w.stream(p, 1 << 30); w.collide(p); c.place(p, atan2(q[2].x, q[2].z)); var e: Vector3 = p - q[2] * 9.0 + Vector3(0, 3.5, 0); e.y = maxf(e.y, w.height(e.x, e.z) + 2.5); g.cam.look_at_from_position(e, p + q[2] * 30.0 + Vector3(0, 1, 0))
			for i in 60: await tick()
			get_viewport().get_texture().get_image().save_jpg("%s/border_%s.jpg" % [OS.get_environment("OUT"), q[0]], .92)
		print("KM done"); get_tree().quit(); return
	for q: Array in spots:
		if q[3] > 50: print("KM --   %s: no dry run-up" % q[0]); continue
		for lane: float in [0.0, 9.0, -9.0, 18.0]: # a tree in the way ends the run: take the lane beside it
			var p: Vector3 = q[1] + (q[2] as Vector3).cross(Vector3.UP) * lane; w.collide(p); c.place(p, atan2(q[2].x, q[2].z)); g.at_border = false; g.hud.toast_l.text = ""; var top := 0.0; var reach := 0.0; var jump := 0.0; var hit := 0.0; var last := c.global_position; var v0 := 0.0
			for k in 20 * 120:
				c.drive(1, 0, clampf(wrapf(atan2(q[2].x, q[2].z) - g.heading(), -PI, PI) * 2.0, -1, 1), 0); await get_tree().physics_frame; var r := c.global_position
				if k > 5: jump = maxf(jump, r.distance_to(last)); hit = maxf(hit, absf(v0 - c.speed) * 3.6)
				last = r; v0 = c.speed; top = maxf(top, c.speed * 3.6); reach = maxf(reach, maxf(absf(r.x), absf(r.z)))
			var ok := reach > 2010 and reach < 2040 and jump < 2.0 and c.global_basis.y.y > .7
			if not ok and c.get_colliding_bodies().size() > 0 and lane < 18.0: print("KM      %s: something stands in lane %.0f" % [q[0], lane]); continue
			print("KM %s %s, %s: top %.0f km/h, got to %.0f m, biggest step %.2f m, upright %.2f, message '%s'" % ["ok  " if ok else "FAIL", c.kind, q[0], top, reach, jump, c.global_basis.y.y, g.hud.toast_l.text]); break
	get_tree().quit()
