extends Node
## The tropical map. Run with PLACE=tropics. Without OUT: checks of roads, places and the surfaces; with OUT=<dir>: pictures (ONLY=a,b picks some).
var g: Node
func _ready() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.kind = 0; we.hour = 9.0; we.jump(); c.setup("hilux" if Vehicle.SPECS.has("hilux") else "lc300")
	if OS.has_environment("OUT"): await _pictures(c, w, we); get_tree().quit(); return
	var bad := 0
	for k: String in Hud.NAMES: if not w.info.poi.has(k): bad += 1; print("KM no such place ", k)
	for k: String in Hud.NAMES: var p := w.poi(k); if w.water(p.x, p.z) > p.y + .6: bad += 1; print("KM place under water ", k, " ", p)
	var seen := {}; var steep := {}
	for i in w.info.trails.size():
		var L: Array = w.info.trails[i]; var kind: String = w.info.trail_kinds[i]
		for j in range(1, L.size()):
			var p := Vector3(L[j][0], w.height(L[j][0], L[j][1]), L[j][1]); var s := c.surface_at(p, w.normal(p.x, p.z), null); if not seen.has(kind): seen[kind] = {}
			seen[kind][s] = seen[kind].get(s, 0) + 1; var q := Vector2(L[j - 1][0], L[j - 1][1]); var gr := absf(w.height(q.x, q.y) - p.y) / maxf(q.distance_to(Vector2(p.x, p.z)), 1); if gr > steep.get(kind, [0])[0]: steep[kind] = [snappedf(gr, .01), p.round()]
	for k: String in seen: print("KM ", k, " ", seen[k], " steepest ", steep[k])
	var P := g.nav as Navigator; var far := 0
	for k: String in Hud.NAMES: P.set_goal(Vector2(w.info.poi[k][0], w.info.poi[k][2]), k, true, Vector2(w.info.poi.start[0], w.info.poi.start[2])); if P.route.size() < 2 and k != "start": bad += 1; print("KM no way to ", k)
	print("KM bad ", bad); get_tree().quit()

func _shot(n: String, at: Vector3, to: Vector3, fov: float) -> void:
	g.fixed = true; g.cam.fov = fov; g.cam.h_offset = 0; at.y = maxf(at.y, maxf(g.world.height(at.x, at.z), g.world.water(at.x, at.z)) + .6); g.cam.look_at_from_position(at, to); g.weather.eye = at; g.world.stream(at, 1 << 30)
	for i in 40: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "/%s.png" % n); print("KM ", n)

func _pictures(c: Vehicle, w: World, we: Weather) -> void:
	g.hud.root.visible = false; var only := OS.get_environment("ONLY").split(",", false)
	#   name, place, hour, weather, car moved along the trail m, camera: behind m, side m, up m, field of view
	for q: Array in [["avenue", "avenue", 8.2, 0, 0, 9, 2.2, 1.5, 55], ["noon", "avenue", 12.5, 0, 0, 9, 2.2, 1.5, 55], ["pass", "saddle", 9.0, 0, 0, 0, 0, 0, 60], ["passroad", "saddle", 8.3, 0, 130, 10, -2.5, 3.0, 62], ["cliff", "cliffroad", 16.5, 0, 0, 13, 2.5, 4.5, 62], ["rice", "terraces", 8.0, 0, 0, 14, 3, 5, 62], ["temple", "temple", 7.2, 0, 0, 0, 0, 0, 50], ["gate", "splitgate", 9.2, 0, -14, 9, 1.5, 1.8, 58], ["crossing", "splitgate", 9.2, 0, -14, 9, 1.5, 4.5, 58], ["jungle", "jungle", 11.0, 0, 30, 8, 1.8, 2.2, 62],
		["stream", "streamhi", 10.0, 0, 160, 9, 2, 2.2, 60], ["lava", "lavafield", 16.8, 0, 0, 9, 2.5, 2.0, 60], ["beach", "southbeach", 17.3, 0, 20, 9, 2.5, 1.8, 60], ["falls", "falls", 11.0, 0, 0, 14, 4, 3, 62], ["volcano", "volcano", 18.6, 0, -10, 12, 3, 4, 62], ["air", "saddle", 10.0, 1, 0, 0, 0, 0, 60]]:
		if only.size() > 0 and not only.has(q[0]): continue
		we.kind = q[3]; we.hour = q[2]; we.jump(); g.go(q[1]); var p := c.global_position
		var L: Array = []; var at := 0; var best := 1e9
		for t: Array in w.info.trails: for i in t.size(): var d := Vector2(t[i][0] - p.x, t[i][1] - p.z).length(); if d < best: best = d; L = t; at = i
		at = clampi(at + int(q[4] / 8), 1, L.size() - 2); var a := Vector3(L[at][0], 0, L[at][1]); var f := Vector3(L[at + 1][0] - L[at - 1][0], 0, L[at + 1][1] - L[at - 1][1]).normalized()
		if q[0] == "gate": var t: Array = w.info.gate; f = Vector3(t[2], 0, t[3]); a = Vector3(t[0], 0, t[1]) - f * 13.0
		w.stream(a, 1 << 30); w.collide(a); c.place(a, atan2(f.x, f.z)); c.drive(0, 1, 0, 1)
		for i in 60: await get_tree().physics_frame
		p = c.global_position; var s := Vector3(-f.z, 0, f.x)
		match q[0]:
			"pass": await _shot(q[0], Vector3(330, 130, -1480), Vector3(450, 160, -1120), q[8])
			"air": await _shot(q[0], Vector3(300, 420, 1900), Vector3(0, 150, 0), q[8])
			"temple": var t: Array = w.info.temple; await _shot(q[0], Vector3(t[0] + 30, w.info.lake.level + 3.2, t[1] + 34), Vector3(t[0] - 6, w.info.lake.level + 5.5, t[1]), q[8])
			_: await _shot(q[0], p - f * q[5] + s * q[6] + Vector3.UP * q[7], p + f * 6 + Vector3.UP * 1.2, q[8])
