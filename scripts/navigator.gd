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
var tour: Array = []         # every place in driving order, one journey from the first to the last
var seen := {}               # places reached on this journey
var driven := {}             # trail points already driven: a route takes other ways where it can
var legs: Array[PackedVector2Array] = [] # the rest of the journey, for the map
const AGAIN := 2.5           # how much longer a trail may be before driving the same one again is better

func build() -> void:
	var cells := {}; var id := 0; const C := 16.0
	for t: Array in world.info.trails: # points of different roads are joined where they come close; the end of a road reaches a little further
		for i in t.size():
			var p := Vector2(t[i][0], t[i][1]); graph.add_point(id, p)
			if i > 0: graph.connect_points(id - 1, id)
			var k := Vector2i(floori(p.x / C), floori(p.y / C))
			for dx in [-1, 0, 1]: for dy in [-1, 0, 1]: for o: int in cells.get(k + Vector2i(dx, dy), []): if (o != id - 1 or i == 0) and graph.get_point_position(o).distance_to(p) < (C if i == 0 or i == t.size() - 1 else 12.0): graph.connect_points(o, id)
			cells.get_or_add(k, []).append(id); id += 1

func set_goal(p: Vector2, id: String, by_player: bool, from: Vector2) -> void: goal = p; place = id; chosen = by_player; plan(from)
func clear() -> void: goal = Vector2.INF; place = ""; chosen = false; route.clear(); left = 0; turn = 0

func plan(from: Vector2) -> void:
	route.clear(); at = 0
	if goal == Vector2.INF: return
	route = graph.get_point_path(graph.get_closest_point(from), graph.get_closest_point(goal), true)
	if route.is_empty() or route[-1].distance_to(goal) > 6.0: route.append(goal)

func _way(a: Vector2, b: Vector2) -> PackedInt64Array: return graph.get_id_path(graph.get_closest_point(a), graph.get_closest_point(b), true)

func _length(ids: PackedInt64Array) -> float:
	var l := 0.0
	for i in ids.size() - 1: l += graph.get_point_position(ids[i]).distance_to(graph.get_point_position(ids[i + 1]))
	return l

## Orders the places into one journey that starts at the given point: nearest first, then improved until no swap makes it shorter.
func make_tour(from: Vector2, places: Array) -> void:
	seen.clear(); legs.clear(); var n := places.size() + 1; var P: Array[Vector2] = [from]; var D: Array[PackedFloat32Array] = []
	for k: String in places: P.append(Vector2(world.info.poi[k][0], world.info.poi[k][2]))
	for id: int in driven: graph.set_point_weight_scale(id, 1.0) # plain road lengths
	for i in n: var r := PackedFloat32Array(); r.resize(n); D.append(r)
	for i in n: for j in range(i + 1, n): D[i][j] = _length(_way(P[i], P[j])); D[j][i] = D[i][j]
	for id: int in driven: graph.set_point_weight_scale(id, AGAIN)
	var o: Array[int] = [0]
	while o.size() < n:
		var b := -1
		for j in n: if not o.has(j) and (b < 0 or D[o[-1]][j] < D[o[-1]][b]): b = j
		o.append(b)
	var better := true
	while better:
		better = false
		for i in range(1, n - 1): # turn a stretch round
			for j in range(i + 1, n):
				var gain := D[o[i - 1]][o[i]] - D[o[i - 1]][o[j]] + (D[o[j]][o[j + 1]] - D[o[i]][o[j + 1]] if j + 1 < n else 0.0)
				if gain > .5: var mid := o.slice(i, j + 1); mid.reverse(); o = o.slice(0, i) + mid + o.slice(j + 1); better = true
		for i in range(1, n): # move one place elsewhere
			var k := o[i]; var cut := D[o[i - 1]][k] + (D[k][o[i + 1]] - D[o[i - 1]][o[i + 1]] if i + 1 < n else 0.0); var q := o.duplicate(); q.remove_at(i)
			for j in range(1, n):
				var add := D[q[j - 1]][k] + (D[k][q[j]] - D[q[j - 1]][q[j]] if j < n - 1 else 0.0)
				if cut - add > .5: q.insert(j, k); o = q; better = true; break
	tour = o.slice(1).map(func(i: int) -> String: return places[i - 1])

func next_stop() -> String:
	for k: String in tour: if not seen.has(k): return k
	return ""

## The rest of the journey as lines for the map, each leg avoiding what the earlier ones used.
func plan_tour(from: Vector2) -> void:
	legs.clear(); var used := {}
	for k: String in tour:
		if seen.has(k): continue
		var to := Vector2(world.info.poi[k][0], world.info.poi[k][2]); var ids := _way(from, to); var l := PackedVector2Array()
		for id in ids:
			l.append(graph.get_point_position(id))
			if not driven.has(id): used[id] = true; graph.set_point_weight_scale(id, AGAIN)
		legs.append(l); from = to
	for id: int in used: graph.set_point_weight_scale(id, 1.0)

func mark(id: int) -> void: driven[id] = true; graph.set_point_weight_scale(id, AGAIN)

## Follows the car; plans again when it has left the route.
func update(p: Vector2, dt: float, out := 0.0) -> void: # out: metres still to go to p, for a car on a bridge
	clock -= dt
	if clock > 0: return
	clock = .2; var on := graph.get_closest_point(p); if not driven.has(on) and graph.get_point_position(on).distance_to(p) < 9.0: mark(on)
	if goal == Vector2.INF: return
	var b := 1e9; var n := at
	for i in range(maxi(at - 4, 0), mini(at + 60, route.size())): var d := route[i].distance_to(p); if d < b: b = d; n = i
	if b > 45.0 and route.size() > 1 and route[0].distance_to(p) > 45.0: plan(p); n = 0 # off the roads, on a bridge for instance: straight to the nearest one
	at = mini(n + 1, route.size() - 1) if b < 25.0 else n
	left = p.distance_to(route[at]); for i in range(at, route.size() - 1): left += route[i].distance_to(route[i + 1])
	left += out
	# the next real bend within 250 m: heading over 16 m before against 16 m after
	turn = 0; var run := out + p.distance_to(route[at])
	for i in range(at, route.size() - 3):
		if run > 250.0: break
		var a := route[i] - (route[i - 2] if i >= 2 else p); var c := route[i + 2] - route[i]; var w := a.angle_to(c)
		if absf(w) > .55 and a.length() > 2.0: turn = 1 if w > 0 else -1; turn_in = run; break
		run += route[i].distance_to(route[i + 1])
