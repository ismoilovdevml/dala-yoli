extends Node
## OFFROAD_TEST=bigmap OUT=<dir> : the full-screen map: whole, zoomed in, after a click; and the driving HUD.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _shot(n: String) -> void:
	for i in 25: await tick()
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .92); print("KM shot ", n)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; var h: Hud = g.hud; g.go("start"); g.new_tour(); for k in ["start", "lakenorth", "waterfall"]: g.nav.seen[k] = true; g.found[k] = true
	g.go("geyser"); g._next(); await _shot("drive"); h.toggle_map(); await _shot("whole")
	var p := h._mp(g.world.info.poi.volcano[0], g.world.info.poi.volcano[2]); var w := h._pm(p); h._zoom(3.0, p); print("KM zoom keeps the point under the mouse: ", h._pm(p).distance_to(w) < 1.0); await _shot("zoom")
	h._map_click(h._mp(g.world.info.poi.volcano[0], g.world.info.poi.volcano[2]), false); print("KM click on the volcano leads to: ", g.nav.place); h.zoom = 1.0; h.mid = Vector2.ZERO
	h._map_click(Vector2(100, 92 + 4.5 * h._row()), false); print("KM click on row 5 leads to: ", g.nav.place, ", in the list: ", g.nav.tour[4]); get_tree().quit()
