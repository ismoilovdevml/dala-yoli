extends Node
## OFFROAD_TEST=garage OUT=<dir> : every car in a new colour, the garage panel, the menu with its key help, and mountains at night.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _shot(n: String, wait := 14) -> void:
	for i in wait: await tick()
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .9)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: Weather = g.weather; c.auto_input = true; w.flow = false; w.day_minutes = 1e9; w.hour = 10.5; w.kind = 0; w.season = 1; w.jump(); g.go("start"); c.drive(0, 0, 0, 1); c.setup("hilux"); g.hud.toggle_garage(); await _shot("ui_stock", 60)
	c.choose("color", 11); c.choose("lift", 2); g.hud._marks(); await _shot("ui_blue", 40); var i := 5
	var only := OS.get_environment("ONLY").split(",", false)
	for k: String in Vehicle.garage():
		i += 1; if only.size() > 0 and not only.has(k): continue
		c.tunes[k] = {color = i % 9 + 5}; g.hud.pick_car.emit(k); g.hud._marks(); g.show_a = 2.5; await _shot("car_" + k, 110 if only.size() > 0 else 40)
	g.hud.toggle_garage(); g.hud.toggle_menu(); await _shot("menu"); g.hud.toggle_menu(); g.fixed = true
	g.hud.root.visible = false; c.visible = false; g.cam.h_offset = 0
	for q: Array in [["night_cloudy", 3.4, 1, -1300, -930], ["night_clear", 0.4, 0, -1300, -930], ["night_cloudy2", 3.4, 1, 330, 1424], ["night_clear2", 0.4, 0, 330, 1424]]:
		w.hour = q[1]; w.kind = q[2]; w.night = 1.0; w.jump(); var e := Vector3(q[3], 0, q[4]); e.y = g.world.height(e.x, e.z) + 3; w.eye = e; g.world.stream(e, 1 << 30); g.cam.fov = 58; g.cam.look_at_from_position(e, e + Vector3(-100, 14, 20)); await _shot(q[0], 50)
	print("KM done"); get_tree().quit()
