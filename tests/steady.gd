extends Node
## OFFROAD_TEST=steady : frame-time timeline at one fixed view. MODE=vsync keeps vsync on. NOGI etc. via OFF=a,b
var g: Node
func _ready() -> void:
	if OS.get_environment("MODE") != "vsync": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.fixed = true; g.car.auto_input = true; var s: Vector3 = g.world.poi("start"); var p := s + Vector3(-7, 2.4, -8); g.weather.hour = 16.6; g.weather.day_minutes = 1e9; g.weather.kind = 0; g.weather.jump(); g.cam.fov = 58; g.cam.look_at_from_position(p, s + Vector3(4, 1, 4)); g.world.stream(p, 1 << 30)
	var vp := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	for k in 22:
		var n := 0; var t := Time.get_ticks_usec(); var worst := 0; var last := t; var gp := 0.0; var cp := 0.0; var pr := 0.0; var ph := 0.0
		while Time.get_ticks_usec() - t < 1000000:
			await get_tree().process_frame; n += 1; var q := Time.get_ticks_usec(); worst = maxi(worst, q - last); last = q; gp += RenderingServer.viewport_get_measured_render_time_gpu(vp); cp += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(); pr += Performance.get_monitor(Performance.TIME_PROCESS) * 1000; ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000
		print("KM t%d fps %d worst %.1f ms gpu %.1f rcpu %.1f process %.1f physics %.1f focus %s" % [k, n, worst / 1000.0, gp / n, cp / n, pr / n, ph / n, DisplayServer.window_is_focused()])
	get_tree().quit()
