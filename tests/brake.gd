extends Node
## Stopping distance of every car from 100 km/h with the brake key held down: dry asphalt, wet asphalt, gravel. Headless with --fixed-fps 120; ONLY=a,b picks cars.
var g: Node
var cars: Array[Vehicle] = []
func _ready() -> void:
	g.weather.day_minutes = 1e9; g.weather.flow = false; g.weather.kind = 0; g.weather.jump(); g.car.auto_input = true; g.car.freeze = true
	var pad := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(12000, 20, 6000); cs.shape = bx; pad.add_child(cs); pad.position = Vector3(0, 1490, 0); g.add_child(pad)
	var only := OS.get_environment("ONLY").split(",", false)
	for k: String in Vehicle.garage():
		if only.size() > 0 and not k in only: continue
		var c := Vehicle.new(); c.world = g.world; c.weather = g.weather; c.auto_input = true; g.add_child(c); c.setup(k); cars.append(c)
	call_deferred("_run")
func _stop(ground: String) -> Dictionary:
	for i in cars.size():
		var c := cars[i]; c.ground = ground; c.global_transform = Transform3D(Basis(), Vector3((i - 13) * 300.0, 1500.5, -1500)); c.linear_velocity = Vector3(0, 0, 30); c.angular_velocity = Vector3.ZERO; c.prev_v = c.linear_velocity; c.steer = 0; c.gear = 1; c.drive(0, 0, 0, 0)
		for w in c.wheels: w.w = 30.0 / w.r; w.z = Vector2.ZERO; w.s = 0; w.ps = 0
	for i in 100: await get_tree().physics_frame
	var a := {}; var b := {}
	for c in cars: a[c] = [c.global_position.z, c.speed]
	for i in 120 * 12:
		for c in cars:
			c.drive(0, 1 if c.speed > .3 and not b.has(c) else 0.0, 0, 0)
			if c.speed < .5 and not b.has(c): b[c] = [(c.global_position.z - a[c][0]) * pow(100 / 3.6 / a[c][1], 2), i / 120.0]
		await get_tree().physics_frame
		if b.size() == cars.size(): break
	return b
func _run() -> void:
	var dry := await _stop("asphalt"); var gravel := await _stop("gravel"); g.weather.wetness = 1.0; var wet := await _stop("asphalt")
	for c in cars: print("KM %-10s dry %.1f m in %.1f s   wet %.1f m   gravel %.1f m" % [c.kind, dry.get(c, [-1, 0])[0], dry.get(c, [-1, 0])[1], wet.get(c, [-1])[0], gravel.get(c, [-1])[0]])
	get_tree().quit()
