extends Node
## OFFROAD_TEST=cars : close-up beauty shot of every vehicle.
var g: Node
func _ready() -> void:
	var s: Vector3 = g.world.poi("start"); g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; g.weather.hour = 16.4; g.weather.day_minutes = 1e9; g.weather.kind = 0; g.weather.jump(); g.cam.fov = 38; var out := OS.get_environment("OUT"); var only := OS.get_environment("SHOTS").split(",", false)
	for k: String in Vehicle.SPECS:
		if only.size() > 0 and not only.has(k): continue
		g.car.setup(k); g.car.place(s, .7)
		for i in 60: await get_tree().process_frame
		var t: Transform3D = g.car.global_transform; g.cam.look_at_from_position(t * Vector3(4.6, 1.5, 5.6), t * Vector3(0, .75, .1))
		for i in 25: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/car_%s.jpg" % [out, k], .92)
	get_tree().quit()
