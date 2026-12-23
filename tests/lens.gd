extends Node
## Stands the car in the surf and in deep water and looks through every camera: none may sink under the waves. Also: a floating car gets told how to come back.
var g: Node
func _ready() -> void:
	var c: Vehicle = g.car; var w: World = g.world; c.auto_input = true; g.weather.flow = false; c.setup("hilux"); var bad := 0; var spots: Array[Vector2] = []
	for want in [1.2, 5.0]: # depth
		for i in 20000:
			var p := Vector2(randf_range(-1900, 1900), randf_range(-1900, 1900)); if w.water(p.x, p.y) == 0.0 and absf(w.height(p.x, p.y) + want) < .3 and w.wave(p.x, p.y).z > 0: spots.append(p); break
	for p in spots:
		for mode in 5:
			var at := Vector3(p.x, 0, p.y); w.stream(at, 1 << 30); w.collide(at); c.place(at, 0.7); g.mode = mode; g.cine = Vector3.ZERO; g._snap(); var low := 1e9; var told := false
			for i in 1200:
				c.drive(.6, 0, .3, 0); await get_tree().physics_frame
				if i > 30: var e: Vector3 = g.cam.global_position; low = minf(low, e.y - w.sea_top(e.x, e.z))
				if g.afloat < 0: told = true
			var ok := low > .05; bad += int(not ok); print("KM %s  depth %.1f, camera %d: lowest %.2f m over the waves, floating %s" % ["ok " if ok else "BAD", -w.height(p.x, p.y), mode, low, told])
	print("KM bad %d of %d" % [bad, spots.size() * 5]); get_tree().quit()
