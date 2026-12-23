extends Node
## OFFROAD_TEST=navidist : the distance the navigator shows while the car is out on the bridge must be real and shrink on the way ashore (headless).
var g: Node
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	g.car.auto_input = true; g.car.freeze = true; var w: Passage = g.world.ways.filter(func(o: Passage) -> bool: return o.bridge())[0]; var k: String = g.nav.next_stop(); var q: Array = g.world.info.poi[k]
	g.nav.set_goal(Vector2(q[0], q[2]), k, true, Vector2(w.at(0).x, w.at(0).z)); g.nav.left = 0.0; var was := 1e9; var ok := true
	for s: float in [420.0, 300.0, 180.0, 60.0]:
		g.car.global_position = w.at(s) + Vector3.UP * .3
		for i in 60: await get_tree().physics_frame
		print("KM %.0f m out on the bridge: %s %.0f m" % [s, k, g.nav.left]); ok = ok and g.nav.left < was and g.nav.left > 50; was = g.nav.left
	print("KM ok" if ok else "KM bad"); get_tree().quit()
