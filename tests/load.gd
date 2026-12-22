extends Node
## OFFROAD_TEST=load : what the windscreen in heavy rain and the running gear cost on the CPU (works headless), and that every car builds.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; g.weather.kind = 2; g.weather.jump()
	for k: String in Vehicle.SPECS:
		var t0 := Time.get_ticks_usec(); c.setup(k); c.place(c.global_position, 0); var made := (Time.get_ticks_usec() - t0) / 1000.0; for i in 3: await get_tree().physics_frame
		var s := c.screen; var a := 0; var worst := 0; s.moving = s.arms.size() > 0; s.phase = 0
		for i in 240: var t := Time.get_ticks_usec(); s._physics_process(1 / 120.0); s._physics_process(1 / 120.0); s._process(1 / 60.0); var u := Time.get_ticks_usec() - t; a += u; worst = maxi(worst, u)
		var t := Time.get_ticks_usec(); for i in 100: c.gear_parts._process(.016)
		print("KM %-16s setup %4.0f ms, screen %.2f ms a frame (worst %.2f), gear %.2f ms, glass %.2f m, wiper %.2f m" % [k, made, a / 240000.0, worst / 1000.0, (Time.get_ticks_usec() - t) / 100000.0, s.high - s.low, s.reach])
	get_tree().quit()
