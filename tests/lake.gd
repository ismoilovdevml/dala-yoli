extends Node
## OFFROAD_TEST=lake OUT=<dir> : the car standing in the lake at three depths, seen from the normal camera; compare with --rendering-method gl_compatibility (the browser).
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.kind = 1; we.season = 1; we.hour = 8.5; we.jump(); c.setup("lc300"); var L: Dictionary = w.info.lake
	for q: Array in [["shallow", .4], ["door", 1.0], ["deep", 4.0]]:
		if OS.has_environment("ONLY") and q[0] != OS.get_environment("ONLY"): continue
		var p := Vector3(L.x, 0, L.z); while w.height(p.x, p.z) < L.level - q[1]: p.x += .5
		p.y = w.height(p.x, p.z); w.stream(p, 1 << 30); w.collide(p); c.place(p, PI / 2); c.drive(0, 1, 0, 1)
		for i in 50: await get_tree().physics_frame
		g._snap(); g.cam_yaw = g.heading() + PI * .8
		for i in 60: await tick()
		print("KM %s car %.1f ground %.1f water %.1f camera %.1f" % [q[0], c.global_position.y, w.height(p.x, p.z), L.level, g.cam.global_position.y]); get_viewport().get_texture().get_image().save_jpg("%s/lake_%s.jpg" % [OS.get_environment("OUT"), q[0]], .92)
	get_tree().quit()
