extends Node
## OFFROAD_TEST=navi : every pair of places must be joined by trails; then follows a route with the turn hints (headless).
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var n: Navigator = g.nav; var bad := 0; var P: Dictionary = g.world.info.poi; var worst := 0.0; var t := Time.get_ticks_usec(); var cnt := 0
	for a: String in P: for b: String in P:
		if a == b: continue
		n.set_goal(Vector2(P[b][0], P[b][2]), b, true, Vector2(P[a][0], P[a][2])); cnt += 1; var gap := 0.0; for i in n.route.size() - 1: gap = maxf(gap, n.route[i].distance_to(n.route[i + 1]))
		worst = maxf(worst, gap); if n.route.size() < 3 or gap > 60: bad += 1; print("KM   no way %s -> %s, gap %.0f m" % [a, b, gap])
	print("KM routes %d, broken %d, largest gap %.0f m, %.1f ms each" % [cnt, bad, worst, (Time.get_ticks_usec() - t) / 1000.0 / cnt])
	if World.place != "world": get_tree().quit(); return
	n.set_goal(Vector2(P.gate[0], P.gate[2]), "gate", true, Vector2(P.start[0], P.start[2])); var q := Vector2(P.start[0], P.start[2]); var log := []; var last := 9
	for i in n.route.size(): n.clock = 0; n.update(n.route[i], .1); if n.turn != last: last = n.turn; log.append("%d m left: %s %d m" % [n.left, ["left", "straight", "right"][n.turn + 1], n.turn_in])
	print("KM start -> gate ", log.slice(0, 12)); get_tree().quit()
