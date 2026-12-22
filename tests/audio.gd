extends Node
## OFFROAD_TEST=audio OUT=<dir> : visits places in different weather, records what is heard and prints level, peak and the loudest loops; also rams a tree and a rock.
var g: Node
func _ready() -> void: call_deferred("_run")
func _s(t: float) -> void: await get_tree().create_timer(t).timeout
func _run() -> void:
	g.car.auto_input = true; g.sound.music_on = false; var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec); var kinds := {}; g.car.hit.connect(func(_k: float, w: String) -> void: kinds[w] = kinds.get(w, 0) + 1)
	# name, place, hour, weather
	for v in [["beach_day", "surf", 12.0, 0], ["beach_gale", "surf", 12.0, 5], ["forest_dawn", "forest", 6.6, 0], ["forest_night", "forest", 23.0, 0], ["thunder", "start", 14.0, 3], ["falls", "waterfall", 12.0, 0], ["fjord", "fjordhead", 12.0, 0], ["tornado", "start", 14.0, 6]]:
		g.go(v[1]); g.weather.hour = v[2]; g.weather.kind = v[3]; g.weather.jump(); if v[3] == 6: g.weather.twist = 1.0
		for i in 100: g.car.drive(0, 0, 0, 1); await get_tree().physics_frame
		await _s(1.2); rec.set_recording_active(true); await _s(3.2); rec.set_recording_active(false); var w := rec.get_recording(); w.save_to_wav("%s/%s.wav" % [OS.get_environment("OUT"), v[0]]); var d := w.data; var e := 0.0; var pk := 0; for i in range(0, d.size() - 1, 2): var q := d.decode_s16(i); e += float(q) * q; pk = maxi(pk, absi(q))
		var L := []; for n: String in g.sound.loops: if g.sound.loops[n].playing and g.sound.loops[n].volume_db > -40: L.append([snappedf(g.sound.loops[n].volume_db, .1), n])
		L.sort(); L.reverse(); print("KM %s rms %.1f dB peak %.2f : %s" % [v[0], linear_to_db(sqrt(e / (d.size() / 2)) / 32768.0), pk / 32768.0, " ".join(L.slice(0, 7).map(func(a: Array) -> String: return "%s %s" % [a[1], a[0]]))])
		if v[3] == 6:
			g.fixed = true; var t: Vector3 = g.weather.twister.global_position; var c: Vector3 = g.car.global_position; var f := (t - c).normalized(); g.cam.look_at_from_position(c - f * 9 + Vector3(0, 3.5, 0), t + Vector3(0, 110, 0)); await _s(.6); get_viewport().get_texture().get_image().save_jpg(OS.get_environment("OUT") + "/tornado.jpg", .92); g.fixed = false; g.weather.kind = 0; g.weather.jump(); g.weather.twist = 0
	# drive straight into the nearest tree, then the nearest rock
	for what in ["trees:0", "rocks:0"]:
		var best := 1e9; var at := Vector3.ZERO; var o: Vector3 = g.world.poi("forest")
		for l in g.world.layers:
			if l.name != what: continue
			for i in range(0, l.buf.size(), 12): var p := Vector3(l.buf[i + 3], l.buf[i + 7], l.buf[i + 11]); var dd := p.distance_to(o); if dd < best and Vector3(l.buf[i], l.buf[i + 4], l.buf[i + 8]).length() > .8 and g.world.normal(p.x, p.z).y > .96: best = dd; at = p
		var c := at + Vector3(-7, 0, 0); g.world.collide(c); g.car.place(c, PI / 2); for i in 60: await get_tree().physics_frame
		g.car.linear_velocity = Vector3(11, 0, 0); for i in 150: g.car.drive(.6, 0, 0, 0); await get_tree().physics_frame
		print("KM rammed ", what, " heard ", kinds); kinds.clear()
	get_tree().quit()
