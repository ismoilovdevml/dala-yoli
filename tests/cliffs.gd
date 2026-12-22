extends Node
## OFFROAD_TEST=cliffs OUT=<dir> [N=6] : cliffs seen from uphill, where their open back used to show, and from below.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var W: World = g.world; var b := W._bytes("cliffs.bin").to_float32_array(); g.hud.root.visible = false; g.fixed = true; g.weather.hour = 11.0; g.weather.kind = 0; g.weather.jump(); g.car.visible = false; var n := b.size() / 12; var want := int(OS.get_environment("N")) if OS.has_environment("N") else 5; print("KM cliffs ", n)
	for q in want:
		var i := int((q + .5) * n / want) * 12; var c := Vector3(b[i + 3], b[i + 7], b[i + 11]) + Vector3(b[i + 1], b[i + 5], b[i + 9]) * 5.0; var f := Vector3(b[i + 2], 0, b[i + 10]).normalized()
		for s in [["below", 34.0], ["above", -34.0]]:
			var e: Vector3 = c + f * s[1] + f.cross(Vector3.UP) * 12.0; e.y = maxf(W.height(e.x, e.z), W.water(e.x, e.z)) + 4.0; W.stream(e, 1 << 30); g.cam.fov = 62; g.cam.look_at_from_position(e, c); g.weather.eye = e
			for k in 14: await tick()
			get_viewport().get_texture().get_image().save_jpg("%s/%d_%s.jpg" % [OS.get_environment("OUT"), q, s[0]], .9)
	print("KM done"); get_tree().quit()
