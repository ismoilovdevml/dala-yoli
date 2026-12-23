extends Node
## OFFROAD_TEST=keys : presses every key the way a player does and checks that the game reacts (works headless).
var g: Node
func _tap(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e)
		for i in 4: await get_tree().process_frame
func _ready() -> void: call_deferred("_run")
func _ok(n: String, b: bool) -> void: print("KM %s %s" % ["ok  " if b else "FAIL", n])
func _run() -> void:
	var c: Vehicle = g.car
	for i in 30: await get_tree().physics_frame
	var m: int = g.mode; await _tap(KEY_C); _ok("C camera", g.mode != m)
	var l: bool = c.lights_on; await _tap(KEY_L); _ok("L lights", c.lights_on != l)
	l = c.low_range; await _tap(KEY_Q); _ok("Q low range", c.low_range != l)
	l = c.lock; await _tap(KEY_E); _ok("E lock", c.lock != l)
	l = c.rear_only; await _tap(KEY_G); _ok("G 2H / 4H", c.rear_only != l); await _tap(KEY_G)
	l = c.aired; await _tap(KEY_P); _ok("P tyre pressure", c.aired != l); await _tap(KEY_P)
	await _tap(KEY_X); _ok("X handbrake stays on", c.parked and c.handbrake > .9); await _tap(KEY_X); _ok("X releases it", not c.parked and c.handbrake < .1)
	await _tap(KEY_Z); _ok("Z engine off", not c.ignition); for i in 200: await get_tree().physics_frame
	_ok("engine has stopped (%.0f rpm)" % (c.engine * 9.55), c.engine < 1); await _tap(KEY_Z); for i in 200: await get_tree().physics_frame
	_ok("Z engine on (%.0f rpm)" % (c.engine * 9.55), c.ignition and c.engine > 60)
	await _tap(KEY_N); _ok("N opens the garage", g.hud.garage.visible); var tq: float = c.spec.torque; for q in [["power", 2], ["lift", 2], ["tyre", 2], ["ride", 0], ["color", 5], ["finish", 2]]: c.choose(q[0], q[1])
	g.hud._marks(); _ok("tuning works", c.spec.torque > tq * 1.4 and c.paint.size() > 0 and c.paint[0][0].albedo_color.r > .4); var old: String = c.kind; c.setup("lc70"); c.setup(old); _ok("each car keeps its tuning", c.tune.power == 2 and c.tune.color == 5 and is_equal_approx(Vehicle.SPECS[old].torque, tq)); c.tunes = {}; c.setup(old); await _tap(KEY_N); _ok("N closes the garage", not g.hud.garage.visible)
	await _tap(KEY_F); _ok("F winch on", c.winch); await _tap(KEY_F); _ok("F winch off", not c.winch)
	await _tap(KEY_V); _ok("V washes the windscreen", c.screen.squirt > 0)
	var told := " ".join(PauseMenu.HELP.map(func(q: Array) -> String: return " ".join(q[1].map(func(k: Array) -> String: return k[0])))).split(" ", false)
	for a in ["low", "lock", "reset", "time", "map", "menu", "hide", "fps", "photo", "drive2", "tyres", "winch", "wash", "cam", "light", "engine", "park", "garage"]: var n := OS.get_keycode_string((InputMap.action_get_events(a)[0] as InputEventKey).physical_keycode).replace("Escape", "Esc"); if not n in told: _ok("the help names " + n, false)
	g.mode = 4; await _tap(KEY_C); _ok("C reaches the cabin", g.mode == 5 and c.cockpit != null and c.cockpit.visible); c.setup("hilux"); c.clear_glass(true); await get_tree().process_frame; _ok("cabin survives a change of car", c.cockpit.visible); await _tap(KEY_C); _ok("cabin hidden outside", not c.cockpit.visible)
	l = g.hud.root.visible; await _tap(KEY_H); _ok("H hides the HUD", g.hud.root.visible != l); await _tap(KEY_H)
	l = g.hud.fps.visible; await _tap(KEY_F3); _ok("F3 fps", g.hud.fps.visible != l)
	await _tap(KEY_M); _ok("M opens the map", g.hud.map.visible); await _tap(KEY_M); _ok("M closes the map", not g.hud.map.visible)
	await _tap(KEY_ESCAPE); _ok("Esc opens the menu", g.hud.menu.visible and get_tree().paused); await _tap(KEY_ESCAPE); _ok("Esc closes the menu", not g.hud.menu.visible and not get_tree().paused)
	var at := Vector3(150, 0, 215); g.world.collide(at); c.place(at, .4)
	for i in 60: await get_tree().physics_frame
	var p := c.global_position; await _tap(KEY_R)
	for i in 60: await get_tree().physics_frame
	_ok("R back to the trail (moved %.0f m)" % p.distance_to(c.global_position), p.distance_to(c.global_position) > 30)
	p = c.global_position; g.go("gate")
	for i in 60: await get_tree().physics_frame
	_ok("map travel (moved %.0f m)" % p.distance_to(c.global_position), p.distance_to(c.global_position) > 100); get_tree().quit()
