extends Node
## OFFROAD_TEST=heavy : GPU time of a frame behind the car at places of the current map (PLACE=tropics for the island). AT=a,b picks places.
var g: Node
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); g.car.auto_input = true; g.fixed = true
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	g.weather.hour = 10.0; g.weather.day_minutes = 1e9; g.weather.flow = false; g.weather.kind = 0; g.weather.jump()
	for k: String in OS.get_environment("AT").split(",", false):
		g.go(k); g.car.drive(0, 1, 0, 1)
		for i in 20: await get_tree().physics_frame
		var p: Vector3 = g.car.global_position; var f: Vector3 = g.car.global_basis.z; g.cam.fov = 60; g.cam.look_at_from_position(p - f * 8 + Vector3.UP * 3, p + f * 6 + Vector3.UP); g.world.stream(p, 1 << 30)
		for i in 15: await get_tree().process_frame
		var a: Array[float] = []; var guard := 0
		while a.size() < 15 and guard < 300:
			await get_tree().process_frame; guard += 1; var x := RenderingServer.viewport_get_measured_render_time_gpu(vp)
			if x > .1: a.append(x)
		a.sort(); print("KM %-12s GPU %5.1f ms  %.2fM prims  %d draws" % [k, a[a.size() / 2] if a.size() > 0 else -1.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("KM scale %.2f size %s" % [get_viewport().scaling_3d_scale, get_viewport().get_visible_rect().size]); get_tree().quit()
