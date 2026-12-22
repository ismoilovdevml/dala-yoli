extends Node
## OFFROAD_TEST=gallery OUT=<dir> [SHOTS=a,b] [CAR=hilux] : the pictures of the README, best quality, one car in the finest places.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; g.set_quality(2); var only := OS.get_environment("SHOTS").split(",", false); g.car.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux")
	var gt := w.poi("gate"); var P := func(k: String, x: float, z: float) -> Vector3: return w.poi(k) + Vector3(x, 0, z)
	# name, car at, camera from the car (x, height over ground, z), look from the car, car yaw, hour, season, weather, field of view
	var V := [["lupines", Vector3(-397.4, 0, -923.1), Vector3(2.4, 1.5, -9.8), Vector3(.5, 1.8, 1), -2.85, 10.5, 1, 0, 56], ["columns", Vector3(-383.9, 0, 57.5), Vector3(-5.2, 2.2, 9.6), Vector3(1.5, 3.0, -2), -.75, 10.0, 1, 0, 58], ["stacks", Vector3(1183, 0, -35.3), Vector3(-9.4, 1.9, 3.4), Vector3(3, 2.4, -.6), -1.75, 9.5, 1, 0, 58],
		["lake", Vector3(-425, 0, 615), Vector3(5.5, 1.7, 8.5), Vector3(-6, 1.6, -14), .55, 9.5, 1, 0, 58], ["gate", gt + Vector3(-9, 0, 3.6), Vector3(-9.5, 1.8, 5.5), Vector3(5, 2.6, -2), -1.2, 8.6, 1, 0, 60], ["dawn", gt + Vector3(-7, 0, 3), Vector3(-8, 1.3, 2.5), Vector3(9, 1.8, -1.5), 2.3, 6.35, 1, 0, 55],
		["palms", P.call("palmbay", 0, 0), Vector3(5, 1.5, 7.5), Vector3(-1, 1.7, -8), .5, 10.5, 1, 0, 58], ["palmsea", P.call("palmbay", 14, 0), Vector3(-8, 1.5, 4.5), Vector3(10, 1.4, -5), -.9, 15.0, 1, 0, 58], ["surf", P.call("surf", 16, 0), Vector3(-6.5, 1.5, 6.5), Vector3(9, 1.0, -8), -.4, 9.5, 1, 0, 58],
		["fjord", P.call("fjordhead", 0, 0), Vector3(-9, 2.4, 4), Vector3(14, 2.8, 0), -1.0, 9.0, 1, 0, 62], ["fjordroad", P.call("fjordmouth", 4, 2), Vector3(8, 1.7, 3.5), Vector3(-12, 2.6, -2), 1.0, 15.0, 1, 0, 60], ["autumn", w.poi("forest"), Vector3(5, 1.6, 7.5), Vector3(-6, 1.7, -9), .6, 15.8, 2, 0, 58],
		["snow", w.poi("northwood"), Vector3(5, 1.6, 7.5), Vector3(-6, 1.7, -9), .6, 10.0, 3, 0, 58], ["fall", w.poi("waterfall"), Vector3(4.5, 1.6, 8), Vector3(-4, 3.4, -10), .5, 11.0, 1, 0, 60], ["night", w.poi("forest"), Vector3(5, 1.4, 8), Vector3(-2, 1.6, -4), .45, 22.0, 1, 0, 58],
		["tornado", w.poi("forest"), Vector3(-7, 1.5, 8), Vector3(5, 5.0, -8), -.4, 13.0, 1, 6, 64], ["fog", w.poi("forest"), Vector3(5, 1.5, 8), Vector3(-3, 1.6, -5), .45, 8.0, 1, 4, 58]]
	for v in V:
		if only.size() > 0 and not only.has(v[0]): continue
		w.collide(v[1]); g.car.place(v[1], v[4]); g.car.set_mud(.3); g.weather.hour = v[5]; g.weather.season = v[6]; g.weather.kind = v[7]; g.weather.jump(); g.weather.twist = 1.0 if v[7] == 6 else 0.0; g.car.set_lights(v[0] in ["night", "fog", "tornado"])
		var base: Vector3 = v[1]; base.y = w.height(base.x, base.z); var e: Vector3 = base + v[2]; e.y = maxf(w.height(e.x, e.z), base.y - 1.0) + v[2].y; w.stream(e, 1 << 30); g.cam.fov = v[8]; g.cam.look_at_from_position(e, base + v[3])
		for i in 45:
			if v[7] == 6: g.weather.twister.global_position = base + Vector3(62, 0, -125); g.weather.twist_goal = g.weather.twister.global_position
			await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), v[0]], .92); print("KM ", v[0])
	# composed on thirds, chosen with tests/scout.gd: name, car at, side (eighths of a turn), hour, season, distance, camera height, field of view, car across and down the frame
	for v in [["icelight", Vector3(-425, 0, 615), .8, 18.12, 1, 13.0, 1.5, 40, .33, .64], ["lakeday", Vector3(-425, 0, 615), .5, 10.0, 1, 13.0, 2.0, 44, .33, .64], ["sunrise", gt + Vector3(-5, 0, 1.5), 6.15, 6.5, 1, 19.0, 1.6, 40, .5, .68], ["flowers", gt + Vector3(-7, 0, 3), 0.0, 7.2, 1, 15.0, 1.3, 40, .60, .62], ["fjordview", w.poi("fjordhead"), 6.6, 9.5, 1, 30.0, 8.0, 48, .30, .72],
		["sunset", w.poi("cape"), 6.0, 17.4, 1, 14.0, 1.6, 42, .67, .66], ["blacksand", w.poi("surf") + Vector3(26, 0, 0), 6.0, 6.7, 1, 12.0, .9, 40, .33, .64], ["waterfall", w.poi("waterfall"), -.1, 11.5, 1, 24.0, 1.8, 50, .67, .76], ["goldwood", w.poi("ford"), 2.1, 9.6, 2, 12.5, 1.2, 42, .67, .64]]:
		if only.size() > 0 and not only.has(v[0]): continue
		var o: Vector3 = v[1]; o.y = w.height(o.x, o.z); var a: float = v[2] * TAU / 8; w.collide(o); g.car.place(o, a + .7); g.car.set_mud(.3); g.weather.hour = v[3]; g.weather.season = v[4]; g.weather.kind = 0; g.weather.jump(); g.car.set_lights(v[0] == "icelight")
		var e: Vector3 = o + Vector3(sin(a), 0, cos(a)) * v[5]; e.y = maxf(w.height(e.x, e.z), w.water(e.x, e.z)) + v[6]; w.stream(e, 1 << 30); load("res://tests/scout.gd").aim(g.cam, e, o + Vector3(0, .9, 0), v[8], v[9], v[7])
		for k in 45: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), v[0]], .92); print("KM ", v[0])
	get_tree().quit()
