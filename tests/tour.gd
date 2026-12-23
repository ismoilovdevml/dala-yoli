extends Node
## OFFROAD_TEST=tour : the journey visits every place once, repeats little road, and continues after a save. Headless.
var g: Node
func _ready() -> void: call_deferred("_run")
func _ok(n: String, v: bool) -> void: print("KM %s %s" % ["ok  " if v else "FAIL", n])
func _pos(k: String) -> Vector2: return Vector2(g.world.info.poi[k][0], g.world.info.poi[k][2])
## Drives the whole order along planned routes: [km, km on trail driven before]
func _drive(pick: Callable, avoid: bool) -> Array:
	var n: Navigator = g.nav; var at := _pos("start"); var used := {}; var km := 0.0; var again := 0.0; var left := []; left.assign(Hud.NAMES.keys().map(func(k: StringName) -> String: return String(k))); # erase() tells String from StringName
	var order := []
	while left.size() > 0:
		var k: String = pick.call(at, left); left.erase(k); order.append(k); var ids := n._way(at, _pos(k)); at = _pos(k)
		for i in ids.size() - 1:
			var l: float = n.graph.get_point_position(ids[i]).distance_to(n.graph.get_point_position(ids[i + 1])); km += l / 1000.0; if used.has(ids[i + 1]): again += l / 1000.0
			used[ids[i + 1]] = true; if avoid: n.graph.set_point_weight_scale(ids[i + 1], n.AGAIN)
	for id: int in used: n.graph.set_point_weight_scale(id, 1.0)
	return [km, again, order]
func _nearest(p: Vector2, left: Array) -> String:
	var b: String = left[0]
	for k: String in left: if _pos(k).distance_to(p) < _pos(b).distance_to(p): b = k
	return b
func _planned(_p: Vector2, left: Array) -> String:
	for k: String in g.nav.tour: if k in left: return k
	return ""
func _run() -> void:
	var n: Navigator = g.nav; var all := Hud.NAMES.keys(); g.go("start"); n.driven.clear(); var t := Time.get_ticks_usec(); g.new_tour(); var ms := (Time.get_ticks_usec() - t) / 1000.0
	var u := {}; for k: String in n.tour: u[k] = true
	_ok("journey has all %d places once, starts at %s, planned in %.0f ms" % [n.tour.size(), n.tour[0], ms], n.tour.size() == all.size() and u.size() == all.size() and n.tour[0] == "start"); print("KM ", " > ".join(n.tour))
	var a := _drive(_nearest, false); var b := _drive(_planned, true)
	print("KM nearest-first (before): %.1f km, %.1f km of it repeated" % [a[0], a[1]]); print("KM journey (now): %.1f km, %.1f km of it repeated" % [b[0], b[1]])
	# the car is put at each stop: the goal must be the next stop every time and never flip in between
	var order := []; var flips := 0
	for i in all.size():
		var k: String = n.next_stop(); order.append(k); var w: Vector3 = g.world.poi(k); g.world.collide(w); g.car.place(w, 0); var goal_ := ""
		for f in 44: await get_tree().physics_frame; if n.place != goal_ and f > 32: flips += int(goal_ != ""); goal_ = n.place
	_ok("stops reached in the planned order", order == n.tour); _ok("the goal never flips between stops", flips == 0); _ok("journey ends", n.next_stop() == "" and n.goal == Vector2.INF)
	# saves
	g.saved = {}; n.tour = []; n.seen = {}; g.found = {all[0]: true, all[3]: true, all[7]: true}; g._resume(); _ok("old save: %d stops, 3 done, next %s" % [n.tour.size(), n.next_stop()], n.tour.size() == all.size() and n.seen.size() == 3 and not g.found.has(n.next_stop()))
	var tr := n.tour.duplicate(); var nx: String = n.next_stop(); n.mark(5); g.saved = JSON.parse_string(JSON.stringify({tour = n.tour, seen = n.seen.keys(), driven = n.driven.keys(), points = n.graph.get_point_count()})); n.tour = []; n.seen = {}; n.driven = {}; g._resume()
	_ok("new save resumes the same journey", ",".join(n.tour) == ",".join(tr) and n.next_stop() == nx and n.driven.has(5))

	# starting over, through the button of the menu
	for k: String in all: g.found[k] = true
	g.hud.toggle_menu(); var bt: Button = null
	for x: Button in g.hud.menu.find_children("*", "Button", true, false): if x.text == Hud.AGAIN: bt = x
	var was: Vector3 = g.car.global_position; bt.pressed.emit(); _ok("the first press only asks (%s)" % bt.text, g.found.size() == all.size() and g.car.global_position.distance_to(was) < 1)
	bt.pressed.emit(); for f in 40: await get_tree().physics_frame
	var st := _pos("start"); _ok("starting over: %d found, %d / %d, next %s, %.0f m before it, menu closed" % [g.found.size(), n.seen.size(), n.tour.size(), n.next_stop(), g._here().distance_to(st)], g.found.is_empty() and n.seen.is_empty() and n.tour.size() == all.size() and n.next_stop() == "start" and n.place == "start" and n.driven.size() < 40 and not g.hud.menu.visible)
	var c: Vehicle = g.car; c.auto_input = true; var dir: Vector2 = (n.route[mini(n.at + 2, n.route.size() - 1)] - g._here()).normalized(); _ok("the car faces the road ahead", dir.dot(Vector2(sin(g.heading()), cos(g.heading()))) > .7)
	for k: String in n.tour.slice(0, 3): var w: Vector3 = g.world.poi(k); g.world.collide(w); c.place(w, 0); for f in 40: await get_tree().physics_frame
	_ok("then %d / %d, next %s = 4th on the list" % [n.seen.size(), n.tour.size(), n.next_stop()], n.seen.size() == 3 and n.next_stop() == n.tour[3]); get_tree().quit()
