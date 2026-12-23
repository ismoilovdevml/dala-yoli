extends Node
## Looks for places where a road could leave the land: a straight line from a road point over open sea to the edge of the map.
var g: Node
func _ready() -> void:
	var w: World = g.world; var best := []
	for t in w.info.trails.size():
		var L: Array = w.info.trails[t]; var kind: String = w.info.get("trail_kinds", []) [t] if w.info.has("trail_kinds") else "paved"
		for i in range(2, L.size() - 2, 3):
			var a := Vector2(L[i][0], L[i][1]); var y := w.height(a.x, a.y); if y > 45: continue
			var f := Vector2(L[i + 2][0] - L[i - 2][0], L[i + 2][1] - L[i - 2][1]).normalized()
			for k in 36:
				var d := Vector2.from_angle(TAU * k / 36); var land := 0.0; var sea := 0.0; var ok := true; var deep := 0.0; var cut := 0.0
				for s in range(10, 760, 10):
					var p := a + d * s; if maxf(absf(p.x), absf(p.y)) > 2025: break
					var h := w.height(p.x, p.y)
					if h > 0:
						if sea > 0: ok = false; break
						land = s; cut = maxf(cut, h - y); if land > 170: ok = false; break
					else: sea = s - land; deep = minf(deep, h)
				if not ok or sea < 380 or deep > -14 or cut > 1.0: continue
				var turn := rad_to_deg(acos(minf(absf(d.dot(f)), 1))); best.append([land + turn * 1.2 + (0.0 if kind in ["paved", "cliff", "serp", "avenue", "straight"] else 90.0) + maxf(y - 14, 0) * 2.0, a.round(), roundi(rad_to_deg(atan2(d.x, d.y))), kind, "y %.0f land %d sea %d deep %.0f turn %.0f" % [y, land, sea, deep, turn]])
	best.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0]); var out := []
	for b: Array in best:
		if out.all(func(o: Array) -> bool: return o[1].distance_to(b[1]) > 350): out.append(b); print("KM %s %s" % [World.place, b])
		if out.size() > 7: break
	get_tree().quit()
