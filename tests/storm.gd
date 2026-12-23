extends Node
## OFFROAD_TEST=storm OUT=<dir> [SHOTS=calm,gale] [AT=<place>] : the same woods in calm, gale, tornado and fog, to compare how trees and grass bend.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var c: Vector3 = w.poi(OS.get_environment("AT") if OS.has_environment("AT") else "forest"); w.collide(c); g.car.place(c, 1.0); g.weather.hour = 13.0
	for v in [["calm", 0], ["gale", 5], ["tornado", 6], ["fog", 4]]:
		if OS.has_environment("SHOTS") and not OS.get_environment("SHOTS").split(",").has(v[0]): continue
		g.weather.kind = v[1]; g.weather.jump(); g.weather.twist = 1.0 if v[1] == 6 else 0.0
		var e := c + Vector3(-13, 0, 15); e.y = w.height(e.x, e.z) + 2.6; w.stream(e, 1 << 30); g.cam.fov = 60; g.cam.look_at_from_position(e, c + Vector3(10, 3, -12))
		for i in 35:
			if v[1] == 6: g.weather.twister.global_position = c + Vector3(75, 0, -95); g.weather.twist_goal = g.weather.twister.global_position
			await get_tree().process_frame
		for k in 2: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s%d.jpg" % [OS.get_environment("OUT"), v[0], k], .9); await get_tree().create_timer(.35).timeout
		print("KM ", v[0])
	get_tree().quit()
