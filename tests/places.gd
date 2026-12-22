extends Node
## OFFROAD_TEST=places OUT=<dir> [ONLY=volcano,...] : photographs the special places and prints the GPU cost of each view.
var g: Node
## Draws even when the window is hidden or covered, so it can run behind other programs.
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	print("KM start")
	var w: Weather = g.weather; var W: World = g.world; g.hud.root.visible = false; g.fixed = true; g.car.setup("hilux"); var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	var v: Array = W.info.volcano; var ge: Array = W.info.geyser; var rd := W._bytes("road1.bin").to_float32_array(); var c: PackedFloat32Array = g.places.cave; var ci := int(c.size() / 15 * .45) * 15; var c2 := ci + 15 * 14
	# name, hour, season, kind, eye x z, metres above the ground, target x z, target height (NAN: above ground 2 m), field of view
	for q: Array in [["iceroad", 13.0, 2, 1, -1300, -930, 2.2, -1700, -330, 300, 45], ["iceroad2", 15.0, 1, 0, -1452, -683, 1.9, -1620, -390, 300, 60], ["volcano", 10.0, 1, 0, -560, 1480, 3, v[0], v[2], 210, 60], ["volcnight", 22.8, 1, 0, -900, 1900, 25, v[0], v[2], 220, 60], ["crater", 20.0, 1, 0, -1215, 1470, 3.5, v[0], v[2], 292, 75],
		["pools", 9.0, 1, 0, -150, -540, 24, -190, -592, 90, 65], ["geyser", 10.0, 1, 0, -150, -500, 2.4, ge[0], ge[2], 108, 62], ["cave", 13.0, 1, 0, c[ci], c[ci + 1], 2.2, c[c2], c[c2 + 1], c[c2 + 2] + 2.4, 75], ["lavender", 16.6, 1, 0, 330, 1424, 2.6, 480, 1385, 80, 60], ["tulips", 9.0, 0, 0, 330, 1436, 2.6, 480, 1490, 78, 60],
		["birch", 16.0, 1, 0, -100, 1480, 2.4, -190, 1500, 110, 65], ["sky", 9.0, 1, 0, -1880, -1505, 9, -500, -300, 100, 70], ["serp", 10.0, 1, 0, -1300, -1700, 60, -1750, -1560, 380, 65], ["fitz", 9.0, 2, 0, rd[90], rd[91], 1.9, rd[90] - 1000, rd[91] + 100, W.height(rd[90], rd[91]) + 170, 50], ["fitz2", 16.0, 2, 1, rd[330], rd[331], 2.2, rd[330] - 1000, rd[331] + 180, W.height(rd[330], rd[331]) + 150, 55], ["lake", 10.0, 1, 0, -120, 130, 22, -1500, 380, 380, 60]]:
		if OS.has_environment("ONLY") and not q[0] in OS.get_environment("ONLY").split(","): continue
		w.season = q[2]; w.hour = q[1]; g.places.burst_t = 99.0; w.night = smoothstep(.04, -.14, w.sun_dir(w.hour).y); w.kind = q[3]; w.jump(); var e := Vector3(q[4], W.height(q[4], q[5]) + q[6], q[5]); w.eye = e; W.stream(e, 1 << 30); W.collide(e); g.car.place(Vector3(e.x, 0, e.z + 300), 0); g.car.freeze = true; g.car.visible = false
		g.cam.fov = q[10]; g.cam.look_at_from_position(e, Vector3(q[7], q[9], q[8])); if q[0] == "geyser": g.places.burst_t = 0.0
		var a := []; for i in (230 if q[0] == "geyser" else 50): await tick(); w.eye = e; if i > 25: a.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		await tick(); get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), q[0]], .9); a.sort(); print("KM %-9s GPU %.1f ms" % [q[0], a[a.size() / 2]])
	get_tree().quit()
