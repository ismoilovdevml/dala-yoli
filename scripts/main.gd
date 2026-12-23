extends Node3D
## Wires the game together: input, cameras, discovery, saving, and scripted runs for testing.
const HERE := "user://place.txt" # which map was open last
var SAVE: String = "user://save.json"
var world := World.new()
var weather := Weather.new()
var car := Vehicle.new()
var cam := Camera3D.new()
var fx := Fx.new()
var sound := Sound.new()
var life := Wildlife.new()
var farm := Livestock.new()
var fauna := Fauna.new()
var hud := Hud.new()
var nav := Navigator.new()
var places := Places.new()
var signs := Signs.new()
var found := {}
var target := ""
var played := 0.0
var driven_m := 0.0        # metres driven on this journey
var level := 1             # graphics preset
var mode := 0              # 0 chase, 1 near chase, 2 bonnet, 3 wheel, 4 cinematic
var orbit := Vector2.ZERO
var orbit_t := 0.0
var cam_pos := Vector3.ZERO
var cam_yaw := 0.0
var cam_vel := Vector3.ZERO
var jolt := 0.0
var fixed := false         # a test script owns the camera
var cine := Vector3.ZERO
var stuck := 0.0
var afloat := 0.0   # s the car has been carried by the water
var was_dark := false
var probe_lit := -99.0
var probe := ReflectionProbe.new() # trees, sky and ground mirrored in the paint

func _ready() -> void:
	Lang.start(); Update.start(get_tree())
	World.place = OS.get_environment("PLACE") if OS.has_environment("PLACE") else "world"
	if not OS.has_environment("OFFROAD_TEST") and FileAccess.file_exists(HERE): World.place = FileAccess.get_file_as_string(HERE).strip_edges()
	if World.chosen != "": World.place = World.chosen
	if not World.PLACES.has(World.place) or not World.there(World.place): World.place = "world"
	if World.place != "world": SAVE = "user://save_%s.json" % World.place
	Vehicle.earth(World.place in ["tropics", "america"]); _keys(); world.weather = weather; add_child(world); world.build(); add_child(weather); weather.build(); weather.ground = world.height; weather.world = world; car.world = world; car.weather = weather; car.process_physics_priority = -1; add_child(car)
	cam.fov = 62; cam.far = 15000; cam.near = .07; cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.current = true; _load(); set_quality(int(Lang.kept.get("quality", 0 if OS.has_feature("web") else 1)))
	fx.car = car; fx.weather = weather; fx.world = world; add_child(fx); fx.build(); sound.car = car; sound.weather = weather; sound.world = world; add_child(sound); sound.build(); sound.music_on = Lang.kept.get("music", sound.music_on); places.world = world; places.weather = weather; places.sound = sound; places.car = car; add_child(places); places.build(); life.world = world; life.car = car; life.weather = weather; life.sound = sound; add_child(life); life.build({world = 18, tropics = 0, america = 8, isles = 6}[World.place]); if World.place == "isles": farm.world = world; farm.car = car; farm.weather = weather; farm.sound = sound; add_child(farm); farm.build()
	fauna.world = world; fauna.car = car; fauna.weather = weather; fauna.sound = sound; fauna.fx = fx; add_child(fauna); fauna.build(); fauna.met.connect(func(t: String, m: String) -> void: hud.toast(t, m)); nav.world = world; add_child(nav); nav.build(); signs.world = world; signs.nav = nav; signs.car = car; add_child(signs); signs.build(); hud.game = self; add_child(hud); hud.build()
	hud.pick_car.connect(func(k: String) -> void: var y := heading(); var p := car.global_position; car.setup(k); car.clear_glass(mode == 5); car.place(p, y); hud.toast(Vehicle.of(k).title, "")); weather.season_came.connect(func(i: int) -> void: hud.toast(["Bahor keldi", "Yoz keldi", "Kuz keldi", "Qish keldi"][i], "")); hud.set_season.connect(func(i: int) -> void: if not World.mild: weather.season = i; weather.jump()); hud.set_weather.connect(func(i: int) -> void: weather.kind = i); hud.set_hour.connect(func(h: float) -> void: weather.hour = h); hud.quality.connect(set_quality); hud.music.connect(func(_x: bool) -> void: sound.music_on = not sound.music_on); hud.travel.connect(func(k: String) -> void: hud.toggle_map(); go(k))
	car.hit.connect(func(k: float, _what: String) -> void: jolt = minf(jolt + k * .05, .35); _rumble(clampf(k * .2, 0, 1), .15))
	probe.size = Vector3(60, 40, 60); probe.max_distance = 260; probe.update_mode = ReflectionProbe.UPDATE_ONCE; probe.cull_mask = 1; probe.reflection_mask = 2; probe.enable_shadows = false; probe.mesh_lod_threshold = 8; probe.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not OS.has_feature("web"): add_child(probe) # redrawing it stalls a browser frame
	_wall(); _resume(); world.stream(car.global_position, 1 << 30); world.collide(car.global_position); weather.jump(); _snap()
	if OS.has_environment("OFFROAD_TEST"): var t: Node = load("res://tests/" + OS.get_environment("OFFROAD_TEST") + ".gd").new(); t.set("g", self); add_child(t)
	else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; hud.toast("Dala Yo'li", {world = "Vodiyni kashf eting", tropics = "Tropik orolni kashf eting", america = "Amerikani kashf eting", isles = "Irlandiya va Shotlandiyani kashf eting"}[World.place]); if Update.missed() != "": hud.toast("Yangilab bo'lmadi", "Eski versiya joyida. Keyinroq yana urinib ko'ring")

