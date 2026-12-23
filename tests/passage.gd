extends Node
## Photographs the bridge and the tunnel of a map. OUT: folder, ONLY=a,b. A view: name, hour, weather, kind, share of the length for the car,
## then the eye as share of the length / metres left / metres up, and what it looks at in the same way, field of view.
var g: Node
const VIEWS := [["coast", 10.0, 0, "bridge", .02, -.05, 9.0, 5.0, .4, 0.0, 14.0, 60], ["bridge", 17.0, 1, "bridge", .30, .27, 1.5, 2.6, .5, 0.0, 6.0, 65], ["aside", 9.0, 1, "bridge", .5, .30, 190.0, 24.0, .5, 0.0, 14.0, 55], ["night", 22.0, 0, "bridge", .40, .37, 1.0, 2.6, .6, 0.0, 6.0, 62],
	["bank", 11.0, 0, "bridge", .80, .75, 1.0, 3.0, 1.0, 0.0, 3.0, 62], ["mouth", 10.0, 0, "tunnel", .06, .035, 0.0, 3.4, .3, 0.0, -4.0, 62], ["portal", 10.0, 0, "tunnel", .02, .10, 34.0, 12.0, .3, 0.0, 0.0, 55], ["dive", 11.0, 0, "tunnel", .28, .265, 0.0, 3.0, .5, 0.0, -2.0, 65],
	["under", 11.0, 0, "tunnel", .55, .535, 0.0, 3.0, .7, 0.0, 2.6, 65], ["side", 12.0, 0, "tunnel", .60, .59, 1.0, 2.0, .62, 40.0, 3.0, 75], ["up", 12.0, 0, "tunnel", .60, .59, 0.0, 1.6, .66, 3.0, 22.0, 80], ["deep", 23.0, 0, "tunnel", .60, .585, 0.0, 3.0, .75, 0.0, 2.6, 65], ["whale", 11.0, 0, "tunnel", .54, .555, 0.0, 2.0, .62, 2.0, 10.0, 75], ["fish", 11.0, 0, "tunnel", .50, .60, 3.0, 2.0, .62, 14.0, 4.0, 45], ["fish2", 11.0, 0, "tunnel", .50, .70, -3.0, 2.0, .72, -14.0, 1.0, 55], ["out", 9.0, 0, "tunnel", .22, .235, 0.0, 3.0, .05, 0.0, 3.0, 65]]
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var W: World = g.world; var w: Weather = g.weather; g.hud.root.visible = false; g.fixed = true; g.car.setup("hilux"); var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	for q: Array in VIEWS:
		if OS.has_environment("ONLY") and not q[0] in OS.get_environment("ONLY").split(","): continue
		var p: Passage = W.ways.filter(func(o: Passage) -> bool: return o.kind == q[3])[0]; w.hour = q[1]; w.night = smoothstep(.04, -.14, w.sun_dir(w.hour).y); w.kind = q[2]; w.season = 1; w.jump(); g.crossing = true
		var n := p.pts.size() - 1; var pick := func(i: int) -> Vector3: var k: float = q[i] * n; return (p.at(maxf(k, 0) * 2.0) + p.dir(0) * minf(k, 0) * 2.0) + p.frame(int(clampf(k, 0, n))).basis.x * float(q[i + 1]) + Vector3.UP * float(q[i + 2])
		var e: Vector3 = pick.call(5); var to: Vector3 = pick.call(8); if p.bridge() or q[0] == "portal": e.y = maxf(e.y, maxf(W.height(e.x, e.z), 0) + 1.6)
		var s: float = q[4] * p.length; var d := p.dir(s); w.eye = e; W.stream(e, 1 << 30); W.collide(p.at(s)); g.car.freeze = true; g.car.place(p.at(s), atan2(d.x, d.z)); g.car.set_lights(w.night > .3 or not p.bridge()); g.cam.fov = q[11]; g.cam.look_at_from_position(e, to); if q[0] == "bridge" or q[0] == "mouth": print("KM %s deck/ground: %s" % [q[3], range(0, 200, 10).map(func(i: int) -> String: return "%.1f/%.1f" % [p.pts[i].y, W.height(p.pts[i].x, p.pts[i].z)])])
		p.whale_s = clampf(s, 0, 1e9); p.clock = 13.0
		var a := []; for i in 45: await tick(); w.eye = e; if i > 28: a.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), q[0]], .9); a.sort(); print("KM %-7s GPU %.1f ms" % [q[0], a[a.size() / 2]])
	get_tree().quit()
