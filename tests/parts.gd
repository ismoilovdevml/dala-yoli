extends Node
## OFFROAD_TEST=parts : wheelbase, track and special nodes of every vehicle (headless).
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	for k: String in Vehicle.SPECS:
		g.car.setup(k); var w: Array = g.car.wheels; var n := []
		for q in g.car.find_children("*", "Node3D", true, false): if q.name.to_lower().contains("snork") or q.name.to_lower().contains("seat") or q.name.to_lower().contains("rim"): n.append(q.name)
		print("KM %s base %.2f z %.2f/%.2f track %.2f r %.2f wheel at %s names %s" % [k, w[0].rest.z - w[2].rest.z, w[0].rest.z, w[2].rest.z, w[0].rest.x * 2, w[0].r, g.car.to_local(g.car.steering_wheel.global_position), n.slice(0, 6)])
	var d: Dictionary = g.world.info; print("KM rivers ", d.river_rows, " cols ", d.river_cols)
	for r in d.river_rows.size(): var a: PackedFloat32Array = g.world._bytes("river%d.bin" % r).to_float32_array(); var c := int(d.river_cols); var m := c / 2; print("KM river ", r, " start ", a[m * 6], ",", a[m * 6 + 1], ",", a[m * 6 + 2], " end y ", a[(int(d.river_rows[r]) - 1) * c * 6 + m * 6 + 1], " attr ", a.slice(m * 6 + 3, m * 6 + 6))
	get_tree().quit()
