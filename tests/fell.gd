extends Node
## OFFROAD_TEST=fell [OUT=<dir>] : hits thin and thick trees at several speeds; tells which break and what speed is left (works headless).
var g: Node
func _ready() -> void: call_deferred("_run")
func _shot(n: String) -> void:
	if OS.has_environment("OUT"): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .9)
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; c.auto_input = true; c.setup("hilux"); g.weather.hour = 11.0; g.weather.kind = 0; g.weather.season = 1; g.weather.jump(); g.hud.root.visible = false; g.fixed = true
	var l: World.Layer = null
	for x in w.layers: if x.name == ("lone:0" if OS.has_environment("OUT") else "trees:0"): l = x
	var n := l.buf.size() / 12; var used := {}
	for want: Array in ([[.8, 13.0], [1.0, 15.0], [1.2, 19.0]] if OS.has_environment("OUT") else [[.55, 9.0], [.55, 3.0], [.9, 14.0], [1.2, 9.0], [1.2, 19.0]]):
		var at := Vector3.ZERO; var dir := Vector3.ZERO
		for i in range(0 if OS.has_environment("OUT") else 4000, n, 1 if OS.has_environment("OUT") else 7): # a tree of that size on nearly flat ground with a free run-up
			var s := Vector3(l.buf[i * 12], l.buf[i * 12 + 4], l.buf[i * 12 + 8]).length(); if absf(s - want[0]) > .05 or used.has(i): continue
			var p := Vector3(l.buf[i * 12 + 3], l.buf[i * 12 + 7], l.buf[i * 12 + 11]); if w.normal(p.x, p.z).y < .992 or w.water(p.x, p.z) > -900: continue
			w.collide(p); await get_tree().physics_frame; await get_tree().physics_frame
			for a in 12:
				var d := Vector3(sin(a * TAU / 12), 0, cos(a * TAU / 12)); var s0 := p - d * 9.0; var sp := SphereShape3D.new(); sp.radius = 1.3; var q := PhysicsShapeQueryParameters3D.new(); q.shape = sp; var free := absf(w.height(s0.x, s0.z) - p.y) < .7
				for k in 8: var o := s0 + d * k; o.y = w.height(o.x, o.z) + 2.0; q.transform.origin = o; if free and not c.get_world_3d().direct_space_state.intersect_shape(q, 2).filter(func(h: Dictionary) -> bool: return h.collider != c).is_empty(): free = false
				if free: at = p; dir = d; used[i] = true; break
			if at != Vector3.ZERO: break
		if at == Vector3.ZERO: print("KM no site for ", want); continue
		var s1 := at - dir * 8.0; w.stream(at, 1 << 30); c.place(s1, atan2(dir.x, dir.z)); await get_tree().physics_frame; await get_tree().physics_frame; var before := w.fallen.size(); var stumps := w.stumps.size(); c.linear_velocity = dir * want[1]; c.prev_v = c.linear_velocity; var left := 0.0; var side := dir.cross(Vector3.UP)
		var e := at + side * 11.0 - dir * 12.0; e.y = maxf(w.height(e.x, e.z), at.y) + 2.2; g.cam.fov = 70; g.cam.look_at_from_position(e, at + dir * 5.0 + Vector3(0, 3.0, 0))
		for i in 400:
			c.drive(0, 0, 0, 0); await get_tree().physics_frame
			if left == 0.0 and w.stumps.size() > stumps: left = c.linear_velocity.length(); 
			if w.stumps.size() > stumps and i in [75, 105, 150]: await _shot("fall_%.1f_%d" % [want[0], i])
		await _shot("done_%.1f_%d" % [want[0], int(want[1])]); var rb: RigidBody3D = w.fallen[-1] if w.fallen.size() > before else null
		print("KM tree %.2f hit at %.0f km/h: %s, speed after %.0f km/h%s, car tilt %.0f" % [want[0], want[1] * 3.6, "BREAKS" if rb else "stands", left * 3.6, ", lies at %.0f deg" % rad_to_deg(acos(rb.global_basis.y.y)) if rb else "", rad_to_deg(acos(c.global_basis.y.y))])
	get_tree().quit()