func _keys() -> void:
	var m := {gas = [KEY_W, KEY_UP], brake = [KEY_S, KEY_DOWN], left = [KEY_A, KEY_LEFT], right = [KEY_D, KEY_RIGHT], hand = [KEY_SPACE], cam = [KEY_C], light = [KEY_L], low = [KEY_Q], lock = [KEY_E], reset = [KEY_R], time = [KEY_T], map = [KEY_M], menu = [KEY_ESCAPE], hide = [KEY_H], fps = [KEY_F3], photo = [KEY_F12], look = [KEY_B], drive2 = [KEY_G], tyres = [KEY_P], winch = [KEY_F], wash = [KEY_V], engine = [KEY_Z], park = [KEY_X], garage = [KEY_N], update = [KEY_U]}
	var pad := {gas = [JOY_AXIS_TRIGGER_RIGHT, 1.0], brake = [JOY_AXIS_TRIGGER_LEFT, 1.0], left = [JOY_AXIS_LEFT_X, -1.0], right = [JOY_AXIS_LEFT_X, 1.0]}; var pb := {hand = JOY_BUTTON_A, cam = JOY_BUTTON_Y, light = JOY_BUTTON_DPAD_UP, low = JOY_BUTTON_LEFT_SHOULDER, lock = JOY_BUTTON_RIGHT_SHOULDER, reset = JOY_BUTTON_X, map = JOY_BUTTON_BACK, menu = JOY_BUTTON_START}
	for k: String in m:
		if InputMap.has_action(k): continue # the scene is loaded again when the map changes
		InputMap.add_action(k, .12)
		for c: int in m[k]: var e := InputEventKey.new(); e.physical_keycode = c; InputMap.action_add_event(k, e)
		if pad.has(k): var j := InputEventJoypadMotion.new(); j.axis = pad[k][0]; j.axis_value = pad[k][1]; InputMap.action_add_event(k, j)
		if pb.has(k): var j := InputEventJoypadButton.new(); j.button_index = pb[k]; InputMap.action_add_event(k, j)

func _exit_tree() -> void: get_tree().paused = false

## Leaves for the other map. Each map keeps its own journey; the car and its tuning come along.
## The far end of a bridge or a tunnel: the picture fades and the next map takes over, with the car on the same kind of crossing.
var crossing := false
var veil := ColorRect.new()
var on_way: Passage
func _cross(p: Vector3) -> void:
	if crossing: return
	var way := world.way_at(p); if way and way.where(p).x < 12.0: way = null
	if way != on_way: on_way = way; if way and way.where(p).x < 80.0 and car.linear_velocity.dot(way.dir(20)) > 0: hud.toast("Dengiz ko'prigi" if way.bridge() else "Shisha tunnel", Lang.t("Oxirida: %s") % Lang.t(Hud.SHORT[way.to]))
	for w in world.ways:
		var q := w.where(p); if q == Vector3.INF or q.x < w.length - 74.0 or car.linear_velocity.dot(w.dir(q.x)) < .5: continue
		crossing = true; var tw := create_tween(); _veil(w.kind, 0.0); tw.tween_property(veil, "color:a", 1.0, 1.1); await tw.finished; Passage.via = w.kind; move_to(w.to); return

func _veil(kind: String, a: float) -> void:
	if veil.get_parent() == null: var l := CanvasLayer.new(); l.layer = 0; add_child(l); l.add_child(veil); veil.set_anchors_preset(Control.PRESET_FULL_RECT); veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c := Color(.70, .76, .80).lerp(Color(.02, .03, .05), weather.night) if kind == "bridge" else Color(.01, .13, .17); veil.color = Color(c, a)

