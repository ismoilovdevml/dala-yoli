extends SceneTree
## godot --headless --path . -s tests/hood.gd : prints where the bonnet camera sits on every car.
func _initialize() -> void:
	for k: String in ["lc300", "lc200", "lc70", "tacoma", "hilux", "runner4", "raptor", "ranger", "bronco", "wrangler", "def110", "defender", "rock-crawler", "desert-prerunner"]:
		var sc: Node = load("res://assets/cars/%s.glb" % k).instantiate(); var b := sc.find_child("Body", true, false); var L: Array = b.find_children("*", "MeshInstance3D", true, false)
		if b is MeshInstance3D: L.append(b)
		var tm := []
		for m: MeshInstance3D in L:
			var x := Transform3D(); var n: Node = m
			while n != b: x = n.transform * x; n = n.get_parent()
			tm.append([m.mesh.generate_triangle_mesh(), x.affine_inverse()])
		var H := []; var z := 2.6
		while z > -.6:
			var y := 0.0
			for t in tm:
				var h: Dictionary = t[0].intersect_segment(t[1] * Vector3(.12, 1.62 if k != "def110" else 1.9, z), t[1] * Vector3(.12, .4, z))
				if h: y = maxf(y, (t[1].affine_inverse() * h.position).y)
			H.append(snappedf(y, .01)); z -= .1
		print("HOOD ", k, " ", H); sc.free()
	quit()
