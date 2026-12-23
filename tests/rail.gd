extends Node
## OFFROAD_TEST=rail : every car is steered into the railing of the bridge and the wall of the tunnel, 25 and 60 degrees, 50 km/h, and keeps pushing; no corner of its body may pass the rail. Headless with --fixed-fps 120; needs a map with both ways.
var g: Node
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	g.car.auto_input = true; g.car.freeze = true; var kinds := Vehicle.garage().filter(func(k: String) -> bool: return Vehicle.OUTLINE.has(k)); var bad := 0
	for w: Passage in g.world.ways:
		var L: Array[Vehicle] = []; var deep := {}; var from := (w.mouth if not w.bridge() else 0) + 24; var step := mini(14, (w.pts.size() - 20 - from) / kinds.size())
		for k: String in kinds: var c := Vehicle.new(); c.world = g.world; c.weather = g.weather; c.auto_input = true; c.ground = "asphalt"; c.collision_layer = 0; g.add_child(c); c.setup(k); L.append(c); deep[c] = -9.0
		for go: Array in [[25.0, 1.0], [-25.0, 1.0], [60.0, 1.0], [180.0 - 25.0, 1.0]]:
			for i in L.size():
				var c := L[i]; var f := w.frame(from + i * step); var b := (f.basis * Basis(Vector3.UP, deg_to_rad(go[0]))).orthonormalized(); c.global_transform = Transform3D(b, f.origin + Vector3.UP * .5); c.linear_velocity = b.z * 14.0; c.angular_velocity = Vector3.ZERO; c.prev_v = c.linear_velocity; c.steer = 0; c.gear = 1
				for q in c.wheels: q.w = 14.0 / q.r; q.z = Vector2.ZERO; q.s = 0; q.ps = 0
			for t in 300:
				for c in L: c.drive(.6, 0, 1.0 if go[0] in [25.0, 60.0] else -1.0, 0)
				await get_tree().physics_frame
				for c in L:
					var o: Array = Vehicle.OUTLINE[c.kind]; var n := clampi(int(w.where(c.global_position).x / Passage.STEP), 0, w.pts.size() - 1) if w.where(c.global_position) != Vector3.INF else -1
					if n < 0: deep[c] = 9.0; continue
					var inv := w.upright(n).affine_inverse()
					for sd: float in [-1.0, 1.0]: for q: Vector3 in [Vector3(sd * o[3], .8, o[1]), Vector3(sd * o[0], .8, o[1] - o[5]), Vector3(sd * o[0], .8, o[2] + o[6]), Vector3(sd * o[4], .8, o[2])]: deep[c] = maxf(deep[c], absf((inv * (c.global_transform * q)).x) - Passage.HALF_W + .04)
		for c in L: if deep[c] > .03: bad += 1
		print("KM %s: closest corner to the rail, cm (above 0 = inside it): %s" % [w.kind, "  ".join(L.map(func(c: Vehicle) -> String: return "%s %.0f" % [c.kind, deep[c] * 100]))])
		for c in L: c.queue_free()
	print("KM bad ", bad); get_tree().quit()