## Comes off the crossing that leads back to the map the car has left.
func _arrive() -> void:
	var same := world.ways.filter(func(o: Passage) -> bool: return o.kind == Passage.via); Passage.via = ""; if same.is_empty(): return
	var w: Passage = same[0]; var s := w.length - 96.0; var d := -w.dir(s); world.stream(w.at(s), 1 << 30); world.collide(w.at(s)); car.place(w.at(s), atan2(d.x, d.z)); car.ignition = true; car.parked = false; car.linear_velocity = d * 12.0
	_veil(w.kind, 1.0); create_tween().tween_property(veil, "color:a", 0.0, 2.2).set_delay(.4); _snap()

func move_to(k: String) -> void:
	save(); World.chosen = k; if not OS.has_environment("OFFROAD_TEST"): _note(k)
	if hud.menu.visible: hud.toggle_menu()
	hud.toast(Hud.MAPS[k], "Yo'lga chiqdik, bir necha soniya kuting"); for i in 3: await get_tree().process_frame
	get_tree().reload_current_scene()

func _note(k: String) -> void:
	var f := FileAccess.open(HERE, FileAccess.WRITE); if f: f.store_string(k); f.close()
	var other := "user://save.json" if k == "world" else "user://save_%s.json" % k; var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(other)) if FileAccess.file_exists(other) else null
	if d is Dictionary:
		d.car = car.kind; d.tunes = car.tunes; if Passage.via != "": d.hour = weather.hour
		_write(other, JSON.stringify(d))
	else: Vehicle.last = car.kind; Vehicle.last_tunes = car.tunes

func heading() -> float: return atan2(car.global_basis.z.x, car.global_basis.z.z)

func set_quality(i: int) -> void:
	level = i
	var v := get_viewport(); v.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if RenderingServer.get_current_rendering_driver_name() == "metal" else Viewport.SCALING_3D_MODE_BILINEAR if OS.has_feature("web") else Viewport.SCALING_3D_MODE_FSR2; var win := get_window()
	# Retina panels have ~6 million pixels. The two faster presets draw a 1920-wide picture that the display enlarges; the best one fills every pixel.
	win.content_scale_size = Vector2i(1920, 1080); win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND; win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if i == 2 else Window.CONTENT_SCALE_MODE_VIEWPORT
	v.scaling_3d_scale = [.58, .75, .55][i]; v.mesh_lod_threshold = [6.0, 4.0, 1.5][i]; weather.sun.directional_shadow_blend_splits = i == 2
	weather.env.ssil_enabled = i == 2; weather.env.ssao_enabled = i > 0; weather.sun.directional_shadow_max_distance = [180, 280, 420][i]; weather.env.volumetric_fog_enabled = i > 0; weather.env.sdfgi_enabled = false

func go(k: String) -> void:
	var p := world.poi(k); var steep := func(q: Vector3) -> float: return maxf(.93 - world.normal(q.x, q.z).y, 0) + maxf(.93 - world.normal(q.x + 2, q.z).y, 0) + maxf(.93 - world.normal(q.x - 2, q.z).y, 0) + maxf(.93 - world.normal(q.x, q.z + 2).y, 0) + maxf(.93 - world.normal(q.x, q.z - 2).y, 0)
	if steep.call(p) > .02: # the place itself lies on a slope: stop at the nearest level piece of road instead
		var least := 1e9; var o := p
		for t in world.info.trails:
			for q: Array in t:
				var d := Vector2(q[0] - o.x, q[1] - o.z).length(); if d > 60 or d > least: continue
				var c := Vector3(q[0], world.height(q[0], q[1]), q[1]); d += steep.call(c) * 400 + (1000 if world.water(q[0], q[1]) > c.y else 0); if d < least: least = d; p = c
	world.stream(p, 1 << 30); world.collide(p); var yaw := 0.0; var best := 1e9
	for t in world.info.trails: # face along the nearest trail
		for i in range(0, t.size() - 1): var d := Vector2(t[i][0] - p.x, t[i][1] - p.z).length(); if d < best: best = d; yaw = atan2(t[i + 1][0] - t[i][0], t[i + 1][1] - t[i][1])
	car.place(p, yaw); _snap(); nav.plan(Vector2(p.x, p.z))

func _snap() -> void: cam_yaw = heading(); cam_pos = Vector3.ZERO; orbit = Vector2.ZERO

