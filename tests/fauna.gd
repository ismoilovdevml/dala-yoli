extends Node
## OFFROAD_TEST=fauna [OUT=<dir>] : lets the animals live for ten minutes and reports what they did; with OUT takes portraits instead.
var g: Node
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func snap(n: String, eye: Vector3, at: Vector3, fov := 40.0) -> void:
	g.fixed = true; g.cam.fov = fov; g.cam.global_position = eye; g.cam.look_at(at); for i in 10: await tick(); g.cam.global_position = eye; g.cam.look_at(at)
	await tick(); get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), n], .92)
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; var we: Weather = g.weather; var f: Fauna = g.fauna; c.auto_input = true; we.flow = false; we.day_minutes = 1e9; we.season = 1; we.hour = 10.5; we.kind = 0; we.jump()
	if OS.has_environment("OUT"): await _portraits(c, w, f); print("KM done"); get_tree().quit(); return
	var log := {}
	var toasts: Array[String] = []; f.met.connect(func(t: String, _m: String) -> void: toasts.append(t))
	for q: Array in [["westmeadow", 3000, false], ["northwood", 3000, true], ["fjordhead", 4000, false], ["fjordmouth", 5000, false]]:
		g.go(q[0]); log.clear(); f.known.clear(); f.rest = {bear = 2.0, fox = 1.0, whale = 1.0}; f.fox.here = false; f.bears[0].here = false; f.whale.here = false; var worst := 0.0; var bad := 0; var near := 1e9; var top := -99.0; var last := {}
		for i in q[1]:
			c.drive(.5 if q[2] and i > 1500 else 0.0, 0 if q[2] and i > 1500 else 1, 0, 0); f._process(.05)
			if i % 40 == 0: await get_tree().physics_frame
			for b: Fauna.Beast in [f.bears[0], f.bears[1], f.fox, f.whale]:
				if not b.here: last.erase(b); continue
				var k := b.kind + ("2" if b == f.bears[1] else "") + ":" + b.state; log[k] = log.get(k, 0) + 1
				if not b.pos.is_finite() or not b.node.global_transform.is_finite(): bad += 1
				if last.has(b) and b.kind != "whale" and last[b].distance_to(b.pos) < 60: worst = maxf(worst, last[b].distance_to(b.pos) / .05)
				if b.kind not in ["whale"] and w.water(b.pos.x, b.pos.z) > w.height(b.pos.x, b.pos.z) + .3: bad += 1
				last[b] = b.pos
			if f.fox.here: near = minf(near, f.fox.pos.distance_to(c.global_position))
			if f.whale.here: top = maxf(top, f.whale.pos.y)
			for e in f.eagles: if e.here and e.pos.y < w.height(e.pos.x, e.pos.z) + 3: bad += 1
		print("KM %s bad %d fastest %.1f m/s fox came to %.1f m whale top %.1f m toasts %s states %s" % [q[0], bad, worst, near, top, toasts, log])
	print("KM done"); get_tree().quit()

func _eye(w: World, p: Vector3, up: float) -> Vector3: return Vector3(p.x, w.height(p.x, p.z) + up, p.z)

func _portraits(c: Vehicle, w: World, f: Fauna) -> void:
	g.hud.root.visible = false; g.go("westmeadow"); for i in 30: await tick()
	f.set_process(false); var base := c.global_position; var spot := Vector3.INF
	for i in 200: var p := base + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)); p.y = w.height(p.x, p.z); if f.ok(p) and w.normal(p.x, p.z).y > .97 and w.surface(p.x, p.z).b < .1 and p.distance_to(base) > 14: spot = p; break
	for q: Array in [[f.bears[0], "eat"], [f.bears[0], "look"], [f.bears[0], "up"], [f.fox, "sit"], [f.fox, "look"], [f.fox, "run"]]:
		var b: Fauna.Beast = q[0]; for o: Fauna.Beast in [f.bears[0], f.fox]: o.node.visible = false
		f._show(b, spot, q[1]); b.yaw = .6; b.goal = .6; b.want = {walk = .94, run = 7.8}.get(q[1], 0.0); b.speed = b.want; g.fixed = true; var k := 1.0 if b.kind == "bear" else .42
		for i in 40: f._walk(b, .0 if i > 20 else .001, {walk = .84, run = 5.51}); g.cam.global_position = b.pos + Vector3(3.6, 1.3, 3.2) * k; await tick()
		if q[1] in ["look", "sit"]: # what the coat costs up close
			var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true); var ms: Array[float] = []
			for on: bool in [true, false]:
				b.node.visible = on; var a: Array[float] = []
				for i in 40: await tick(); a.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				a = a.slice(10); a.sort(); ms.append(a[15])
			b.node.visible = true; print("KM %s gpu %.2f ms with, %.2f ms without" % [b.kind, ms[0], ms[1]])
		await snap("%s_%s" % [b.kind, q[1]], _eye(w, b.pos + Vector3(4.2, 0, 3.6) * k, 1.1 * k), b.pos + Vector3(0, .85 * k, 0))
		b.node.visible = false
	if OS.has_environment("LAND"): return
	f.set_process(true); for i in 200: f._eagles(.05)
	f.set_process(false); for e in f.eagles: await snap("eagle%d" % f.eagles.find(e), e.pos + e.fwd() * 3.2 + Vector3(1.4, -1.6, 0), e.pos, 45); e.node.visible = false
	g.go("fjordmouth"); for i in 20: await tick()
	for st: String in ["roll", "dive", "breach"]:
		f.whale.here = false; f.rest.whale = 0; for i in 200: f.rest.whale = 0; f._whale(.05); if f.whale.here: break
		if not f.whale.here: print("KM no whale here"); return
		f.whale.state = st; f.whale.t = 0; f.whale.size = 1; g.fixed = true
		for s in 4:
			for i in int({roll = 4.0, dive = 7.0, breach = 3.7}[st] * 5):
				f._whale(.05); var p := f.whale.pos; g.cam.global_position = Vector3(p.x + 18, 5, p.z + 14); g.cam.look_at(Vector3(p.x, 1, p.z)); await tick()
			if s > 1: var h := f.whale.pos; await snap("whale_%s%d" % [st, s], Vector3(h.x + 18, 5, h.z + 14), Vector3(h.x, 1.0, h.z), 55)
