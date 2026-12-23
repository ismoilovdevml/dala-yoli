extends Node
## How much of the paved road is felt as asphalt, and how close to the road a stake stands.
var g: Node
func _ready() -> void:
	var w: World = g.world; var all := 0; var ok := 0
	for r in int(w.info.roads):
		var a := w._bytes("road%d.bin" % r).to_float32_array()
		for i in range(0, a.size(), 3): all += 1; ok += int(g.car.surface_at(Vector3(a[i], w.height(a[i], a[i + 1]), a[i + 1]), Vector3.UP, null) == "asphalt")
	var near := 1e9; for s: Vector3 in g.places.stakes: for t: Array in w.info.trails: for q: Array in t: near = minf(near, Vector2(q[0] - s.x, q[1] - s.z).length())
	print("KM asphalt %d of %d points, nearest stake to a trail %.1f m of %d" % [ok, all, near, g.places.stakes.size()]); get_tree().quit()