func _load() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) and (not OS.has_environment("OFFROAD_TEST") or SAVE.contains("test_")) else null
	if _whole(d):
		car.tunes = d.get("tunes", {}); car.setup(d.car); for k: String in d.found: found[k] = true
		weather.hour = fposmod(d.hour, 24.0); weather.season = 1 if World.mild else clampi(d.season, 0, 3); weather.kind = clampi(d.kind, 0, 7); weather.flow = d.get("flow", false); var p := Vector3(d.pos[0], 0, d.pos[1]); world.collide(p); car.place(p, d.yaw)
		var w := world.way_at(p) # left at the far end of a crossing: wait a little nearer the land and face it
		if w and w.where(car.global_position).x > w.length - 120.0: var f := -w.dir(w.length - 120.0); car.place(w.at(w.length - 120.0), atan2(f.x, f.z))
		saved = d; driven_m = d.get("metres", 0.0)
	else: car.tunes = Vehicle.last_tunes; car.setup(Vehicle.last); var s := world.poi("start"); world.collide(s); car.place(s, .9)
	if Passage.via != "": _arrive()

## A save that was cut short or edited by hand must not stop the game: such a journey starts afresh.
static func _whole(d: Variant) -> bool:
	if not d is Dictionary or not d.get("car", "") in Vehicle.garage(): return false
	for k: String in ["hour", "season", "kind", "yaw"]: if not (d.get(k) is float or d.get(k) is int) or not is_finite(d[k]): return false
	for q: Array in [["found", TYPE_ARRAY], ["tour", TYPE_ARRAY], ["seen", TYPE_ARRAY], ["driven", TYPE_ARRAY], ["tunes", TYPE_DICTIONARY], ["metres", TYPE_FLOAT], ["points", TYPE_FLOAT], ["flow", TYPE_BOOL]]: if d.has(q[0]) and typeof(d[q[0]]) != q[1] and not (q[1] == TYPE_FLOAT and d[q[0]] is int): return false
	for t: Variant in d.get("tunes", {}).values(): if not t is Dictionary: return false
	for k: Variant in d.get("found", [0]) + d.get("tour", []) + d.get("seen", []): if not k is String: return false
	for k: Variant in d.get("driven", []): if not (k is float or k is int): return false
	var p: Variant = d.get("pos"); return p is Array and p.size() == 2 and p.all(func(v: Variant) -> bool: return (v is float or v is int) and absf(v) < 2047.0)

## Writes beside the file first, so that a crash in between leaves the old one whole.
static func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE); if f == null: return
	var ok := f.store_string(text); f.close(); if ok: DirAccess.rename_absolute(path + ".new", path)

## Puts the car back on the nearest trail, facing along it.
func to_trail() -> void:
	var on := world.way_at(car.global_position)
	if on and on.where(car.global_position).x > 30.0: # on a crossing: back to the middle of its road
		var s := on.where(car.global_position).x; var d := on.dir(s); var a := atan2(d.x, d.z); if absf(wrapf(a - heading(), -PI, PI)) > PI / 2: a += PI
		car.place(on.at(s), a); stuck = 0.0; _snap(); return
	var p := Vector2(car.global_position.x, car.global_position.z); var b := 1e9; var at := Vector3.ZERO; var yaw := 0.0
	for L: Array in world.info.trails:
		for i in range(1, L.size() - 1):
			var q := Vector2(L[i][0], L[i][1]); var d := q.distance_squared_to(p)
			if d < b and world.water(q.x, q.y) < world.height(q.x, q.y): b = d; at = Vector3(q.x, 0, q.y); yaw = atan2(L[i + 1][0] - q.x, L[i + 1][1] - q.y)
	if absf(wrapf(yaw - heading(), -PI, PI)) > PI / 2: yaw += PI
	world.collide(at); car.place(at, yaw); stuck = 0.0; _snap()

func save() -> void:
	if OS.has_environment("OFFROAD_TEST") and not SAVE.contains("test_"): return
	_write(SAVE, JSON.stringify({car = car.kind, tunes = car.tunes, found = found.keys(), metres = driven_m, tour = nav.tour, seen = nav.seen.keys(), driven = nav.driven.keys(), points = nav.graph.get_point_count(), hour = weather.hour, season = weather.season, kind = weather.kind, flow = weather.flow, pos = [car.global_position.x, car.global_position.z], yaw = heading()}))

func quit_game() -> void: save(); get_tree().quit()
func _notification(w: int) -> void: if w == NOTIFICATION_WM_CLOSE_REQUEST: save()

var saved := {}
func _resume() -> void: # the journey goes on where it stopped; a save from before journeys gets one through the places still missing
	if int(saved.get("points", 0)) == nav.graph.get_point_count(): for id: float in saved.get("driven", []): nav.mark(int(id))
	var all := Hud.NAMES.keys(); var t: Array = saved.get("tour", [])
	if t.size() > 0 and t.all(func(k: String) -> bool: return Hud.NAMES.has(k)):
		nav.tour = t; for k: String in saved.get("seen", []): nav.seen[k] = true
		for k: String in all: if not t.has(k): nav.tour.append(k)
		_next()
	else:
		var left := all.filter(func(k: String) -> bool: return not found.has(k)); new_tour(left if left.size() > 0 else all)
		if left.size() > 0 and left.size() < all.size(): var done := all.filter(func(k: String) -> bool: return found.has(k)); nav.tour = done + nav.tour; for k: String in done: nav.seen[k] = true

