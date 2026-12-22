extends Node
## OFFROAD_TEST=skies OUT=<dir> [ONLY=aurora,rainbow] : northern lights, stars, rainbow, cloud sea, blizzard, lightning, cloud shadows, with GPU cost.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: Weather = g.weather; var W: World = g.world; g.hud.root.visible = false; g.fixed = true; g.car.setup("hilux"); var best := Vector3.ZERO
	for x in range(-1900, 1900, 60): for z in range(-1900, 1900, 60): var h := W.height(x, z); var s6 := w.sun_dir(6.7); if h > best.y and h < 290 and h > 200 and W.height(x + s6.x * 90, z + s6.z * 90) < h - 45 and W.height(x + s6.x * 500, z + s6.z * 500) < 130 and W.height(x + s6.x * 1100, z + s6.z * 1100) < 130: best = Vector3(x, h, z)
	print("KM viewpoint ", best); var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	# name, hour, season, kind, place, look direction, pitch, field of view
	for q: Array in [["aurora", 23.0, 3, 0, "start", 1, .42, 80], ["stars", 1.0, 1, 0, "start", 6, .55, 85], ["rainbow", 16.6, 1, 0, "northwood", 3, .16, 80], ["cloudsea", 6.7, 1, 0, "high", 4, -.10, 70], ["valley", 6.9, 1, 0, "northwood", 4, .03, 65], ["blizzard", 12.0, 3, 7, "start", 0, .0, 65], ["bolt", 18.5, 1, 3, "start", 2, .2, 75], ["shadows", 12.0, 1, 1, "northwood", 0, .04, 70], ["drag", 11.0, 1, 1, "start", 5, .15, 75], ["fogtop", 9.5, 2, 4, "high", 4, -.08, 70]]:
		if OS.has_environment("ONLY") and not q[0] in OS.get_environment("ONLY").split(","): continue
		w.season = q[2]; w.hour = q[1]; w.night = smoothstep(.04, -.14, w.sun_dir(w.hour).y); w.kind = 2 if q[0] == "rainbow" else q[3]; w.jump(); w.kind = q[3]; if q[0] == "rainbow": w.rain = .1; w.cover = .45; w.storm = .05; w.fog = 0; w.shower = 1.0
		var p: Vector3 = best if q[4] == "high" else W.poi(q[4]); if q[4] != "high": g.go(q[4])
		W.stream(p, 1 << 30); var eye := p + Vector3(0, 2.6, 0); if q[4] != "high": eye -= g.car.global_basis.z * 7.0
		eye.y = W.height(eye.x, eye.z) + 2.6; w.eye = eye; w.bank = 0.0; for i in 60: w._sky_extras(.2, w.sun_dir(w.hour), 1.0)
		var sd := w.sun_dir(w.hour); var dir: Vector3 = [Vector3(1, 0, .3), Vector3(-.6, 0, -1), Vector3(.62, 0, .69), Vector3(-sd.x, 0, -sd.z), Vector3(sd.x, 0, sd.z), Vector3(-1, 0, .1), Vector3(.74, 0, -.67)][q[5]].normalized(); dir.y = tan(q[6]); g.cam.fov = q[7]; g.cam.look_at_from_position(eye, eye + dir)
		if q[0] == "stars": w.meteor_t = 1e9; w.meteor = -1; w.sky_mat.set_shader_parameter("met_a", (dir + Vector3(.2, .25, 0)).normalized()); w.sky_mat.set_shader_parameter("met_b", (dir + Vector3(-.15, .1, .1)).normalized())
		var a := []
		for i in 45:
			if q[0] == "stars" and i > 40: w.sky_mat.set_shader_parameter("met_k", .55)
			await get_tree().process_frame; if i > 15: a.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		if q[0] == "stars": w.set_process(false); w.sky_mat.set_shader_parameter("met_k", .55); await get_tree().process_frame; await get_tree().process_frame
		if q[0] == "bolt": w.strike(eye + dir * 1100.0); await get_tree().process_frame; await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), q[0]], .9); w.set_process(true); a.sort(); print("KM %-9s GPU %.1f ms  bank %.2f north %.2f bow %.2f" % [q[0], a[a.size() / 2], w.bank, w.north, w.bow])
	get_tree().quit()
