extends Node
## OFFROAD_TEST=stance : how far below its place in the model every wheel hangs when the car stands on flat ground (mm, FL FR RL RR). Headless with --fixed-fps 120.
var g: Node
func _ready() -> void:
	g.car.auto_input = true; g.car.freeze = true
	var pad := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(4000, 20, 400); cs.shape = bx; pad.add_child(cs); pad.position = Vector3(0, 1490, 0); g.add_child(pad)
	var cars: Array[Vehicle] = []
	for k: String in Vehicle.garage():
		var c := Vehicle.new(); c.world = g.world; c.weather = g.weather; c.auto_input = true; c.ground = "asphalt"; g.add_child(c); c.setup(k); c.global_transform = Transform3D(Basis(), Vector3((cars.size() - 13) * 40.0, 1500.6, 0)); cars.append(c)
	_run.call_deferred(cars)
func _run(cars: Array[Vehicle]) -> void:
	for i in 600:
		for c in cars: c.drive(0, 0, 0, 1)
		await get_tree().physics_frame
	for c in cars: print("KM %-16s %s  lift %.2f droop %.2f bump %.2f" % [c.kind, " ".join(c.wheels.map(func(w: Variant) -> String: return "%4.0f" % ((w.rest.y - w.node.position.y) * 1000))), c.spec.lift, c.spec.droop, c.spec.bump])
	get_tree().quit()