func _here() -> Vector2: return Vector2(car.global_position.x, car.global_position.z)

## Leads to the next stop of the journey, unless the player picked something on the map.
func _next() -> void:
	target = nav.next_stop()
	if not nav.chosen:
		if target == "": nav.clear()
		elif nav.place != target: guide(target, false); nav.plan_tour(_here())

## Plans one journey through every place, from here to the last one, each visited once.
func new_tour(places: Array = Hud.NAMES.keys()) -> void: nav.make_tour(_here(), places); nav.clear(); _next()

## The whole journey again from nothing: 0 places found, the car on the road just before the first one. Car, tuning and weather stay.
func restart() -> void:
	for id: int in nav.driven: nav.graph.set_point_weight_scale(id, 1.0)
	nav.driven.clear(); driven_m = 0.0; found.clear(); saved = {}; var s := world.poi("start"); var a := Vector2(s.x, s.z); nav.make_tour(a, Hud.NAMES.keys())
	var b := Vector2(world.info.poi[nav.tour[1]][0], world.info.poi[nav.tour[1]][2]); var best := -1.0; var at := a
	for id in nav.graph.get_point_ids(): # come from the side away from the second stop, so that nobody has to turn round
		var q := nav.graph.get_point_position(id); var d := q.distance_to(a)
		if d < 55 or d > 80 or world.water(q.x, q.y) > world.height(q.x, q.y): continue
		var l := nav._length(nav._way(q, b)); if l > best: best = l; at = q
	var way := nav.graph.get_point_path(nav.graph.get_closest_point(at), nav.graph.get_closest_point(a), true); var f := (way[mini(3, way.size() - 1)] - at) if way.size() > 1 else a - at
	var p := Vector3(at.x, 0, at.y); world.stream(p, 1 << 30); world.collide(p); car.place(p, atan2(f.x, f.y)); stuck = 0.0; _snap(); nav.clear(); _next(); save()
	hud.toast("Yangi sayohat", Lang.t("0 / %d, birinchi manzil: %s") % [nav.tour.size(), Lang.t(Hud.NAMES[nav.tour[0]])])

func guide(k: String, by_player := true) -> void: var p: Array = world.info.poi[k]; nav.set_goal(Vector2(p[0], p[2]), k, by_player, Vector2(car.global_position.x, car.global_position.z))

func _rumble(a: float, t: float) -> void: for j in Input.get_connected_joypads(): Input.start_joy_vibration(j, a * .6, a, t)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: orbit.x = wrapf(orbit.x - e.relative.x * .0035, -PI, PI); orbit.y = clampf(orbit.y + e.relative.y * .0025, -.5, 1.0); orbit_t = 2.6
	if e.is_action_pressed("menu"):
		if hud.map.visible: hud.toggle_map()
		elif hud.garage.visible: hud.toggle_garage(); save()
		else: hud.toggle_menu(); save()
	elif e.is_action_pressed("map"): hud.toggle_map()
	elif e.is_action_pressed("garage"): hud.toggle_garage(); save()
	elif e.is_action_pressed("update"): hud.open_update(); save()
	elif e.is_action_pressed("engine"):
		car.toggle_engine()
		if car.crank > 0: sound.once("starter", .30)
		hud.toast("Dvigatel yondi" if car.crank > 0 else "Dvigatel o'chirildi", "" if car.crank > 0 else "Tabiat ovozini tinglang.  Z: yoqish")
	elif e.is_action_pressed("park"): car.parked = not car.parked; sound.once("clunk", .3); hud.toast("Ruchnoy tortildi" if car.parked else "Ruchnoy tushirildi", "X: tushirish" if car.parked else "")
	elif e.is_action_pressed("cam"): mode = (mode + 1) % 6; car.clear_glass(mode == 5); cine = Vector3.ZERO
	elif e.is_action_pressed("light"): car.set_lights(not car.lights_on)
	elif e.is_action_pressed("low"):
		if car.sport: car.aids = not car.aids; sound.once("clunk", .3); hud.toast("Yordamchilar yoqildi" if car.aids else "Drift rejimi", "Mashina sirpanmaydi" if car.aids else "Orqasi erkin sirpanadi. Q: qaytarish")
		elif absf(car.speed) < 8: car.low_range = not car.low_range; sound.once("clunk", .3) 
	elif e.is_action_pressed("lock"): car.lock = not car.lock; sound.once("clunk", .3)
	elif e.is_action_pressed("drive2") and not car.sport: car.rear_only = not car.rear_only; sound.once("clunk", .3); hud.toast("2H" if car.rear_only else "4H", "Orqa g'ildiraklar tortadi" if car.rear_only else "To'rttala g'ildirak tortadi")
	elif e.is_action_pressed("tyres"):
		if absf(car.speed) < 3: car.aired = not car.aired; hud.toast("Shina: 15 PSI" if car.aired else "Shina: 35 PSI", "Qum, qor va loyda yaxshi tishlaydi" if car.aired else "Qattiq yo'l uchun")
		else: hud.toast("Avval to'xtang", "Shina bosimi faqat turganda o'zgaradi")
	elif e.is_action_pressed("winch"): var w := car.toggle_winch(); sound.once("clunk", .4); hud.toast("Lebyodka" if w != "" else "Lebyodka yechildi", Lang.t("Tortyapti: %s") % Lang.t(w) if w != "" else "")
	elif e.is_action_pressed("wash"): car.screen.wash()
	elif e.is_action_pressed("hide"): hud.root.visible = not hud.root.visible
	elif e.is_action_pressed("fps"): hud.fps.visible = not hud.fps.visible
	elif e.is_action_pressed("reset"): to_trail()
	elif e.is_action_pressed("photo"): var p := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) + "/DalaYoli-%s.png" % Time.get_datetime_string_from_system().replace(":", "-"); get_viewport().get_texture().get_image().save_png(p); hud.toast("Surat saqlandi", p)

