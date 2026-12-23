extends Node
## OFFROAD_TEST=scout OUT=<dir> [SHOTS=lake,gate] [CAR=hilux] [AT=moher:17.5,castle:9 PLACE=isles : any places of a map with the hour] : walks round the car at each fine place and photographs it from 8 sides, to choose compositions for tests/gallery.gd.
var g: Node
func _ready() -> void: call_deferred("_run")
## Aim so that the car sits at (sx, sy) of the frame, 0..1 from the top left.
static func aim(cam: Camera3D, eye: Vector3, at: Vector3, sx: float, sy: float, fov: float) -> void:
	cam.fov = fov; var t := tan(deg_to_rad(fov) * .5); var d := at - eye; var yaw := atan2(-d.x, -d.z) + atan((2.0 * sx - 1.0) * t * 16.0 / 9.0); var pitch := atan2(d.y, Vector2(d.x, d.z).length()) - atan((1.0 - 2.0 * sy) * t)
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), eye)
func _run() -> void:
	var w: World = g.world; g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; g.set_quality(1); g.car.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux"); var only := OS.get_environment("SHOTS").split(",", false)
	# place, car at, hour, season, distance, camera height, field of view, car across and down the frame
	var V := []
	if World.place == "world": V = [["lake", Vector3(-425, 0, 615), 18.3, 1, 15.0, 1.5, 38, .33, .62], ["gate", w.poi("gate") + Vector3(-7, 0, 3), 6.6, 1, 17.0, 1.2, 40, .5, .66], ["fjord", w.poi("fjordhead"), 8.0, 1, 34.0, 9.0, 45, .33, .7], ["cape", w.poi("cape"), 17.6, 1, 16.0, 1.6, 40, .67, .64],
			["surf", w.poi("surf") + Vector3(22, 0, 0), 7.2, 1, 13.0, .9, 38, .33, .62], ["fall", w.poi("waterfall"), 11.5, 1, 26.0, 2.2, 48, .67, .74], ["peak", Vector3(-1240, 0, -70), 17.2, 1, 20.0, 2.5, 42, .33, .68], ["ford", w.poi("ford"), 9.0, 2, 14.0, 1.1, 40, .67, .62]]
	for q in OS.get_environment("AT").split(",", false): V.append([q.get_slice(":", 0), w.poi(q.get_slice(":", 0)), float(q.get_slice(":", 1)), 1, 15.0, 1.7, 44, .33, .66]); only.append(q.get_slice(":", 0))
	var one := OS.has_environment("SIDE") # one finished picture of each place, best quality: SIDE=4,1 in the order of AT
	if one: g.set_quality(2)
	for v in V:
		if only.size() > 0 and not only.has(v[0]): continue
		var o: Vector3 = v[1]; o.y = w.height(o.x, o.z); w.collide(o); g.weather.hour = v[2]; g.weather.season = v[3]; g.weather.kind = 0; g.weather.jump(); w.stream(o, 1 << 30)
		for k in 8:
			if one and k != int(OS.get_environment("SIDE").split(",")[V.find(v) - (V.size() - only.size())]): continue
			var a := k * TAU / 8; g.car.place(o, a + .7); var e: Vector3 = o + Vector3(sin(a), 0, cos(a)) * v[4]; e.y = maxf(w.height(e.x, e.z), w.water(e.x, e.z)) + v[5]; aim(g.cam, e, o + Vector3(0, .9, 0), v[7], v[8], v[6])
			for i in 60 if one else 9: await get_tree().process_frame
			await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); if not one: im.resize(640, 363)
			im.save_jpg("%s/%s_%d.jpg" % [OS.get_environment("OUT"), v[0], k], .92)
		print("KM ", v[0])
	get_tree().quit()
