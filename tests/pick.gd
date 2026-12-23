extends Node
## OFFROAD_TEST=pick CAR=<id> AT=x:y,x:y (0..1 of the seat picture of tests/lot.gd) : names the parts under these points, nearest first.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	g.fixed = true; g.car.auto_input = true; g.car.setup(OS.get_environment("CAR"))
	for i in 5: await get_tree().process_frame
	g.car.clear_glass(true)
	for i in 5: await get_tree().process_frame
	var inv: Transform3D = g.car.global_transform.affine_inverse(); var e: Vector3 = g.car.cockpit.eye; var look := Transform3D(Basis.looking_at(Vector3(0, -.12, 2)), e); var h := tan(deg_to_rad(35.0))
	for q in OS.get_environment("AT").split(","):
		var x := float(q.get_slice(":", 0)); var y := float(q.get_slice(":", 1)); var d := look.basis * Vector3((2 * x - 1) * h * 16.0 / 9.0, (1 - 2 * y) * h, -1).normalized(); var hits := []
		for m: MeshInstance3D in g.car.find_children("*", "MeshInstance3D", true, false):
			if not m.is_visible_in_tree() or not m.mesh: continue
			var t: Transform3D = inv * m.global_transform; var ti := t.affine_inverse()
			for s in m.mesh.get_surface_count():
				var a := m.mesh.surface_get_arrays(s); var am := ArrayMesh.new(); if a[0] == null or a[0].size() < 3: continue
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var tm := am.generate_triangle_mesh(); if not tm: continue
				var r := tm.intersect_segment(ti * e, ti * (e + d * 2.5)); if r: var p: Vector3 = t * r.position; var mt := m.get_active_material(s); hits.append([snappedf(p.distance_to(e), .01), str(m.get_path()).right(60), mt.resource_name if mt else "", p.snapped(Vector3.ONE * .01)])
		hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); print("KM %s %s %s" % [OS.get_environment("CAR"), q, hits.slice(0, 3)])
	get_tree().quit()
