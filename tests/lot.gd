extends Node
## Portraits of cars on an asphalt road: OFFROAD_TEST=lot PLACE=.. OUT=<dir> CARS=a,b [COLORS=5,2] [AIDS=1] [ROUND=1]. Front and back of each, and from the driver's seat.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; var we: Weather = g.weather; g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.kind = 0; we.hour = 9.6; we.jump()
	var T: Array = w.info.trails[w.info.trail_kinds.find({"america": "straight", "isles": "cliff"}.get(World.place, "paved"))]; var i := int(T.size() * .4); var at := Vector3(T[i][0], 0, T[i][1]); var f := Vector3(T[i + 1][0] - T[i - 1][0], 0, T[i + 1][1] - T[i - 1][1]).normalized(); var side := Vector3(f.z, 0, -f.x); w.stream(at, 1 << 30); w.collide(at); var n := 0; var cols := OS.get_environment("COLORS").split(",", false)
	for k in OS.get_environment("CARS").split(","):
		g.car.setup(k); if n < cols.size(): g.car.choose("color", int(cols[n]))
		n += 1; g.car.place(at, atan2(f.x, f.z)); g.car.drive(0, 0, 0, 1)
		for j in 90: await get_tree().physics_frame
		var p: Vector3 = g.car.global_position
		for v: Array in [] if OS.has_environment("MIRROR") else [["front", 5.0, 3.2, 1.25, .1], ["back", -5.2, 3.0, 1.5, .1]]:
			var e: Vector3 = p + f * float(v[1]) + side * float(v[2]) + Vector3.UP * float(v[3]); g.cam.fov = 46; g.cam.look_at_from_position(e, p + Vector3.UP * .6); we.eye = e; await _shot(k + "_" + v[0])
		if OS.has_environment("MIRROR"):
			g.car.clear_glass(true); var t0: Transform3D = g.car.global_transform; g.cam.fov = 60; g.cam.fov = 40; var e1: Vector3 = g.car.cockpit.eye; g.cam.look_at_from_position(t0 * e1, t0 * Vector3(1.0, e1.y - .22, e1.z + .55)); we.eye = g.cam.global_position; await _shot(k + "_side"); continue
		var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true); g.car.clear_glass(true); var c: Cockpit = g.car.cockpit; RenderingServer.viewport_set_measure_render_time(c.rear.get_viewport_rid(), true); var t: Transform3D = g.car.global_transform; g.cam.fov = 70; g.cam.look_at_from_position(t * c.eye, t * (c.eye + Vector3(0, -.12, 2))); await _shot(k + "_seat"); RenderingServer.viewport_set_measure_render_time(c.rear.get_viewport_rid(), true); for j in 20: await get_tree().process_frame
		if OS.has_environment("ROUND"): # to the side, over the shoulder, down at the console, and at night
			var h0: Transform3D = g.car.global_transform; var e0: Vector3 = c.eye
			for q: Array in [["side", Vector3(-1, -.18, .25)], ["behind", Vector3(-.55, -.25, -1)], ["down", Vector3(-.35, -.85, .8)]]:
				g.cam.look_at_from_position(h0 * e0, h0 * (e0 + (q[1] as Vector3))); await _shot(k + "_" + q[0])
			g.cam.look_at_from_position(h0 * e0, h0 * (e0 + Vector3(-.12, -.10, 1))); we.hour = 23.0; we.jump(); await _shot(k + "_night"); we.hour = 9.6; we.jump()
		var a := 0.0; var b := 0.0 # the mirrors draw only now and then, so the largest of many frames counts
		for j in 60: await get_tree().process_frame; a = maxf(a, RenderingServer.viewport_get_measured_render_time_gpu(rid)); b = maxf(b, RenderingServer.viewport_get_measured_render_time_gpu(c.rear.get_viewport_rid()))
		if OS.has_environment("COST"): # whole frames without waiting for the display, mirrors on and off in turn
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; var sum := {true: 0.0, false: 0.0}
			for r in 6:
				c.set_process(r % 2 == 0)
				for j in 20: await get_tree().process_frame
				var t0 := Time.get_ticks_usec(); for j in 100: await get_tree().process_frame
				sum[r % 2 == 0] += (Time.get_ticks_usec() - t0) / 100000.0 / 3.0
			c.set_process(true); print("KM %s frame %.2f ms with mirrors, %.2f ms without" % [k, sum[true], sum[false]])
		print("KM GPU view %.1f ms, mirrors %.1f ms when drawn (largest of 60 frames)" % [a, b])
		g.car.clear_glass(false)
	get_tree().quit()
func _shot(n: String) -> void:
	for j in 30: await get_tree().process_frame
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .92); print("KM ", n)
