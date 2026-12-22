extends Node
## OFFROAD_TEST=ride OUT=<dir> : idles, drives a trail through the river and stops in rain, photographing the water and the
## tracks and recording what the player hears to ride.wav.
var g: Node
var c: Vehicle
var rec := AudioEffectRecord.new()
var t0 := 0
func _shot(n: String) -> void: await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/ride_%s.jpg" % [OS.get_environment("OUT"), n], .92)
func _mark(n: String) -> void: print("KM mark %s %.2f" % [n, (Time.get_ticks_msec() - t0) / 1000.0])
func _look(from: Vector3, to: Vector3) -> void:
	var a: Vector3 = c.global_transform * from; a.y = maxf(a.y, maxf(g.world.height(a.x, a.z), g.world.water(a.x, a.z)) + .35); g.cam.look_at_from_position(a, c.global_transform * to)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	c = g.car; c.auto_input = true; g.weather.day_minutes = 1e9; g.weather.hour = 15.0; g.weather.kind = 0; g.weather.jump(); g.hud.root.visible = false; AudioServer.add_bus_effect(0, rec)
	var L: Array = g.world.info.trails[int(OS.get_environment("TRAIL")) if OS.has_environment("TRAIL") else 5]; var wet := -1
	for i in L.size():
		if g.world.water(L[i][0], L[i][1]) > g.world.height(L[i][0], L[i][1]) + .15: wet = i; break
	if wet < 0: print("KM no ford on this trail"); get_tree().quit(); return
	var i := maxi(wet - 12, 1); c.place(Vector3(L[i][0], 0, L[i][1]), atan2(L[i + 1][0] - L[i][0], L[i + 1][1] - L[i][1])); g._snap(); await get_tree().create_timer(1.5).timeout
	rec.set_recording_active(true); t0 = Time.get_ticks_msec(); _mark("idle"); c.drive(0, 0, 0, 1); await get_tree().create_timer(3).timeout; _mark("drive"); g.fixed = true
	var t := 0.0; var in_water := 0.0; var out_t := -1.0; var n := 0
	while t < 20 and out_t < 3.0:
		while i < L.size() - 2 and Vector2(L[i][0] - c.global_position.x, L[i][1] - c.global_position.z).length() < 9: i += 1
		var d := Vector2(L[i][0] - c.global_position.x, L[i][1] - c.global_position.z); c.drive(.8 if c.speed < 10 else 0.0, 0, clampf(wrapf(atan2(d.x, d.y) - g.heading(), -PI, PI) * 2, -1, 1), 0)
		if n < 2: _look(Vector3(4.2, 1.2, 4.8), Vector3(0, .6, .5))
		else: _look(Vector3(1.6, 2.6, -8.5), Vector3(0, .2, -1.5))
		await get_tree().physics_frame; var dt := 1 / 120.0; t += dt; var w: bool = g.world.water(c.global_position.x, c.global_position.z) > c.global_position.y + .1
		if w and in_water == 0: _mark("ford")
		if w: in_water += dt
		elif in_water > .3: out_t = maxf(out_t, 0) + dt
		if (in_water > .35 and n == 0) or (in_water > .9 and n == 1) or (out_t > 1.0 and n == 2): await _shot(["splash1", "splash2", "exit"][n]); n += 1
	_mark("stop"); c.drive(0, 1, 0, 1); _look(Vector3(1.2, 2.3, -6.5), Vector3(0, -.2, -2.5)); await get_tree().create_timer(1).timeout; await _shot("tracks"); g.weather.kind = 3; g.weather.jump(); _mark("rain"); await get_tree().create_timer(4).timeout; _mark("end")
	rec.set_recording_active(false); rec.get_recording().save_to_wav(OS.get_environment("OUT") + "/ride.wav"); print("KM ride: %.1f s, in water %.1f s, top photos %d" % [t, in_water, n]); get_tree().quit()