## The map ends at 2048 m: the car is slowed down before it, held by a wall, and told why.
var at_border := false
func _border(p: Vector3) -> void:
	var out := maxf(absf(p.x), absf(p.z)) - 1985.0
	if out < 0: at_border = at_border and out > -40.0; return
	var n := Vector3(signf(p.x), 0, 0) if absf(p.x) > absf(p.z) else Vector3(0, 0, signf(p.z)); var v := car.linear_velocity.dot(n)
	if v > 1.0: car.apply_central_force(-n * (v - 1.0) * car.mass * clampf(out / 20.0, 0, 1) * 1.6)
	if out > 20.0 and not at_border: at_border = true; hud.toast("Xarita chegarasi", "Bu yog'i faqat manzara. M: xarita, R: yo'lga qaytish")

func _wall() -> void:
	var b := StaticBody3D.new(); b.collision_layer = 128; b.collision_mask = 0; car.collision_mask |= 128; add_child(b)
	for i in 4:
		var s := BoxShape3D.new(); s.size = Vector3(4200, 3000, 20) if i < 2 else Vector3(20, 3000, 4200); var c := CollisionShape3D.new(); c.shape = s; var d := 2046.0 * (1 if i % 2 else -1); c.position = Vector3(0, 0, d) if i < 2 else Vector3(d, 0, 0); b.add_child(c)

func _physics_process(dt: float) -> void:
	world.collide(car.global_position, 1 if OS.has_feature("web") else 1000); world.tracks_update(car.global_position)
	if not car.auto_input:
		if hud.menu.visible or hud.garage.visible: car.drive(0, .4 if absf(car.speed) > 1 else 0.0, 0, 1)
		else: car.keys(Input.get_action_strength("gas"), Input.get_action_strength("brake"), Input.get_axis("right", "left"), Input.get_action_strength("hand"), dt)
	if absf(car.speed) > .3: driven_m += absf(car.speed) * dt
	stuck = stuck + dt if car.throttle > .5 and absf(car.speed) < .6 and not hud.menu.visible and not car.auto_input else maxf(stuck - dt * 2.0, 0.0)
	afloat = afloat + dt if car.submerged > .1 and not car.wheels.any(func(w: Vehicle.Wheel) -> bool: return w.contact) else maxf(afloat - dt * 2.0, minf(afloat, 0.0))
	if afloat > 3.0: afloat = -20.0; hud.toast("Mashina suvda suzyapti", "R: yo'lga qaytish")
	if afloat < 0: afloat = minf(afloat + dt, 0.0)
	if stuck > .7 and (car.parked or not car.ignition): stuck = -4.0; hud.toast("Dvigatel o'chiq" if not car.ignition else "Ruchnoy tortilgan", "Z: yoqish" if not car.ignition else "X: tushirish")
	elif stuck > 2.5: stuck = -6.0; hud.toast("Tiqilib qoldingizmi?", "F: lebyodka bilan tortish     R: yo'lga qaytish")
	if car.shake > 3.0: _rumble(clampf(car.shake * .06, 0, .7), .05)
	if world.lava(car.global_position.x, car.global_position.z) and car.global_position.y < world.height(car.global_position.x, car.global_position.z) + 1.6: hud.toast("Lava!", "Juda issiq, mashina yo'lga qaytarildi"); sound.once("splash1", .5, .6); to_trail()
	jolt = move_toward(jolt, 0, dt * .6); var p := car.global_position
	_border(p)
	_cross(p)
	if maxf(absf(p.x), absf(p.z)) > 2047 or (p.y < -9 and not world.dry(p)): go("start" if found.is_empty() else found.keys()[-1])
	var here := Vector2(p.x, p.z); var foot := here; var out := 0.0; var way: Passage = world.way_at(p)
	if way != null and way.on_deck(way.where(p)): out = way.where(p).x; foot = Vector2(way.at(0).x, way.at(0).z) # over the sea the way ashore comes first
	nav.update(foot, dt, out)
	if nav.chosen and nav.goal.distance_to(here) < 18: hud.toast("Yetib keldingiz", Hud.NAMES.get(nav.place, "")); nav.clear(); _next()
	if Engine.get_physics_frames() % 30 == 0:
		for k: String in Hud.NAMES:
			if Vector2(world.info.poi[k][0] - p.x, world.info.poi[k][2] - p.z).length() > 24: continue
			var first := not found.has(k); var stop := not nav.seen.has(k); found[k] = true; nav.seen[k] = true
			if not first and not stop: continue
			var end := nav.next_stop() == ""
			hud.toast(Hud.NAMES[k], "Sayohat yakunlandi: hamma joyni ko'rdingiz!" if end else Lang.t("Yangi joy topildi: %d / %d" if first else "Manzilga yetdingiz: %d / %d") % [nav.seen.size(), nav.tour.size()]); sound.once("discover", .5, 1.0); save()
		_next()

