extends Node
## OFFROAD_TEST=shore OUT=<dir> [SHOTS=a,b] [N=frames] : sea, fjord, palms, lake and river seen from the roads, with frame times.
var g: Node
## Draws even when the window is hidden or covered.
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; var only := OS.get_environment("SHOTS").split(",", false); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var P := func(k: String, o: Vector3) -> Vector3: var p := w.poi(k) + o; return p
	# name, place, camera, look at, car offset from the place, yaw, hour, weather, car
	var V := [["surf", "surf", Vector3(6, 2.6, 16), Vector3(26, 0, -30), Vector3(4, 0, 4), 2.9, 9.5, 0, "lc300"], ["surfside", "surf", Vector3(30, 1.8, 10), Vector3(60, .5, -16), Vector3(0, 0, 0), 2.9, 15.5, 0, "lc200"], ["black", "blacksand", Vector3(-4, 5, 14), Vector3(24, 0, -24), Vector3(2, 0, 0), 3.0, 17.2, 0, "raptor"],
		["palms", "palmbay", Vector3(2, 3, 16), Vector3(6, 3, -30), Vector3(0, 0, 0), 3.1, 10.5, 0, "hilux"], ["palmsea", "palmbay", Vector3(-14, 6, 6), Vector3(50, 0, -20), Vector3(4, 0, -2), 1.9, 13.0, 0, "lc70"], ["fjord", "fjordhead", Vector3(-24, 9, 6), Vector3(160, 14, 0), Vector3(-6, 0, 0), 1.4, 9.0, 0, "defender"], ["fjordroad", "fjordmouth", Vector3(16, 3.4, 4), Vector3(-160, 30, -26), Vector3(4, 0, 2), -1.6, 15.0, 0, "lc300"],
		["cape", "cape", Vector3(-20, 9, 18), Vector3(60, 0, -60), Vector3(0, 0, 0), 2.6, 7.2, 0, "bronco"], ["gale", "surf", Vector3(6, 2.6, 16), Vector3(40, 0, -30), Vector3(4, 0, 4), 2.9, 12.0, 3, "ranger"], ["lake", "lakeside", Vector3(4, 3, -30), Vector3(-40, -6, -120), Vector3(0, 0, -36), 3.1, 10.0, 0, "wrangler"], ["ford", "ford", Vector3(6, 3, 6), Vector3(-6, -1, -20), Vector3(0, 0, 0), 3.1, 11.0, 0, "tacoma"]]
	for v in V:
		if only.size() > 0 and not only.has(v[0]): continue
		var c: Vector3 = P.call(v[1], v[4]); w.collide(c); if g.car.kind != v[8]: g.car.setup(v[8])
		g.car.place(c, v[5]); g.weather.hour = v[6]; g.weather.kind = v[7]; g.weather.jump(); var e: Vector3 = P.call(v[1], v[2]); e.y = maxf(e.y, maxf(w.height(e.x, e.z), w.water(e.x, e.z)) + 1.4); var l: Vector3 = P.call(v[1], v[3]); w.stream(e, 1 << 30); g.cam.fov = 60; g.cam.look_at_from_position(e, l)
		for i in 60: await tick()
		var t := Time.get_ticks_usec(); for i in 40: await tick()
		var ms := (Time.get_ticks_usec() - t) / 40000.0
		for k in maxi(1, int(OS.get_environment("N"))):
			await tick(); get_viewport().get_texture().get_image().save_jpg("%s/%s%s.jpg" % [OS.get_environment("OUT"), v[0], "" if k == 0 else str(k)], .9); await get_tree().create_timer(1.6).timeout
		print("KM %s %.1f ms" % [v[0], ms])
	get_tree().quit()
