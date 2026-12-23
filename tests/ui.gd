extends Node
## OFFROAD_TEST=ui : the pause really holds the world, and no text is left untranslated in Russian and English. OUT=<dir>: pictures of every page, LANGUAGE_TEST=ru|en|uz.
var g: Node
func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; call_deferred("_run")
func _ok(n: String, b: bool) -> void: print("KM %s %s" % ["ok  " if b else "FAIL", n])
func _shot(n: String) -> void:
	for i in 25: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/ui_%s.png" % [OS.get_environment("OUT"), n]); print("KM shot ", n)
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; var h: Hud = g.hud; g.weather.kind = 0; g.weather.hour = 9.0; g.weather.jump()
	for i in 40: await get_tree().physics_frame
	c.drive(1, 0, 0, 0); for i in 360: await get_tree().physics_frame
	_ok("metres counted: %.0f at %.0f km/h" % [g.driven_m, c.speed * 3.6], g.driven_m > 5)
	var out := OS.has_environment("OUT"); if out: await _shot("drive")
	h.toggle_menu(); var p := c.global_position; var t: float = g.weather.hour; var m: float = g.driven_m
	for i in 200: await get_tree().physics_frame
	_ok("the menu holds the car, the clock and the odometer (moved %.3f m)" % c.global_position.distance_to(p), c.global_position.distance_to(p) < .001 and g.weather.hour == t and g.driven_m == m)
	if out: for q: String in h.menu.pages: h.menu.show_page(q); await _shot("menu%d" % h.menu.pages.keys().find(q))
	h.menu.show_page("Ob-havo va vaqt"); for b: Button in h.menu.pages["Ob-havo va vaqt"].find_children("*", "Button", true, false): if b.text == "Tun": b.pressed.emit()
	_ok("night shows at once while paused (%.2f)" % g.weather.night, g.weather.night > .9); g.weather.hour = 9.0; g.weather.jump(); g.weather._process(0.0)
	h.toggle_map(); for i in 60: await get_tree().physics_frame
	_ok("the map holds the car too", c.global_position.distance_to(p) < .001); if out: await _shot("map")
	h.toggle_map(); for i in 60: await get_tree().physics_frame
	_ok("then it drives on (%.1f m)" % c.global_position.distance_to(p), c.global_position.distance_to(p) > .5 and not get_tree().paused)
	h.toggle_garage(); if out: await _shot("garage")
	h.toggle_garage(); var was := TranslationServer.get_locale(); var bad := {}
	for l in ["ru", "en"]:
		TranslationServer.set_locale(l); h.menu.refresh(); for i in 4: await get_tree().process_frame
		for o in h.find_children("*", "", true, false):
			if not (o is Label or o is Button) or o.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED: continue
			var s: String = Lang.t(o.text); if s == o.text and s.length() > 3 and not s.contains("Dodge") and not s.contains("Lamborghini") and not s.contains("Toyota") and not s.contains("Ford") and not s.contains("Jeep") and not s.contains("Land Rover") and not s.contains("GMC") and not s.contains("PSI") and not s in ["Tornado", "Continue"] and s.to_upper() != s.to_lower() and not _known(s, l): bad[l + ": " + s] = 1
		for k: String in Hud.ICELAND.values() + Hud.TROPICS.values(): if TranslationServer.translate(k) == k and k != "Laguna": bad[l + ": " + k] = 1
	_ok("nothing left untranslated %s" % [bad.keys()], bad.is_empty()); TranslationServer.set_locale(was); get_tree().quit()
func _known(s: String, l: String) -> bool: # already put together from translated words
	var r := RegEx.new(); r.compile("[а-яА-Я]" if l == "ru" else "[0-9]|clear|straight"); if r.search(s): return true
	r.compile("[0-9]|^[A-Z] +[A-Z]$"); return r.search(s) != null # numbers and key names