func _process(dt: float) -> void:
	played += dt; if not fixed: _camera(minf(dt, .05))
	var at := car.global_position + Vector3(0, 1.3, 0)
	# moving the probe is what redraws it: do so every few metres, and when the light has changed
	var lit: float = weather.sun.light_energy + weather.cover * 2.0 + weather.night * 3.0 + weather.hour * .5
	if probe.is_inside_tree() and (probe.global_position.distance_to(at) > 9.0 or absf(lit - probe_lit) > .3): probe.global_position = at + Vector3(0, randf() * .02, 0); probe_lit = lit
	var e := cam.global_position; weather.eye = e; RenderingServer.global_shader_parameter_set("cam_pos", e); RenderingServer.global_shader_parameter_set("car_pos", car.get_global_transform_interpolated().origin); world.car_at = car.global_position; world.stream(e, 1 if OS.has_feature("web") else 5); world.flow(e, dt);
	if Input.is_action_pressed("time") and not hud.menu.visible: weather.hour = fposmod(weather.hour + dt * 1.5, 24.0)
	# lamps come on at dusk and go off at dawn; L still overrides them in between
	var dark: bool = weather.night > (.25 if was_dark else .45)
	if dark != was_dark: was_dark = dark; car.set_lights(dark)

var show_a := 2.4
func _showroom(dt: float) -> void: # garage: slowly round the car, which stands left of the panel
	show_a += dt * .22; var fo := car.global_position + Vector3(0, .95, 0); var p := fo + Vector3(sin(show_a), .28, cos(show_a)) * 6.4; p = world.clear_view(p, car.global_position, .7, .7)
	cam.fov = 48; cam.h_offset = 1.25; cam.look_at_from_position(p, fo); cam_pos = Vector3.ZERO

## The head of the driver goes with the seat, so the dashboard stands almost still in the picture. The neck takes up only the quick knocks,
## and never more than GIVE: a horizon held any steadier makes the whole cabin swing before the eyes.
const GIVE := .007 # radians, .4 degrees
var head_q := Quaternion.IDENTITY
var head_at := Vector3.INF
func _head(t: Transform3D, eye: Vector3, dt: float) -> Transform3D:
	var q := t.basis.get_rotation_quaternion()
	if head_at.distance_to(eye) > 4.0: head_q = q
	elif dt > 0.0:
		var rel := (q.inverse() * head_q).normalized(); if rel.w < 0: rel = -rel
		var a := rel.get_euler() * exp(-dt * 9.0); head_q = (q * Quaternion.from_euler(Vector3(clampf(a.x, -GIVE, GIVE), 0, clampf(a.z, -GIVE, GIVE)))).normalized()
	head_at = eye; return Transform3D(Basis(head_q), eye)

