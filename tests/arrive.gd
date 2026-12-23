extends Node
## OFFROAD_TEST=arrive PLACE=.. : travels to every place of the map the way the big map does and checks that the car stands still on its wheels there.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; var bad := 0; var n := 0
	for k: String in g.world.info.poi:
		for kind: String in ["lc300", "huracan"]:
			c.setup(kind); g.go(k); var a := c.global_position; var low := 1.0
			for j in 300: c.drive(0, 1, 0, 1); await get_tree().physics_frame; low = minf(low, c.global_basis.y.y)
			var d := Vector2(c.global_position.x - a.x, c.global_position.z - a.z).length(); var ok := low > .82 and d < 2.5 and c.drown < .2; n += 1
			if not ok: bad += 1; print("KM FAIL %s %s %s: upright at least %.2f, slid %.1f m, fell %.1f m, drown %.2f, normal %s" % [World.place, k, kind, low, d, a.y - c.global_position.y, c.drown, g.world.normal(a.x, a.z).snappedf(.01)])
	print("KM %s: %d arrivals, bad %d" % [World.place, n, bad]); get_tree().quit()
