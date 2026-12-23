class_name Sound extends Node
## Everything you hear: engine, tyres, crashes, wind, surf, streams, rain, thunder, tornado, birds, the night, and music.
## Nature is recorded (tools/gen_sounds.py), the engine's upper range and the music are synthesized (tools/gen_media.py).
var car: Vehicle
## Revs each engine loop was made for (tools/gen_engines.py).
const REVS := {"diesel": [900.0, 1900.0, 3400.0], "diesel5": [800.0, 1700.0, 3200.0], "turbo": [1100.0, 2600.0, 4800.0], "six": [1100.0, 2600.0, 4800.0], "crawler": [1000.0, 2500.0, 5000.0], "race": [1300.0, 3300.0, 6200.0], "flat6": [1300.0, 3400.0, 6500.0], "v8": [1100.0, 3200.0, 6300.0], "v8sc": [1000.0, 2800.0, 5500.0], "v10": [1500.0, 4200.0, 7800.0], "v8t": [1400.0, 3800.0, 7200.0], "six_m": [1200.0, 3400.0, 6500.0],
	"gt3": [1400.0, 4200.0, 8000.0], "v8s": [1100.0, 3200.0, 6500.0], "v8old": [1000.0, 2900.0, 5700.0], "ev": [1500.0, 4500.0, 9000.0]}
var voice := ""

## Every engine has a voice of its own.
func _tune_in() -> void:
	voice = car.spec.engine
	for i in 3: var p: AudioStreamPlayer = loops[["engine_low", "engine_mid", "engine_high"][i]]; p.stop(); p.stream = _looped("eng_%s_%d" % [voice, i]); p.volume_db = -80
var weather: Weather
var world: World
var loops := {}
var music := AudioStreamPlayer.new()
var track := ""
var songs := {}
var music_on := true
var hit_t := 0.0
var last_gear := 1
var falls := AudioStreamPlayer3D.new()
var storm := AudioStreamPlayer3D.new()
var call_t := 12.0
var gust := 0.0
var clock := 0.0

func _stream(n: String) -> AudioStream:
	for e: String in ["ogg", "wav"]: if ResourceLoader.exists("res://assets/audio/%s.%s" % [n, e]): return load("res://assets/audio/%s.%s" % [n, e])
	return null

func _looped(n: String) -> AudioStream:
	var s := _stream(n).duplicate()
	if s is AudioStreamWAV: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
	else: s.loop = true
	return s

