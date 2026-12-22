extends Node
## OFFROAD_TEST=woods OUT=<dir> : stuck between trees at night, then every way out: the reset key, the time key, the menu.
var g: Node
func _shot(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/woods_%s.jpg" % [OS.get_environment("OUT"), n], .9)
func _tap(k: Key, on: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e)
func _s(t: float) -> void: await get_tree().create_timer(t).timeout
func _off() -> float:
	var b := 1e9
	for L: Array in g.world.info.trails:
		for q: Array in L: b = minf(b, Vector2(q[0] - g.car.global_position.x, q[1] - g.car.global_position.z).length())
	return b
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; g.weather.hour = 19.57; g.weather.jump(); var at := Vector3(150, 0, 215)
	w.collide(at); c.place(at, .4); g._snap(); await _s(2); print("KM lights on by themselves: ", c.lights_on, " night ", snappedf(g.weather.night, .01)); await _shot("dusk")
	# nose against a trunk: hold the throttle until the game offers help
	var wall := StaticBody3D.new(); var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(6, 4, 1); cs.shape = b; wall.add_child(cs); g.add_child(wall); wall.global_transform = c.global_transform * Transform3D(Basis(), Vector3(0, 1, 4))
	_tap(KEY_W, true); await _s(6); _tap(KEY_W, false); print("KM toast: ", g.hud.toast_l.text, " / ", g.hud.sub.text); await _shot("stuck"); wall.queue_free()
	print("KM off trail before R %.1f m" % _off()); _tap(KEY_R, true); await _s(.1); _tap(KEY_R, false); await _s(1.5); print("KM off trail after R %.1f m" % _off()); await _shot("trail")
	var h0: float = g.weather.hour; await _s(1); print("KM hour stands still: ", is_equal_approx(h0, g.weather.hour)); _tap(KEY_T, true); await _s(2); _tap(KEY_T, false); print("KM T held 2 s: %.2f -> %.2f" % [h0, g.weather.hour])
	g.weather.hour = 22.0; g.weather.jump(); await _s(1); await _shot("night"); g.weather.hour = 9.0; g.weather.jump(); await _s(1); print("KM lights off by day: ", not c.lights_on); c.place(at, .4); g._snap(); await _s(1.5); await _shot("day"); g.hud.toggle_menu(); await _s(.5); await _shot("menu"); get_tree().quit()
