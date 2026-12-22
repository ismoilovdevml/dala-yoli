extends SceneTree
## godot --headless --path . -s tests/roof.gd : prints the ROOF table (roof height, front and rear end, half width; bed rail for pickups) and the paint of every car.
func _initialize() -> void:
	for k: String in ["lc300", "lc200", "lc70", "tacoma", "hilux", "runner4", "raptor", "ranger", "bronco", "wrangler", "def110", "defender", "rock-crawler", "desert-prerunner"]:
		var sc: Node = load("res://assets/cars/%s.glb" % k).instantiate(); var b := sc.find_child("Body", true, false); var L: Array = b.find_children("*", "MeshInstance3D", true, false); var pt := []
		if b is MeshInstance3D: L.append(b)
		var tm := []
		for m: MeshInstance3D in L:
			for i in m.mesh.get_surface_count():
				var q := m.mesh.surface_get_material(i) as BaseMaterial3D
				if q and q.resource_name.begins_with("Paint"): pt.append([q.resource_name, q.albedo_color.to_html(false), q.albedo_texture != null])
			var x := Transform3D(); var n: Node = m
			while n != b: x = n.transform * x; n = n.get_parent()
			tm.append([m.mesh.generate_triangle_mesh(), x.affine_inverse()])
		var H := []; var z := 1.2
		while z > -2.7:
			var y := 0.0
			for t in tm:
				for sx in [.33, .52]:
					var h: Dictionary = t[0].intersect_segment(t[1] * Vector3(sx, 2.6, z), t[1] * Vector3(sx, .3, z))
					if h: y = maxf(y, (t[1].affine_inverse() * h.position).y)
			H.append(snappedf(y, .01)); z -= .3
		print("ROOF ", k, " ", H, " ", pt); sc.free()
	quit()