func _vol(n: String, v: float, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = loops[n]; p.volume_db = lerpf(p.volume_db, linear_to_db(clampf(v, .0001, 1)), .12); p.pitch_scale = clampf(pitch, .2, 3.0); var on := p.volume_db > -62.0
	if on and not p.playing: p.play(randf() * p.stream.get_length() * .8)
	elif not on and p.playing and v < .0005: p.stop()

func once(n: String, v: float, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new(); p.stream = _stream(n); p.volume_db = linear_to_db(clampf(v, .001, 1)); p.pitch_scale = pitch * randf_range(.93, 1.07); add_child(p); p.finished.connect(p.queue_free); p.play()

## A call from somewhere around the listener.
func _from_afar(n: String, v: float, near: float, far: float) -> void:
	var p := AudioStreamPlayer3D.new(); p.stream = _stream(n); p.volume_db = linear_to_db(v); p.unit_size = near; p.max_distance = 400; p.pitch_scale = randf_range(.94, 1.06); add_child(p); p.global_position = weather.eye + Vector3(randf_range(-1, 1), .25, randf_range(-1, 1)).normalized() * randf_range(near, far); p.finished.connect(p.queue_free); p.play()

func build() -> void:
	for n in ["engine_low", "engine_mid", "engine_high", "idle", "squeal", "scrub", "gravel", "mud", "snow", "breeze", "leaves", "gale", "howl", "rush", "surf", "lap", "gulls", "stream", "rain", "dawn", "birds", "nightingale", "crickets", "night", "frogs"]:
		var p := AudioStreamPlayer.new(); p.stream = _looped(n if n != "rush" else "wind"); p.volume_db = -80; add_child(p); loops[n] = p
	if AudioServer.get_bus_effect_count(0) == 0: var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -1.0; AudioServer.add_bus_effect(0, lim) # the bus outlives a change of map
	for n: String in ["music_dawn", "music_road", "music_dusk"]: songs[n] = load("res://assets/audio/%s.mp3" % n) # a load while driving would make the picture stop for a moment
	falls.stream = _looped("falls"); falls.unit_size = 26; falls.max_distance = 420; falls.volume_db = 4; add_child(falls); falls.global_position = world.fall_at
	if world.info.has("fall"): falls.play()
	storm.stream = _looped("tornado"); storm.unit_size = 130; storm.max_distance = 2600; storm.max_db = 6; storm.volume_db = 6; add_child(storm)
	add_child(music); music.volume_db = -17; music.finished.connect(func() -> void: track = "")
	car.hit.connect(func(k: float, what: String) -> void:
		if hit_t > 0: return
		hit_t = .28; var v := clampf(k * .20, .10, 1.0)
		if what == "ground": once("scrape", v * .7)
		else: once("%s%d" % [what, randi_range(1, 3)], v, lerpf(1.12, .92, v)))
	car.splash.connect(func(_a: Vector3, k: float) -> void: once("splash%d" % randi_range(1, 3), clampf(k * .55, .10, .8), lerpf(1.2, .85, clampf(k, 0, 1))))
	world.felled.connect(func(_a: Vector3, k: float, _c: bool) -> void: once("crack", clampf(.45 + k * .4, 0, 1), lerpf(1.25, .85, clampf(k, 0, 1))))
	world.landed.connect(func(at: Vector3, _k: float) -> void: once("fall", clampf(16.0 / maxf(at.distance_to(weather.eye), 16.0), .1, 1) * .8))
	weather.thunder.connect(func(d: float) -> void: create_tween().tween_callback(func() -> void: once("thunder%d" % randi_range(1, 5), 1.0 / (1.0 + d * .35), 1.0 - d * .05)).set_delay(d)) # a tween ends with this node, should the map change meanwhile

var wiping := false
var spraying := false
func _process(dt: float) -> void:
	var wp: bool = car.screen != null and car.screen.moving and car.screen.phase < 1.0
	if wp and not wiping: once("wiper", .16 if get_viewport().get_camera_3d() and car.cockpit and car.cockpit.visible else .05, 1.05)
	wiping = wp; var sp := car.screen != null and car.screen.squirt > 0
	if sp and not spraying: once("washer", .20 if car.cockpit and car.cockpit.visible else .06)
	spraying = sp
	hit_t -= dt; clock += dt; var rpm := car.engine * 9.549; var pull := .35 + .65 * car.throttle; var R: Array = REVS[car.spec.engine]; var lo := 1.0 - World.ss(R[0] * 1.15, R[1] * .93, rpm); var hi := World.ss(R[1] * 1.12, R[2] * .92, rpm); var mid := (1.0 - lo) * (1.0 - hi)
	if voice != car.spec.engine: _tune_in()
	var run := World.ss(260, 620, rpm); _vol("idle", run * sqrt(1.0 - World.ss(1500, 2900, rpm)) * (0.0 if voice == "ev" else .08 if car.sport else .26) * (.6 + .4 * car.throttle), rpm / 850.0); _vol("engine_low", run * sqrt(lo) * .42 * pull, rpm / float(R[0])); _vol("engine_mid", sqrt(mid) * .85 * pull, rpm / float(R[1])); _vol("engine_high", sqrt(hi) * .85 * pull, rpm / float(R[2]))
	var av := absf(car.speed); var g := 0.0; var m := 0.0; var sn := 0.0; var sk := 0.0; var rub := 0.0; var wt := 0.0
	for w in car.wheels:
		wt += w.water * .25
		if not w.contact: continue
		var k := absf(w.w * w.r) * .25
		match w.surf:
			"dirt", "gravel", "riverbed", "ash", "sand", "rock": g += k * (1.0 if w.surf in ["gravel", "riverbed", "ash"] else .5)
			"mud": m += k + w.slip * .12
			"snow", "packed": sn += k
			"asphalt": g += k * .16
			_: g += k * .10; sn += k * .05
		if w.surf in ["asphalt", "rock"]: sk += World.ss(.5, 1.6, w.slip / (.6 + .10 * av)) * World.ss(.8, 3.0, maxf(av, w.slip)) * .25 * (1.0 if w.surf == "asphalt" else .5)
		else: g += minf(w.slip, 8.0) * .3 * float(w.surf != "mud") # stones pushed along by a sliding wheel
		rub += car.brake * .25
	_vol("gravel", clampf(g / 20.0, 0, 1) * .26, .75 + g * .018); _vol("mud", clampf(m / 9.0, 0, 1) * .36, .75 + m * .03); _vol("snow", clampf(sn / 14.0, 0, 1) * .30, .85 + sn * .02); _vol("squeal", sk * .52 * (1.0 - weather.wetness * .8) * (1.0 if car.sport else .75), (1.04 if car.sport else .84) + sk * .10 + minf(av, 40.0) * .002); _vol("scrub", rub * World.ss(.5, 9.0, av) * .30, .75 + av * .012)
	# where the listener is decides what nature sounds like
	var p := weather.eye; var land := world.surface(p.x, p.z); var sh := world.shore_at(p.x, p.z); var h := p.y; var woods: float = land.b; var sea := (1.0 if World.mild else maxf(World.ss(350, 700, p.x), World.ss(-1150, -1400, p.z))) * sh.y; var hush := lerpf(1.0, .45, clampf(av / 22.0, 0, 1)) # tyres and engine mask quiet sounds
	gust = lerpf(gust, .55 + .45 * sin(clock * .31) * sin(clock * .137 + 1.0) + .25 * sin(clock * .83), 1.0 - exp(-dt * 1.5)); var wind := weather.wind * gust; var high := World.ss(150, 330, h)
	_vol("breeze", clampf(.10 + wind * .22 + high * .2, 0, .7) * (1.0 - woods * .4) * hush); _vol("leaves", clampf(wind * .42, 0, .9) * World.ss(.05, .5, woods + .12) * (.3 if weather.season == 3 else 1.0) * hush)
	_vol("gale", World.ss(1.5, 3.4, weather.wind) * (.35 + .55 * gust) + high * .12, .92 + .12 * gust); _vol("howl", World.ss(1.9, 3.6, weather.wind) * .35 * gust + high * .16 * gust, .9 + gust * .2); _vol("rush", clampf(av * av * .00040, 0, .28), .8 + av * .012)
	_vol("surf", (1.0 - World.ss(20, 330, absf(sh.x))) * sea * (.55 + .2 * weather.wind) * hush); _vol("gulls", (1.0 - World.ss(60, 380, absf(sh.x))) * World.ss(.3, .8, sea) * .40 * (1.0 - weather.night) * (1.0 - weather.rain) * hush)
	_vol("lap", (1.0 - World.ss(6, 60, absf(sh.x))) * (1.0 - sea) * .45 * hush)
	var near := 0.0
	for a in 8: var q := p + Vector3(cos(a * .785), 0, sin(a * .785)) * (5.0 + 10.0 * (a % 3)); var lv := world.water(q.x, q.z); if lv > -900 and lv > 1.0 and world.shore_at(q.x, q.z).x > 4.0: near += .125
	_vol("stream", clampf(near * 1.3 + wt * av * .12 + wt * .2, 0, .85), 1.0 + wt * .15); _vol("rain", weather.rain * .62, 1.0)
	var dry := (1.0 - weather.rain) * World.ss(3.0, 1.6, weather.wind); var warm: float = [1.0, .85, .5, .08][weather.season]; var low := 1.0 - World.ss(230, 330, h); var day := 1.0 - weather.night; var song := dry * warm * low * hush; var dawn := World.ss(9.5, 7.5, weather.hour) * day
	_vol("birds", song * day * (1.0 - dawn) * .42 * (.45 + .55 * woods)); _vol("dawn", song * dawn * .55); _vol("nightingale", song * weather.night * .34 * World.ss(.1, .6, woods) * (1.0 if weather.season < 2 and not World.tropic else 0.0))
	_vol("crickets", song * weather.night * (.40 if World.tropic else .26 if weather.season == 1 else .10)); _vol("night", song * weather.night * .16); _vol("frogs", song * weather.night * .36 * World.ss(.45, .8, land.g + near + float(World.tropic) * .25) * (1.0 - woods * .5))
	call_t -= dt
	if call_t < 0:
		call_t = randf_range(16, 48)
		if weather.night > .5 and dry > .4 and low > .5 and not World.tropic: _from_afar("owl%d" % randi_range(1, 3), .8, 14, 55)
	if weather.twist > .02: storm.global_position = weather.twister.global_position + Vector3(0, 30, 0); storm.volume_db = linear_to_db(weather.twist) + 6.0
	if (weather.twist > .02) != storm.playing: storm.playing = weather.twist > .02
	if car.gear != last_gear: if car.gear != 0: once("clunk", .12)
	last_gear = car.gear
	if music_on and track == "":
		track = "music_dusk" if weather.night > .5 or weather.hour > 18.5 else ("music_dawn" if weather.hour < 9.5 else "music_road"); music.stream = songs[track]; music.play()
	music.stream_paused = not music_on
