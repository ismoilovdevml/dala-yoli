extends Node
## OFFROAD_TEST=hud : drives a little with the real cameras and photographs the HUD, map and menu.
var g: Node
func _shot(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/hud_%s.jpg" % [OS.get_environment("OUT"), n], .9)
func _ready() -> void:
	call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; g.weather.day_minutes = 1e9; g.weather.hour = 16.8; g.weather.kind = 0; g.weather.jump(); g.go("gate"); g.found = {gate = true, start = true}; g._next(); g.hud.toast("Tosh darvoza", "Yangi joy topildi — 2 / 19")
	var L: Array = g.world.info.trails[1]; c.place(Vector3(L[1][0], 0, L[1][1]), atan2(L[2][0] - L[1][0], L[2][1] - L[1][1])); g._snap(); var i := 2; var t := 0.0
	for m in 5:
		g.mode = m; g.cine = Vector3.ZERO; t = 0
		while t < (4.0 if m == 0 else 1.6):
			while i < L.size() - 2 and Vector2(L[i][0] - c.global_position.x, L[i][1] - c.global_position.z).length() < 11: i += 1
			var d := Vector2(L[i][0] - c.global_position.x, L[i][1] - c.global_position.z); c.drive(.75 if c.speed < 14 else 0.0, 0, clampf(wrapf(atan2(d.x, d.y) - g.heading(), -PI, PI) * 2, -1, 1), 0); await get_tree().physics_frame; t += 1 / 120.0
		await _shot("cam%d" % m)
	g.mode = 0; g.hud.toggle_map(); await _wait(); await _shot("map"); g.hud.toggle_map(); g.hud.toggle_menu(); await _wait(); await _shot("menu"); get_tree().quit()
func _wait() -> void:
	for i in 20: await get_tree().process_frame
