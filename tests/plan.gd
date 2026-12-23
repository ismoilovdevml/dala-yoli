extends Node
## Lists the ways out to sea from every point that a crossing starts at: heading, metres, how high the land rises, how deep it gets.
var g: Node
func _ready() -> void:
	var w: World = g.world; var spots: Array = Passage.ROUTES[World.place].map(func(q: Array) -> Vector2: return q[2])
	for s: String in OS.get_environment("ALSO").split(" ", false): var v := s.split(","); spots.append(Vector2(float(v[0]), float(v[1])))
	for at: Vector2 in spots:
		var road := Passage.road_at(w, at); var out := []
		for h in range(0, 360, 10):
			var l := Passage.line(road[0], road[1], h, 700); var n := Passage.reach(w, l, 640); if n < 420: continue
			var top := -1e9; var land := 0.0; var deep := 0.0
			for i in int(n / Passage.STEP): var y := w.height(l[i].x, l[i].y); top = maxf(top, y); deep = minf(deep, y); if y > 0: land = i * Passage.STEP
			if land < 200: out.append("%d:%d/%d t%d d%d" % [h, n, land, top, deep])
		print("KM %s %s road %.0f y %.0f" % [World.place, at, rad_to_deg(atan2(road[1].x, road[1].y)), w.height(road[0].x, road[0].y)]); for i in range(0, out.size(), 7): print("KM   " + "; ".join(out.slice(i, i + 7)))
	get_tree().quit()
