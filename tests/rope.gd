extends Node
## OFFROAD_TEST=rope OUT=<dir> : picture of the winch at work, and what the fine ground patch and the cabin cost per frame.
var g: Node
func _ready() -> void: call_deferred("_run")
func _gpu(n: String) -> void:
	var v := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(v, true); var a := []
	for i in 100:
		await get_tree().process_frame
		if i > 30: a.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
	a.sort(); print("KM %s: GPU %.1f ms (median), %d fps" % [n, a[a.size() / 2], Engine.get_frames_per_second()])
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; c.auto_input = true; c.setup("hilux"); g.weather.hour = 10.5; g.weather.kind = 0; g.weather.season = 1; g.weather.jump(); g.go("northwood"); g.hud.root.visible = false
	for i in 60: await get_tree().physics_frame
	await _gpu("behind the car"); w.fine_node.visible = false; await _gpu("without the fine ground patch"); w.fine_node.visible = true
	g.mode = 5; c.clear_glass(true); await _gpu("cabin"); c.clear_glass(false); g.mode = 0; g.fixed = true
	print("KM winch to ", c.toggle_winch()); for i in 60: c.drive(0, 0, 0, 0); await get_tree().physics_frame
	var e := c.global_transform * Vector3(4.5, 1.9, 6.5); g.cam.fov = 62; g.cam.look_at_from_position(e, c.global_transform * Vector3(-.5, .6, 4.5)); for i in 10: await get_tree().physics_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(OS.get_environment("OUT") + "/rope.jpg", .9); get_tree().quit()
