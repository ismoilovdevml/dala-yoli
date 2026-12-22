extends Node
## OFFROAD_TEST=cabins OUT=<dir> : the view from the driver's seat of every car.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; g.weather.hour = 11.0; g.weather.kind = 0; g.weather.season = 1; g.weather.jump(); g.hud.root.visible = false; g.go("northwood")
	for k: String in Vehicle.SPECS:
		var p := c.global_position; var y: float = g.heading(); c.setup(k); c.place(p, y); g.mode = 5; c.clear_glass(true)
		for i in 45: c.drive(.4, 0, .35, 0); await get_tree().physics_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), k], .88)
	get_tree().quit()
