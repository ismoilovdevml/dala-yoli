extends Node
## OFFROAD_TEST=mudrun OUT=<dir> [CAR=hilux] : mud, snow and water up close, tracks, dirt, washing, cabin, navigator (pictures).
var g: Node
var c: Vehicle
func _ready() -> void: call_deferred("_run")
func _shot(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .9)
func _look(a: Vector3, b: Vector3, fov := 50.0) -> void: var e: Vector3 = c.global_transform * a; e.y = maxf(e.y, maxf(g.world.height(e.x, e.z), g.world.water(e.x, e.z)) + .3); g.cam.fov = fov; g.cam.look_at_from_position(e, c.global_transform * b)
func _go(s: float, gas: float, a := Vector3.ZERO, b := Vector3.ZERO, turn := 0.0) -> void:
	for i in int(s * 120):
		c.drive(gas if c.speed < 8 else 0.0, 0, turn, 0); await get_tree().physics_frame
		if a != Vector3.ZERO: _look(a, b)
func _run() -> void:
	c = g.car; c.auto_input = true; c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "hilux"); var w: World = g.world; g.hud.root.visible = false; g.fixed = true; g.weather.hour = 10.0; g.weather.kind = 0; g.weather.season = 1; g.weather.jump()
	var at := Vector3.ZERO; var yaw := 0.0
	for t: Array in w.info.trails:
		var run := 0
		for i in t.size() - 1:
			run = run + 1 if w.surface(t[i][0], t[i][1]).r > .5 and w.surface(t[i][0], t[i][1]).g > .62 and w.water(t[i][0], t[i][1]) < -900 else 0
			if run == 7: at = Vector3(t[i - 6][0], 0, t[i - 6][1]); yaw = atan2(t[i][0] - t[i - 6][0], t[i][1] - t[i - 6][1]); break
		if at != Vector3.ZERO: break
	w.collide(at); c.place(at, yaw); w.stream(at, 1 << 30); await _go(.5, 0, Vector3(-5, 1, 1), Vector3(0, .5, 0)); await _go(1.7, 1, Vector3(-5, .9, -2.5), Vector3(0, .5, -.4)); await _shot("mud"); print("KM mud at ", at, " ", c.wheels.map(func(q: Vehicle.Wheel) -> String: return "%s rut %.2f" % [q.surf, q.rut]))
	await _go(1.2, 1, Vector3(-1.2, 1.6, -5.5), Vector3(0, 0, -2), .5); await _shot("ruts"); c.drive(0, 1, 0, 1); _look(Vector3(2.7, 1.3, 3.4), Vector3(0, .7, 0)); for i in 60: await get_tree().physics_frame
	await _shot("dirty"); print("KM bands ", c.bands, " rim ", c.rim)
	g.fixed = false; g.mode = 5; c.clear_glass(true); g.hud.root.visible = true; for i in 40: c.drive(.3, 0, .6, 0); await get_tree().physics_frame
	await _shot("cabin"); g.mode = 0; c.clear_glass(false); g.guide("glacier"); for i in 90: c.drive(.4, 0, 0, 0); await get_tree().physics_frame
	await _shot("navi"); g.hud.toggle_map(); for i in 20: await get_tree().process_frame
	await _shot("map"); g.hud.toggle_map(); g.hud.root.visible = false; g.fixed = true
	var bk := Vector2i.ZERO
	for q: Vector2i in w.current: var d := w.water(q.x * 4 + 2, q.y * 4 + 2) - w.height(q.x * 4 + 2, q.y * 4 + 2); if d > .35 and d < .5 and w.surface(q.x * 4, q.y * 4).b < .3: bk = q; break
	var r := Vector3(bk.x * 4 + 2, 0, bk.y * 4 + 2); var cv: Vector3 = w.current[bk]; w.collide(r); c.place(r, atan2(cv.x, cv.z) + .5); w.stream(r, 1 << 30); c.set_mud(1.0); await _go(1.6, 1, Vector3(-4.6, 1, 3), Vector3(0, .5, .4)); await _shot("wash"); print("KM bands after water ", c.bands, " rim ", c.rim)
	g.weather.season = 3; g.weather.kind = 0; g.weather.jump(); var s := w.poi("northwood"); w.collide(s); c.place(s, .6); w.stream(s, 1 << 30); await _go(.4, 0); await _go(2.0, 1, Vector3(4.4, .9, -4.2), Vector3(0, .3, -1)); await _shot("snow"); get_tree().quit()
