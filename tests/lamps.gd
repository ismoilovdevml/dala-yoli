extends Node
## OFFROAD_TEST=lamps OUT=<dir> [LIT=1] : flat front and rear pictures of every car, 2.6 x 1.95 m, to place and check the lamps.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var s: Vector3 = g.world.poi("start"); g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; var lit := OS.has_environment("LIT"); g.weather.hour = 20.5 if lit else 12.5; g.weather.kind = 1; g.weather.jump()
	g.cam.projection = Camera3D.PROJECTION_ORTHOGONAL; g.cam.size = 1.95; g.cam.near = .05; var only := OS.get_environment("SHOTS").split(",", false)
	for k: String in Vehicle.garage():
		if only.size() > 0 and not only.has(k): continue
		g.car.setup(k); g.car.place(s, .7); g.car.set_lights(lit)
		for i in 40: g.car.drive(0, 0, 0, 1); await get_tree().process_frame
		for side in ["front", "rear"]:
			if lit and side == "rear": g.car.handbrake = 1.0
			var t: Transform3D = g.car.global_transform; var z := 7.0 if side == "front" else -7.0
			for i in 8: t = g.car.global_transform; g.cam.look_at_from_position(t * Vector3(0, .975, z), t * Vector3(0, .975, 0), t.basis.y); await get_tree().process_frame
			await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); var h := im.get_height(); var w := int(h * 4.0 / 3.0); im = im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, h)); im.resize(640, 480); im.save_jpg("%s/%s_%s.jpg" % [OS.get_environment("OUT"), k, side], .92)
	get_tree().quit()