func _camera(dt: float) -> void:
	if hud.garage.visible: _showroom(dt); return
	cam.h_offset = 0.0
	var t := car.get_global_transform_interpolated(); var v := car.linear_velocity; var sp := v.length(); orbit_t -= dt
	if Input.get_connected_joypads().size() > 0: var s := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)); if s.length() > .2: orbit = Vector2(-s.x * 2.4, s.y * .6); orbit_t = .4
	if orbit_t < 0 and sp > 2: orbit = orbit.lerp(Vector2.ZERO, 1.0 - exp(-dt * 2.2))
	var tm := Time.get_ticks_msec() * .001; var sh := Vector3(sin(tm * 47), sin(tm * 59 + 1), sin(tm * 41 + 2)) * (jolt * .10 + minf(car.shake * .0011, .012)); cam.fov = lerpf(cam.fov, [60, 62, 72, 62, 34, 74][mode] + minf(sp * .42, 15) * (0.0 if mode == 4 else 1.0), 1.0 - exp(-dt * 3))
	match mode:
		0, 1:
			var h := atan2(v.x, v.z) if sp > 3.0 and car.speed > 0 else atan2(t.basis.z.x, t.basis.z.z); h = lerp_angle(atan2(t.basis.z.x, t.basis.z.z), h, .35); cam_yaw = lerp_angle(cam_yaw, h, 1.0 - exp(-dt * (3.2 + sp * .05))); var d := (6.4 if mode == 0 else 4.7) + minf(sp * .045, 1.3); var pit := .20 + orbit.y * .9; var y := cam_yaw + orbit.x
			var fo := t.origin + Vector3(0, 1.42, 0); var want := fo + Vector3(-sin(y) * cos(pit) * d, sin(pit) * d + .35, -cos(y) * cos(pit) * d)
			if cam_pos == Vector3.ZERO: cam_pos = want - fo
			cam_pos = cam_pos.lerp(want - fo, 1.0 - exp(-dt * 11)); var p := fo + cam_pos; var q := PhysicsRayQueryParameters3D.create(fo + Vector3(0, .5, 0), p); q.exclude = [car.get_rid()]; var hit := get_world_3d().direct_space_state.intersect_ray(q); if hit: p = hit.position + (fo - p).normalized() * .35
			p = world.clear_view(p, t.origin, .55, .4); cam.look_at_from_position(p + sh, fo + Vector3(sin(cam_yaw), .10, cos(cam_yaw)) * 1.5 * cos(orbit.x) + sh * .5)
		2:
			var hd: Vector2 = Vehicle.HOOD[car.look]; var b := t * Vector3(0, hd.x + .26 + car.spec.lift, hd.y); var h := _head(t, b, dt); b = h.origin; if not world.dry(b): b.y = maxf(b.y, world.sea_top(b.x, b.z) + .25)
			cam.look_at_from_position(b + sh * .2, b + h.basis * Vector3(sin(orbit.x), -.09 - orbit.y * .6, cos(orbit.x)), h.basis.y)
		3:
			var b := t * Vector3(1.75, .72, -1.9); var fo := t.origin + Vector3(0, 1.2, 0); var q := PhysicsRayQueryParameters3D.create(fo, b); q.exclude = [car.get_rid()]; var hit := get_world_3d().direct_space_state.intersect_ray(q); if hit: b = hit.position + (fo - b).normalized() * .3
			b = world.clear_view(b, t.origin, .3, .35); cam.look_at_from_position(b + sh, t * Vector3(.62, .75, 2.4))
		4:
			if cine == Vector3.ZERO or cine.distance_to(t.origin) > 62:
				var f := v.normalized() if sp > 2 else t.basis.z; cine = t.origin + f * 34 + f.cross(Vector3.UP).normalized() * randf_range(6, 11) * [-1, 1].pick_random(); cine.y = maxf(world.height(cine.x, cine.z), world.water(cine.x, cine.z)) + randf_range(1.0, 3.6)
				var w := world.way_at(t.origin) # on a crossing the camera waits beside the road ahead
				if w: var s := clampf(w.where(t.origin).x + 34.0 * signf(f.dot(w.dir(w.where(t.origin).x))), 10, w.length - 4); cine = w.frame(int(s / Passage.STEP)) * Vector3([-3.7, 3.7].pick_random(), randf_range(1.2, 3.0), 0)
			if not world.dry(cine): cine.y = maxf(cine.y, world.sea_top(cine.x, cine.z) + .4)
			cam.look_at_from_position(cine, t.origin + Vector3(0, 1.0, 0)); cam.fov = clampf(560.0 / maxf(cine.distance_to(t.origin), 8), 16, 58)
		5: var b := t * car.cockpit.eye; var h := _head(t, b, dt); cam.look_at_from_position(h.origin, h.origin + h.basis * Vector3(sin(orbit.x), -.12 - orbit.y * .6, cos(orbit.x)), h.basis.y)
