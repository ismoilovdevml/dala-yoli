extends Node
## OFFROAD_TEST=cost PLACE=start : GPU time with single features switched off, to find what is expensive.
var g: Node
func _ready() -> void: call_deferred("_run")
func _gpu(n: String) -> void:
	for i in 25: await get_tree().process_frame
	var s := 0.0; for i in 30: await get_tree().process_frame; s += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	print("KM %-14s %.1f ms" % [n, s / 30])
func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); g.car.auto_input = true
	g.go(OS.get_environment("PLACE") if OS.has_environment("PLACE") else "start"); var w: World = g.world; var e: Environment = g.weather.env
	for i in 80: await get_tree().process_frame
	await _gpu("all"); w.sea_node.visible = false; await _gpu("no sea"); w.sea_node.visible = true
	for m in w.waters: m.shader = null
	await _gpu("no water")
	for c in w.carpets: for n in c.nodes: n.transparency = 1.0; n.visibility_range_end = .01
	await _gpu("+no grass"); e.volumetric_fog_enabled = false; await _gpu("+no vol fog"); e.ssao_enabled = false; await _gpu("+no ssao"); g.weather.sun.shadow_enabled = false; await _gpu("+no shadow"); e.background_mode = Environment.BG_COLOR; await _gpu("+no sky"); g.car.visible = false; await _gpu("+no car"); get_tree().quit()
