extends Node
## OFFROAD_TEST=guard PLACE=.. : damaged saves, sounds after a change of map, the winch on a crossing, drying of the windscreen, version numbers. Uses its own file.
var g: Node
var bad := 0
func _ready() -> void: call_deferred("_run")
func _ok(n: String, b: bool) -> void: bad += 0 if b else 1; print("KM %s %s" % ["ok  " if b else "FAIL", n])
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; g.SAVE = "user://test_guard.json"
	for i in 60: await get_tree().physics_frame
	g.save(); var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(g.SAVE)); _ok("a good save is accepted", g._whole(good)); _ok("no half-written file stays", not FileAccess.file_exists(g.SAVE + ".new"))
	var broken := {"nothing": null, "a list": [], "no car": {}, "unknown car": {car = "tank"}}
	for q: Array in [["pos", null], ["pos", [1.0]], ["pos", ["a", "b"]], ["pos", [1e9, 0.0]], ["hour", "noon"], ["found", 5.0], ["found", [1.0]], ["tunes", []], ["tunes", {hilux = 3.0}], ["driven", ["x"]], ["seen", {}]]: var d := good.duplicate(true); d[q[0]] = q[1]; broken["%s = %s" % q] = d
	for k: String in ["pos", "hour", "season", "kind", "yaw"]: var d := good.duplicate(true); d.erase(k); broken["without " + k] = d
	for k: String in broken: if g._whole(broken[k]): _ok("damaged save refused: " + k, false)
	var f := FileAccess.open(g.SAVE, FileAccess.WRITE); f.store_string(JSON.stringify(good).left(60)); f.close(); g._load(); _ok("%d damaged saves refused, a cut one starts afresh" % broken.size(), c.global_position.is_finite())
	var again := Sound.new(); again.car = c; again.weather = g.weather; again.world = g.world; g.add_child(again); again.build(); _ok("one limiter after the sound is built twice", AudioServer.get_bus_effect_count(0) == 1); again.free()
	_ok("the waterfall is heard only where there is one", g.sound.falls.playing == g.world.info.has("fall"))
	for w: Passage in g.world.ways:
		var s := w.length * .5; g.world.collide(w.at(s)); var d := w.dir(s); c.place(w.at(s), atan2(d.x, d.z))
		for i in 60: c.drive(0, 1, 0, 1); await get_tree().physics_frame
		c.winch = false; c.toggle_winch(); var q := w.where(c.anchor); _ok("%s: the winch holds on to the road (%.1f m above it)" % [w.kind, q.y], q != Vector3.INF and absf(q.y) < .6 and absf(q.z) < 1.0); c.winch = false
	var left := []
	for fps: float in [30.0, 120.0]: # the same half second of drying
		g.weather.kind = 0; g.weather.jump(); c.screen.set_process(false); c.screen.set_physics_process(false); c.screen.runs.clear(); c.screen.moving = false; c.screen.rest = 9.0; c.screen.row = 0
		for i in range(1, c.screen.film.size(), 2): c.screen.film[i] = 200
		for i in int(fps * .5): c.screen._process(1.0 / fps)
		var sum := 0; for i in range(1, c.screen.film.size(), 2): sum += c.screen.film[i]
		left.append(sum)
	_ok("the windscreen dries alike at 30 and 120 frames a second (%s)" % [left], absf(left[0] - left[1]) < left[0] * .02)
	_ok("later versions", Update.later("1.0.1", "1.0.0") and Update.later("v1.10.0", "1.9.2") and Update.later("2", "1.9") and not Update.later("1.0.0", "1.0.0") and not Update.later("1.0", "1.0.0") and not Update.later("0.9.9", "1.0.0"))
	for k: String in World.PLACES: _ok("map data: " + k, World.there(k))
	DirAccess.remove_absolute(g.SAVE); print("KM bad %d" % bad); get_tree().quit()
