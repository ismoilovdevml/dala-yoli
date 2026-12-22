class_name Navigator extends Node
## Finds the way along the trails: a graph of every trail point, joined where trails meet, searched with A*.
var world: World
var graph := AStar2D.new()
var goal := Vector2.INF      # where the player wants to go
var place := ""              # id of the place there, "" for a free point on the map
var route := PackedVector2Array()
var chosen := false          # picked on the map by the player; otherwise the nearest undiscovered place
var at := 0                  # index of the route point just ahead
var left := 0.0              # metres still to drive
var turn := 0                # next bend: -1 left, 1 right, 0 none near
var turn_in := 0.0
var clock := 0.0

func build() -> void:
	var cells := {}; var id := 0; const C := 12.0
	for t: Array in world.info.trails:
		for i in t.size():
			var p := Vector2(t[i][0], t[i][1]); graph.add_point(id, p)
			if i > 0: graph.connect_points(id - 1, id)
			var k := Vector2i(floori(p.x / C), floori(p.y / C))
			for dx in [-1, 0, 1]: for dy in [-1, 0, 1]: for o: int in cells.get(k + Vector2i(dx, dy), []): if absi(o - id) > 1 and graph.get_point_position(o).distance_to(p) < C: graph.connect_points(o, id)
			cells.get_or_add(k, []).append(id); id += 1

func set_goal(p: Vector2, id: String, by_player: bool, from: Vector2) -> void: goal = p; place = id; chosen = by_player; plan(from)
func clear() -> void: goal = Vector2.INF; place = ""; chosen = false; route.clear(); left = 0; turn = 0

func plan(from: Vector2) -> void:
	route.clear(); at = 0
	if goal == Vector2.INF: return
	route = graph.get_point_path(graph.get_closest_point(from), graph.get_closest_point(goal), true)
	if route.is_empty() or route[-1].distance_to(goal) > 6.0: route.append(goal)

## Follows the car; plans again when it has left the route.
func update(p: Vector2, dt: float) -> void:
	clock -= dt
	if goal == Vector2.INF or clock > 0: return
	clock = .2; var b := 1e9; var n := at
	for i in range(maxi(at - 4, 0), mini(at + 60, route.size())): var d := route[i].distance_to(p); if d < b: b = d; n = i
	if b > 45.0 and route.size() > 1 and route[0].distance_to(p) > 45.0: plan(p); return
	at = mini(n + 1, route.size() - 1) if b < 25.0 else n
	left = p.distance_to(route[at]); for i in range(at, route.size() - 1): left += route[i].distance_to(route[i + 1])
	# the next real bend within 250 m: heading over 16 m before against 16 m after
	turn = 0; var run := p.distance_to(route[at])
	for i in range(at, route.size() - 3):
		if run > 250.0: break
		var a := route[i] - (route[i - 2] if i >= 2 else p); var c := route[i + 2] - route[i]; var w := a.angle_to(c)
		if absf(w) > .55 and a.length() > 2.0: turn = 1 if w > 0 else -1; turn_in = run; break
		run += route[i].distance_to(route[i + 1])
