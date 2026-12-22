extends Node
## OFFROAD_TEST=shots  SHOTS=name,name  OUT=/dir : renders fixed views and prints timings.
var g: Node
func _ready() -> void:
	var w: World = g.world; var gt := w.poi("gate"); var s := w.poi("start"); g.weather.day_minutes = 1e9; g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; var out := OS.get_environment("OUT"); var only := OS.get_environment("SHOTS").split(",", false); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	if OS.has_environment("QUALITY"): g.set_quality(int(OS.get_environment("QUALITY")))
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	# name, camera, look at, car position, car yaw, hour, season, weather, vehicle
	var V := [["gate", gt + Vector3(-19, 4.6, 10), gt + Vector3(0, 3.2, -1), gt + Vector3(-10, 0, 4.4), 1.35, 8.6, 1, 0, "lc300"], ["dawn", gt + Vector3(-9, 3.0, -9), gt + Vector3(60, 1, 6), gt + Vector3(-2, 0, -6), 1.7, 6.28, 1, 0, "lc200"], ["start", s + Vector3(-7, 2.4, -8), s + Vector3(4, 1, 4), s, .7, 16.6, 1, 0, "hilux"],
		["lake", Vector3(-420, 92, 640), Vector3(-560, 74, 250), Vector3(-425, 0, 615), 3.1, 10.5, 1, 1, "defender"], ["peak", Vector3(-1230, 292, -80), Vector3(-1900, 330, 200), Vector3(-1240, 0, -70), 0.0, 15.0, 1, 0, "wrangler"], ["autumn", w.poi("forest") + Vector3(6, 3, 9), w.poi("forest") + Vector3(-10, 2, -14), w.poi("forest"), .6, 15.6, 2, 0, "bronco"],
		["snow", w.poi("northwood") + Vector3(6, 3, 9), w.poi("northwood") + Vector3(-10, 2, -14), w.poi("northwood"), .6, 10.0, 3, 2, "raptor"], ["storm", s + Vector3(8, 2.2, 7), s + Vector3(-3, 1.4, -4), s, .9, 12.0, 1, 3, "runner4"], ["night", s + Vector3(-7, 2.4, -8), s + Vector3(4, 1, 4), s, .7, 22.0, 1, 0, "ranger"], ["beach", Vector3(1330, 0, 190), Vector3(1435, 16, 128), Vector3(1345, 0, 175), 1.9, 17.35, 1, 0, "lc300"],
		["fall", w.poi("waterfall") + Vector3(18, 5, 26), Vector3(-620, 100, -50), w.poi("waterfall"), -2.6, 11.0, 1, 0, "hilux"], ["glacier", w.poi("glacier") + Vector3(18, 7, 14), Vector3(-1700, 190, -360), w.poi("glacier"), -1.8, 10.0, 1, 0, "defender"], ["lava", Vector3(300, 0, -420), Vector3(100, 40, -700), Vector3(290, 0, -430), 2.6, 9.0, 1, 1, "lc300"], ["basalt", w.poi("basalt") + Vector3(-12, 3, -8), w.poi("basalt") + Vector3(34, 6, 4), w.poi("basalt"), 1.4, 8.0, 1, 0, "lc300"]]
	for v in V:
		if only.size() > 0 and not only.has(v[0]): continue
		w.collide(v[3]); if g.car.kind != v[8]: g.car.setup(v[8])
		g.car.place(v[3], v[4]); g.car.throttle = 0; g.weather.hour = v[5]; g.weather.season = v[6]; g.weather.kind = v[7]; g.weather.jump(); g.car.set_lights(v[0] in ["night", "storm"]); g.life.gather(0, v[3].lerp(v[2], 1.6)); var p: Vector3 = v[1]; p.y = maxf(p.y if v[0] != "beach" else 0.0, w.height(p.x, p.z) + 1.5); w.stream(p, 1 << 30); g.cam.fov = 58; g.cam.look_at_from_position(p, v[2])
		for i in 70: await get_tree().process_frame
		var t := Time.get_ticks_usec(); var gp := 0.0
		for i in 40: await get_tree().process_frame; gp += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		var ms := (Time.get_ticks_usec() - t) / 40000.0; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [out, v[0]], .9)
		if gp == 0.0: print("KM %s NOT DRAWN: window hidden" % v[0])
		print("KM %s frame %.1f ms  gpu %.1f  prims %.1fM  draws %d" % [v[0], ms, gp / 40, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
