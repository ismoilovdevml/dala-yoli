extends Node
## OFFROAD_TEST=gear OUT=<dir> : pictures of the suspension at work, mud on the windscreen and the wipers.
var g: Node
var c: Vehicle
func _ready() -> void: call_deferred("_run")
func _shot(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .9)
func _look(a: Vector3, b: Vector3, fov: float) -> void: g.cam.fov = fov; g.cam.look_at_from_position(c.global_transform * a, c.global_transform * b)
func _run() -> void:
	c = g.car; c.auto_input = true; g.weather.hour = 11.0; g.weather.kind = 0; g.weather.season = 1; g.weather.jump(); g.hud.root.visible = false; g.fixed = true; g.go("northwood"); var y: float = g.heading(); var at := c.global_position
	for k: String in ["hilux", "lc70", "raptor", "rock-crawler"]:
		c.setup(k); c.place(at, y); for i in 40: c.drive(0, 1, .7, 1); await get_tree().physics_frame
		var z: float = c.wheels[0].rest.z; var zr: float = c.wheels[2].rest.z
		_look(Vector3(1.9, .75, z + 2.1), Vector3(.45, .55, z), 38); await _shot("f_" + k); _look(Vector3(.6, .42, zr - 2.3), Vector3(.25, .5, zr), 52); await _shot("r_" + k)
	for k: String in ["hilux", "lc300"]:
		c.setup(k); c.place(at, y); for i in 20: c.drive(0, 1, 0, 1); await get_tree().physics_frame
		c.screen.throw("dust", 160); c.screen.throw("mud", 150); g.fixed = false; g.mode = 5; c.clear_glass(true); await get_tree().create_timer(.3).timeout; await _shot("mud_" + k)
		g._unhandled_input(InputEventKey.new()); c.screen.wash(); await get_tree().create_timer(.40).timeout; await _shot("jet_" + k); await get_tree().create_timer(.55).timeout; await _shot("wipe_" + k); await get_tree().create_timer(3.4).timeout; await _shot("clean_" + k)
		c.clear_glass(false); g.mode = 0; g.fixed = true; c.screen.throw("mud", 60); c.screen.washing = 0; c.screen.moving = true; c.screen.phase = .5; _look(Vector3(1.1, 2.1, 3.9), Vector3(0, 1.35, .8), 42); await get_tree().process_frame; await _shot("out_" + k)
	c.setup("lc300"); c.place(at, y); for i in 20: c.drive(0, 1, 0, 1); await get_tree().physics_frame
	c.screen.throw("mud", 90); _look(Vector3(1.5, 1.75, 2.3), Vector3(0, 1.5, .8), 42); c.screen.wash(); await get_tree().create_timer(.5).timeout; await _shot("jet_out")
	g.weather.kind = 2; g.weather.jump(); g.fixed = false; g.mode = 5; c.setup("hilux"); c.clear_glass(true); c.place(at, y)
	for i in 200: c.drive(.4 if c.speed < 7 else 0.0, 0, 0, 0); await get_tree().physics_frame
	await _shot("rain"); get_tree().quit()
