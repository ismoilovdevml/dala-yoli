extends SceneTree
## godot --headless --path . -s tests/lampz.gd : finds the skin of the car in front of every lamp and prints the LAMPS table for vehicle.gd.
const H := {"m4": [[.72, .66], [.55, .66]], "porsche": [[.72, .62]], "mustang": [[.74, .66]], "cobra": [[.58, .60]], "hummer": [[.70, 1.12]], "lc250": [[.66, 1.0]], "lc300vx": [[.78, 1.05]], "jeep41": [[.50, 1.02]], "runner06": [[.70, 1.02]], "lc300": [[.72, 1.10], [.80, .70]], "lc200": [[.78, 1.02]], "lc70": [[.53, .98]], "tacoma": [[.70, .98]], "hilux": [[.72, 1.0]], "runner4": [[.70, .98]], "raptor": [[.80, .90], [.80, .70]], "ranger": [[.74, 1.02]], "bronco": [[.69, 1.02]], "wrangler": [[.49, 1.03]], "def110": [[.64, 1.02]], "defender": [[.65, 1.0]], "rock-crawler": [[.25, 1.82]], "desert-prerunner": [[.64, .93], [.72, .62]]}
const T := {"m4": [[.62, .86]], "porsche": [[.62, .72]], "mustang": [[.66, .78]], "cobra": [[.555, .55]], "hummer": [[.80, 1.0]], "lc250": [[.74, 1.08]], "lc300vx": [[.72, 1.2]], "jeep41": [[.75, 1.0]], "runner06": [[.80, 1.15]], "lc300": [[.80, 1.2]], "lc200": [[.75, 1.15]], "lc70": [[.82, .9]], "tacoma": [[.84, 1.0]], "hilux": [[.82, .9]], "runner4": [[.75, 1.0]], "raptor": [[.93, .8]], "ranger": [[.84, 1.0]], "bronco": [[.74, 1.12]], "wrangler": [[.72, 1.07]], "def110": [[.72, .87]], "defender": [[.64, 1.17], [.64, 1.0]], "rock-crawler": [[.30, .92]], "desert-prerunner": [[.85, 1.04]]}
func _initialize() -> void:
	for k: String in H:
		var sc: Node = load("res://assets/cars/%s.glb" % k).instantiate(); var b := sc.find_child("Body", true, false); var L: Array = b.find_children("*", "MeshInstance3D", true, false)
		if b is MeshInstance3D: L.append(b)
		var tm := []
		for m: MeshInstance3D in L:
			var x := Transform3D(); var n: Node = m
			while n != b: x = n.transform * x; n = n.get_parent()
			tm.append([m.mesh.generate_triangle_mesh(), x.affine_inverse()])
		var out := []
		for part in [[H[k], 1.0], [T[k], -1.0]]:
			var a := []
			for p in part[0]:
				var z := 0.0
				for t in tm:
					for o in [Vector2.ZERO, Vector2(.03, 0), Vector2(-.03, 0), Vector2(0, .03)]:
						var h: Dictionary = t[0].intersect_segment(t[1] * Vector3(p[0] + o.x, p[1] + o.y, 3.6 * part[1]), t[1] * Vector3(p[0] + o.x, p[1] + o.y, .1 * part[1]))
						if h: var q: float = (t[1].affine_inverse() * h.position).z; if absf(q) > absf(z): z = q
				a.append("Vector3(%.2f, %.2f, %.2f)" % [p[0], p[1], z])
			out.append("[" + ", ".join(a) + "]")
		print('LAMP "%s": [%s],' % [k, ", ".join(out)]); sc.free()
	quit()
