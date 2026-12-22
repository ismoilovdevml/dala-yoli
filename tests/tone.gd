extends Node
## OFFROAD_TEST=tone OUT=<dir> [TRY="6:1.2:.0008,3:1.2:0"] : same views for comparing brightness between the renderers; TRY = sky light : contrast : haze (browser only).
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.season = 1; g.hud.root.visible = false; c.setup("hilux")
	var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	for q: Array in [["lakenorth", 8.5, 1], ["northwood", 13.0, 0], ["snow", 11.0, 0], ["beach", 18.6, 0], ["start", 23.0, 0]]:
		if OS.has_environment("ONLY") and q[0] != OS.get_environment("ONLY"): continue
		we.kind = q[2]; we.hour = q[1]; we.jump(); g.go(q[0]); c.drive(0, 1, 0, 1)
		for i in 50: await tick()
		for t in (OS.get_environment("TRY") if OS.has_environment("TRY") else "own").split(","):
			if t != "own": we.fill = float(t.get_slice(":", 0)); we.env.set("tonemap_agx_contrast", float(t.get_slice(":", 1))); we.haze_gl = float(t.get_slice(":", 2))
			for i in 6: await tick()
			print("KM %s %s gpu %.1f ms cpu %.1f ms" % [q[0], t, RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.viewport_get_measured_render_time_cpu(rid)]); get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [OS.get_environment("OUT"), q[0], t.replace(":", "_")], .92)
	print("KM done"); get_tree().quit()
