class_name Hud extends CanvasLayer
## Everything drawn over the picture: instruments, messages, the large map and the garage. Text is Uzbek here, see lang.gd.
signal pick_car(id: String)
signal set_season(i: int)
signal set_weather(i: int)
signal set_hour(h: float)
signal travel(id: String)
signal quality(i: int)
signal music(on: bool)
var game: Node
var info := Label.new()
var toast_l := Label.new()
var sub := Label.new()
var goal := Label.new()
var turn := Label.new()
var fps := Label.new()
var menu := PauseMenu.new()
var dials := Dials.new()
var map := Control.new()
var minimap := Control.new()     # round map in the corner, heading up
var mini_face := Control.new()
var hint := Label.new()
var news := Label.new()          # a new release, top right
var toast_t := 0.0
var root := Control.new()
var bold: Font
const ICELAND := {start = "Lager", gate = "Tosh darvoza", cape = "Shimoliy burun", beach = "Dengiz yoqasi", forest = "Janubiy o'rmon", southpeak = "Janub tepaligi", lakeside = "Ko'l bo'yi", falls = "Daryo darasi", waterfall = "Katta sharshara", glacier = "Muzlik", basalt = "Bazalt ustunlar", "pass" = "Qorli dovon", ridge = "Shamol tizmasi", northwood = "Shimol o'rmoni", ford = "Daryo kechuvi", delta = "Daryo etagi", snow = "Oq cho'qqi", lakenorth = "Ko'l shimoli", westmeadow = "G'arb yaylovi", fjordhead = "Fyord boshi", fjordmouth = "Fyord og'zi", surf = "To'lqinlar sohili", blacksand = "Qora qum", palmbay = "Palmazor qo'ltig'i", geyser = "Geyzerlar vodiysi", volcano = "Vulqon og'zi", icecave = "Muz g'ori", lavender = "Gullar dalasi", birch = "Oltin qayinzor", sky = "Osmon dovoni", iceroad = "Muzlik yo'li"}
const TROPICS := {start = "Lager", avenue = "Palma xiyoboni", lagoon = "Laguna", surf = "To'lqinlar sohili", terraces = "Sholi zinapoyalari", splitgate = "Bo'lingan darvoza", temple = "Ko'ldagi ibodatxona", falls = "O'rmon sharsharasi", jungle = "Jungli", streamhi = "Daryo-yo'l boshi", streamlo = "Daryo-yo'l etagi", saddle = "Osmon darvozasi", pali = "Shimoliy vodiy", northbeach = "Shimoliy plyaj", cliffroad = "Qoya ustidagi yo'l", cliffwest = "G'arbiy burun", westbay = "G'arbiy qo'ltiq", lavafield = "Lava dalasi", volcano = "Vulqon og'zi", blacksand = "Qora qum", banyan = "Banyan o'rmoni", southbeach = "Janubiy plyaj"}
const AMERICA := {start = "Lager", highway = "Cho'l yo'li", valleyend = "Monumentlar vodiysi", mittens = "Qo'lqop qoyalar", thumb = "Barmoq qoya", dunes = "Qum tepalari", horseshoe = "Taqa burilishi", lakeview = "Kanyon ko'li", canyon = "Qizil kanyon", arch = "Tosh kamar", rim = "Kanyon labi", plateau = "Baland yassi tog'", mesa = "G'arbiy yassi tog'", overlook = "Sharqiy manzara", passeast = "Dovon etagi", saddle = "Sekvoya dovoni", passwest = "O'rmon chekkasi", giants = "Gigantlar xiyoboni", grove = "Qadimiy sekvoyalar", creek = "Jimjit o'rmon", coastnorth = "Shimoliy qirg'oq", bigsur = "Okean ustidagi yo'l", coastsouth = "Janubiy qirg'oq", beach = "Oltin plyaj", wash = "Quruq soy", slickrock = "Silliq qoyalar"}
const ISLES := {start = "Lager", moher = "Moher qoyalari", light1 = "G'arbiy mayoq", light2 = "Shimoliy mayoq", light3 = "Janubiy mayoq", coastsouth = "Okean yo'li", coastnorth = "Shamol burni", passnorth = "Dovon shimoli", passglen = "Dovon janubi", saddle = "Bulutli dovon", glenmouth = "Vodiy og'zi", lochwest = "Ko'l boshi", castle = "Ko'ldagi qasr", locheast = "Ko'l etagi", glenend = "Tog' vodiysi", beach = "G'arbiy plyaj", southbeach = "Daryo quyilishi", eastbeach = "Sharqiy plyaj", northbeach = "Shimoliy plyaj", stones = "Qadimiy toshlar", village = "Qishloq", farm = "Ferma", bog = "Torf botqog'i", heath = "Yashil tepalar", ford = "Daryo kechuvi"}
static var NAMES: Dictionary:
	get: return {tropics = TROPICS, america = AMERICA, isles = ISLES}.get(World.place, ICELAND)
const SHORT := {world = "Islandiya va Alyaska", tropics = "Gavayi va Bali", america = "Amerika", isles = "Irlandiya va Shotlandiya"}
const MAPS := {world = "Islandiya va Alyaska", tropics = "Tropik orol: Gavayi va Bali", america = "Amerika: cho'l va sekvoyalar", isles = "Irlandiya va Shotlandiya"}

func _text(l: Label, size: int, c := Color.WHITE, w := 500) -> Label: return Look.text(l, size, c, "ui", w)

func _at(c: Control, preset: int, off: Rect2) -> void:
	root.add_child(c); c.set_anchors_preset(preset); c.offset_left = off.position.x; c.offset_top = off.position.y; c.offset_right = off.end.x; c.offset_bottom = off.end.y

func build() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # the menu and the map work while the world stands still
	root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root); bold = Look.font("ui", 600)
	dials.game = game; root.add_child(dials); dials.build()
	_at(_text(info, 19, Color(.95, .96, .94)), Control.PRESET_BOTTOM_LEFT, Rect2(296, -104, 800, 60))
	_at(minimap, Control.PRESET_BOTTOM_LEFT, Rect2(40, -276, 236, 236)); minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE; minimap.draw.connect(func() -> void: minimap.draw_circle(Vector2(118, 118), 118, Color(0, 0, 0, .30), true, -1, true); minimap.draw_circle(Vector2(118, 118), 115, Color("3a3d39"), true, -1, true); minimap.draw_arc(Vector2(118, 118), 113, PI * 1.05, PI * 1.7, 40, Color(1, 1, 1, .35), 2, true))
	var disc := Control.new(); disc.position = Vector2(8, 8); disc.size = Vector2(220, 220); disc.mouse_filter = Control.MOUSE_FILTER_IGNORE; disc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW; disc.draw.connect(func() -> void: disc.draw_circle(Vector2(110, 110), 110, Look.FACE, true, -1, true)); minimap.add_child(disc)
	mini_face.size = Vector2(220, 220); mini_face.mouse_filter = Control.MOUSE_FILTER_IGNORE; disc.add_child(mini_face); mini_face.draw.connect(_draw_mini)
	_at(_text(goal, 20, Color.WHITE, 600), Control.PRESET_CENTER_TOP, Rect2(204, 28, 560, 28)); _at(_text(turn, 18, Look.CREAM), Control.PRESET_CENTER_TOP, Rect2(204, 56, 560, 26))
	_at(Look.text(toast_l, 46, Look.CREAM, "sign", 700), Control.PRESET_CENTER_TOP, Rect2(-600, 150, 1200, 60)); toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(sub, 24), Control.PRESET_CENTER_TOP, Rect2(-600, 210, 1200, 30)); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(fps, 13, Color(1, 1, 1, .6)), Control.PRESET_TOP_LEFT, Rect2(16, 12, 300, 20)); fps.visible = false
	_at(_text(hint, 17, Color(1, 1, 1, .9)), Control.PRESET_CENTER_BOTTOM, Rect2(-800, -34, 1600, 24)); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.text = "W A S D: haydash     Bo'shliq: tormoz     C: kamera     M: xarita     R: yo'lga qaytish     Esc: menyu va barcha tugmalar"
	_at(_text(news, 18, Look.CREAM, 600), Control.PRESET_TOP_RIGHT, Rect2(-660, 24, 630, 28)); news.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; news.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	menu.hud = self; menu.game = game; root.add_child(menu); menu.build(); _map(); _garage()

const AGAIN := "Sayohatni boshidan boshlash"
func _btn(t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.pressed.connect(f); b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(0, 42); return b

## Starts the journey over. It clears every found place, so it asks once more.
func _again() -> Button:
	var b := Button.new(); b.text = AGAIN; b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(0, 42)
	b.pressed.connect(func() -> void:
		if b.text == AGAIN: b.text = "Hammasi 0 bo'ladi. Yana bosing"; return
		b.text = AGAIN; if menu.visible: toggle_menu()
		if map.visible: toggle_map()
		game.restart())
	b.mouse_exited.connect(func() -> void: b.text = AGAIN); b.visibility_changed.connect(func() -> void: b.text = AGAIN); return b

## The menu and the large map stop the world; the garage does not, the car turns on show there.
func _halt() -> void: get_tree().paused = menu.visible or map.visible; dials.visible = not (menu.visible or garage.visible); for c: Control in [minimap, info, goal, turn, hint, news]: c.visible = not menu.visible
func toggle_menu() -> void:
	if garage.visible: toggle_garage()
	map.visible = false
	if menu.visible: menu.visible = false
	else: menu.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu.visible else Input.MOUSE_MODE_CAPTURED; _halt()

## While the world stands still the game itself hears no keys, so the ones that end the pause are taken here.
func _unhandled_input(e: InputEvent) -> void:
	if not get_tree().paused: return
	if e.is_action_pressed("menu"):
		if map.visible: toggle_map()
		else: toggle_menu()
	elif e.is_action_pressed("map"): toggle_map()
	elif e.is_action_pressed("garage"): toggle_garage()
	elif e.is_action_pressed("update"): open_update()
	else: return
	get_viewport().set_input_as_handled()

const SIDE := 380.0          # the list of stops beside the map
var zoom := 1.0
var mid := Vector2.ZERO      # what the middle of the map shows, world metres
var press := Vector2.INF
var dragged := false
var garage := PanelContainer.new()
var car_name := Label.new()
var picks := {}              # list name -> its buttons
func _garage() -> void:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 9); var pad := MarginContainer.new(); for m in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + m, 0)
	pad.add_child(v); garage.add_child(pad); garage.theme = menu.theme; _at(garage, Control.PRESET_CENTER_RIGHT, Rect2(-600, -370, 560, 740)); garage.visible = false
	var top := HBoxContainer.new(); v.add_child(top); top.add_child(_btn("◀", func() -> void: _step(-1))); top.add_child(Look.text(car_name, 22, Look.CREAM, "sign", 600, false)); car_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; car_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; top.add_child(_btn("▶", func() -> void: _step(1)))
	for q: Array in [["color", "Rang", Vehicle.COLORS, 7], ["finish", "Qoplama", Vehicle.FINISH, 3], ["lift", "Ko'tarish: past joyga kamroq tegadi", Vehicle.LIFT, 3], ["ride", "Amortizator", Vehicle.RIDE, 3], ["tyre", "Shina: MT loy va qorda, Yo'l asfaltda yaxshi", Vehicle.TYRES, 3], ["power", "Dvigatel kuchi", Vehicle.POWER, 3]]:
		var h := Label.new(); h.text = q[1]; v.add_child(Look.text(h, 17, Look.CREAM, "ui", 600, false)); var g := GridContainer.new(); g.columns = q[3]; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); v.add_child(g); picks[q[0]] = []
		for i in q[2].size():
			var b := _btn(q[2][i][0], func() -> void: game.car.choose(q[0], i); _marks()); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(b); picks[q[0]].append(b)
			if q[0] == "color" and i > 0: # a swatch in the colour itself, brightened the way daylight does
				b.text = ""; b.tooltip_text = q[2][i][0]; for st in ["normal", "hover", "pressed"]: var x := StyleBoxFlat.new(); x.bg_color = (q[2][i][1] as Color).linear_to_srgb(); x.set_corner_radius_all(8); x.border_color = Color(1, 1, 1, .30); x.set_border_width_all(1); b.add_theme_stylebox_override(st, x)
			elif q[0] == "color": b.text = "Zavod"; b.add_theme_font_size_override("font_size", 13)
	v.add_child(_btn("Hammasini zavod holatiga qaytarish", func() -> void: game.car.tunes.erase(game.car.kind); _step(0))); v.add_child(_btn("Tayyor", func() -> void: toggle_garage(); game.save()))
func _step(d: int) -> void: var all := Vehicle.garage(); pick_car.emit(all[posmod(all.find(game.car.kind) + d, all.size())]); toast_t = 0; _marks()
func _marks() -> void:
	car_name.text = Vehicle.of(game.car.kind).title
	for k: String in picks:
		for i in picks[k].size():
			var b: Button = picks[k][i]; var on: bool = game.car.tune[k] == i
			if k == "color" and i > 0: b.text = "✓" if on else ""
			else: Look.mark(b, on)
func toggle_garage() -> void:
	garage.visible = not garage.visible; menu.visible = false; map.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if garage.visible else Input.MOUSE_MODE_CAPTURED
	_halt(); if garage.visible: _marks()

func _map() -> void:
	_at(map, Control.PRESET_FULL_RECT, Rect2()); map.visible = false; map.clip_contents = true; map.draw.connect(_draw_map); map.gui_input.connect(_map_input)
	var b := _again(); map.add_child(b); b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); b.offset_left = 24; b.offset_right = SIDE - 24; b.offset_top = -122; b.offset_bottom = -78; b.focus_mode = Control.FOCUS_NONE; b.theme = menu.theme

func _zoom(k: float, at: Vector2) -> void: var w := _pm(at); zoom = clampf(zoom * k, 1.0, 8.0); mid += w - _pm(at); _keep()
func _keep() -> void: var m := 2048.0 * (1.0 - 1.0 / zoom); mid = mid.clamp(Vector2(-m, -m), Vector2(m, m))

## Click: lead there. Double click on a found place: jump there. Drag: move. Wheel or pinch: zoom. Right click: back to the journey.
func _map_input(e: InputEvent) -> void:
	if e is InputEventMagnifyGesture: _zoom(e.factor, e.position)
	elif e is InputEventPanGesture: mid += e.delta * 14.0 / _scale(); _keep()
	elif e is InputEventMouseMotion and press != Vector2.INF:
		if dragged or e.position.distance_to(press) > 6.0: dragged = true; mid -= e.relative / _scale(); _keep()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: _zoom(1.15 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, e.position)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: game.nav.clear(); game._next()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: press = e.position; dragged = false; if e.double_click: _map_click(e.position, true)
		else: var was := press; press = Vector2.INF; if was != Vector2.INF and not dragged and map.visible: _map_click(e.position, false)

func _map_click(at: Vector2, twice: bool) -> void:
	for i in game.nav.tour.size(): # the list
		if Rect2(0, 92 + i * _row(), SIDE, _row()).has_point(at): _pick(game.nav.tour[i], twice); return
	if at.x < SIDE: return
	for k: String in NAMES: if (_mp(game.world.info.poi[k][0], game.world.info.poi[k][2]) - at).length() < 18: _pick(k, twice); return
	var q := _pm(at); if absf(q.x) < 2030 and absf(q.y) < 2030 and not twice: game.nav.set_goal(q, "", true, Vector2(game.car.global_position.x, game.car.global_position.z))
func _pick(k: String, twice: bool) -> void:
	if twice and game.found.has(k): travel.emit(k)
	else: game.guide(k)

func toggle_map() -> void:
	if garage.visible: toggle_garage()
	map.visible = not map.visible; menu.visible = false; press = Vector2.INF; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if map.visible else Input.MOUSE_MODE_CAPTURED
	_halt()
	if map.visible: zoom = 1.0; mid = Vector2.ZERO; game.nav.plan_tour(Vector2(game.car.global_position.x, game.car.global_position.z))
func _row() -> float: return clampf((map.size.y - 230.0) / maxf(game.nav.tour.size(), 1), 18.0, 34.0)
func _scale() -> float: return minf(map.size.y - 32.0, map.size.x - SIDE - 32.0) / 4096.0 * zoom
func _centre() -> Vector2: return Vector2(SIDE + (map.size.x - SIDE) * .5, map.size.y * .5)
func _mp(x: float, z: float) -> Vector2: return _centre() + (Vector2(x, z) - mid) * _scale()
func _pm(at: Vector2) -> Vector2: return (at - _centre()) / _scale() + mid
var map_tex: Texture2D
func _draw_map() -> void:
	if map_tex == null: map_tex = load(World.DIR + "map.jpg")
	var nv: Navigator = game.nav; var bg := Color("141b17"); var sign := Look.font("sign", 600); map.draw_rect(Rect2(Vector2.ZERO, map.size), bg); var line := func(l: PackedVector2Array, c: Color, w: float) -> void: if l.size() > 1: map.draw_polyline(l, Color(0, 0, 0, .5), w + 3.5, true); map.draw_polyline(l, c, w, true)
	map.draw_texture_rect(map_tex, Rect2(_mp(-2048, -2048), Vector2.ONE * 4096 * _scale()), false)
	for l in nv.legs: var o := PackedVector2Array(); for p in l: o.append(_mp(p.x, p.y)); line.call(o, Color(Look.GOLD, .85), 2.5)
	var ln := PackedVector2Array(); for i in range(nv.at, nv.route.size()): ln.append(_mp(nv.route[i].x, nv.route[i].y))
	line.call(ln, Look.ROUTE, 5.0)
	for w: Passage in game.world.ways:
		var l := PackedVector2Array(); for i in range(0, w.pts.size(), 8): l.append(_mp(w.pts[i].x, w.pts[i].z))
		line.call(l, Color.WHITE if w.bridge() else Color(.40, .85, .95), 4.0)
	if nv.goal != Vector2.INF: map.draw_circle(_mp(nv.goal.x, nv.goal.y), 17, Look.ROUTE, false, 3, true)
	var taken: Array[Rect2] = []; for k: String in nv.tour: taken.append(Rect2(_mp(game.world.info.poi[k][0], game.world.info.poi[k][2]) - Vector2(12, 12), Vector2(24, 24)))
	for i in nv.tour.size():
		var k: String = nv.tour[i]; var p := _mp(game.world.info.poi[k][0], game.world.info.poi[k][2]); var done := nv.seen.has(k); map.draw_circle(p, 12, Color("3f7350") if done else Look.GOLD, true, -1, true); map.draw_circle(p, 12, Color(0, 0, 0, .7), false, 1.5, true); _mid(p, "✓" if done else str(i + 1), 13, Color.WHITE if done else Color(.1, .08, .05))
		var nm := Lang.t(NAMES[k]); var w := bold.get_string_size(nm, 0, -1, 15).x; var r := Rect2(p + Vector2(17, -9), Vector2(w, 18)); var hits := func(q: Rect2) -> bool: return taken.any(func(o: Rect2) -> bool: return o.intersects(q))
		if hits.call(r) or r.end.x > map.size.x - 8: var l := Rect2(p + Vector2(-17 - w, -9), r.size); if not hits.call(l): r = l
		taken.append(r); map.draw_string_outline(bold, r.position + Vector2(0, 14), nm, 0, -1, 15, 6, Color(0, 0, 0, .75)); map.draw_string(bold, r.position + Vector2(0, 14), nm, 0, -1, 15, Color(1, 1, 1, .7) if done else Color.WHITE)
	for w: Passage in game.world.ways:
		var p := _mp(w.pts[-1].x, w.pts[-1].z); var nm := Lang.t(SHORT[w.to]); var ds := Lang.t("Ko'prik" if w.bridge() else "Shisha tunnel"); var wide := maxf(bold.get_string_size(nm, 0, -1, 15).x, bold.get_string_size(ds, 0, -1, 13).x) + 16; var r := Rect2(p + Vector2(-wide * .5, 8), Vector2(wide, 40)); r.position = r.position.clamp(Vector2(SIDE + 6, 6), map.size - r.size - Vector2(6, 6))
		map.draw_rect(r, Color("0c100d", .88)); map.draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), Color.WHITE if w.bridge() else Color(.40, .85, .95)); map.draw_string(bold, r.position + Vector2(8, 19), nm, 0, -1, 15, Color.WHITE); map.draw_string(bold, r.position + Vector2(8, 34), ds, 0, -1, 13, Color(1, 1, 1, .7))
	var c: Vehicle = game.car; var q := _mp(c.global_position.x, c.global_position.z); var d := Vector2(c.global_basis.z.x, c.global_basis.z.z).normalized(); var n := Vector2(-d.y, d.x)
	for g: Array in [[1.35, Color.WHITE], [1.0, Color(.95, .22, .10)]]: map.draw_colored_polygon(PackedVector2Array([q + d * 17 * g[0], q - d * 10 * g[0] + n * 10 * g[0], q - d * 5, q - d * 10 * g[0] - n * 10 * g[0]]), g[1])
	# north and a scale bar
	var u := 1000.0 * _scale(); var unit := 1.0; while u > 260.0: u *= .5; unit *= .5
	var e := map.size - Vector2(40, 40); map.draw_line(e - Vector2(u, 0), e, Color(0, 0, 0, .6), 8); map.draw_line(e - Vector2(u, 0), e, Look.CREAM, 4); map.draw_string_outline(bold, e - Vector2(u, 12), "%s %s" % [str(unit).trim_suffix(".0"), Lang.t("km")], HORIZONTAL_ALIGNMENT_CENTER, u, 16, 6, Color(0, 0, 0, .7)); map.draw_string(bold, e - Vector2(u, 12), "%s %s" % [str(unit).trim_suffix(".0"), Lang.t("km")], HORIZONTAL_ALIGNMENT_CENTER, u, 16, Look.CREAM)
	var r := Vector2(map.size.x - 74, 84); map.draw_circle(r, 46, Color(bg, .85), true, -1, true); map.draw_arc(r, 42, 0, TAU, 48, Color(Look.CREAM, .5), 1.5, true)
	for i in 4: var v := Vector2.UP.rotated(i * PI / 2); var s := Vector2(-v.y, v.x) * 7; map.draw_colored_polygon(PackedVector2Array([r + v * 38, r + s, r - s]), Look.NEEDLE if i == 0 else Color(Look.CREAM, .75))
	_mid(r - Vector2(0, 58), Lang.t("Shim"), 16, Look.CREAM)
	# the journey, in order
	map.draw_rect(Rect2(0, 0, SIDE, map.size.y), bg); map.draw_string(sign, Vector2(24, 48), Lang.t("Sayohat"), 0, -1, 32, Look.CREAM); var km := 0.0; for l in nv.legs: for i in l.size() - 1: km += l[i].distance_to(l[i + 1]) / 1000.0
	map.draw_string(bold, Vector2(24, 72), Lang.t("%d / %d joy, yana %.0f km") % [nv.seen.size(), nv.tour.size(), km], 0, -1, 16, Color(1, 1, 1, .75)); var h := _row(); var now := nv.next_stop()
	for i in nv.tour.size():
		var k: String = nv.tour[i]; var y := 92 + i * h; var done := nv.seen.has(k)
		if k == nv.place: map.draw_rect(Rect2(12, y, SIDE - 24, h - 1), Color(Look.ROUTE, .28))
		map.draw_string(bold, Vector2(24, y + h * .5 + 6), "✓" if done else str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 15, Look.DONE if done else Look.GOLD); map.draw_string(bold, Vector2(64, y + h * .5 + 6), Lang.t(NAMES[k]), 0, -1, 16, Color(1, 1, 1, .5) if done else Color.WHITE)
		if k == now: map.draw_string(bold, Vector2(24, y + h * .5 + 6), Lang.t("keyingi"), HORIZONTAL_ALIGNMENT_RIGHT, SIDE - 60, 14, Look.GOLD)
	var tip := ["Bosing: yo'l ko'rsatadi. Ikki marta: ko'chadi", "Suring, g'ildirak: kattalashtirish. O'ng tugma: sayohatga"]
	for i in 2: map.draw_string(bold, Vector2(24, map.size.y - 48 + i * 22), Lang.t(tip[i]), 0, SIDE - 36, 12, Color(1, 1, 1, .7))
func _mid(p: Vector2, t: String, s: int, c: Color) -> void: map.draw_string(bold, p + Vector2(-bold.get_string_size(t, 0, -1, s).x * .5, s * .36), t, 0, -1, s, c)

## 440 m of map around the car, turned so that the way ahead is up.
func _draw_mini() -> void:
	if map_tex == null: map_tex = load(World.DIR + "map.jpg")
	var c: Vehicle = game.car; var o := Vector2(c.global_position.x, c.global_position.z); var f := Vector2(c.global_basis.z.x, c.global_basis.z.z); var rot := -PI / 2 - f.angle(); var k := .5; var mid := Vector2(110, 130)
	mini_face.draw_set_transform_matrix(Transform2D(rot, Vector2(k, k), 0, mid) * Transform2D(0, -o)); mini_face.draw_texture_rect(map_tex, Rect2(-2048, -2048, 4096, 4096), false, Color(1.15, 1.15, 1.15))
	var nv: Navigator = game.nav; var ln := PackedVector2Array(); for i in range(nv.at, clampi(nv.at + 90, 0, nv.route.size())): ln.append(nv.route[i])
	for w: Passage in game.world.ways:
		var l := PackedVector2Array(); for i in range(0, w.pts.size(), 8): l.append(Vector2(w.pts[i].x, w.pts[i].z))
		mini_face.draw_polyline(l, Color.WHITE if w.bridge() else Color(.40, .85, .95), 9)
	if ln.size() > 0: ln.insert(0, o); mini_face.draw_polyline(ln, Color(0, 0, 0, .6), 15); mini_face.draw_polyline(ln, Look.ROUTE, 9)
	mini_face.draw_set_transform_matrix(Transform2D.IDENTITY); var at := func(p: Vector2) -> Vector2: var v := (p - o).rotated(rot) * k; var lim := (mid + v - Vector2(110, 110)); return Vector2(110, 110) + lim.limit_length(98)
	for n: String in NAMES: var q := Vector2(game.world.info.poi[n][0], game.world.info.poi[n][2]); if q.distance_to(o) < 260: mini_face.draw_circle(at.call(q), 5, Look.GOLD if game.found.has(n) else Color(1, 1, 1, .8), true, -1, true)
	if nv.goal != Vector2.INF: var q: Vector2 = at.call(nv.goal); mini_face.draw_circle(q, 7, Look.ROUTE, true, -1, true); mini_face.draw_circle(q, 3, Color.WHITE, true, -1, true)
	mini_face.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -12), mid + Vector2(8, 9), mid + Vector2(0, 4), mid + Vector2(-8, 9)]), Color(.98, .28, .14))

## A line in the corner while there is something to update; the first time it is also said aloud.
func _news() -> void:
	var u := Update.one; if u == null or u.state == Update.NONE: news.text = ""; return
	news.text = Lang.t({Update.LOADING: "Yangi versiya yuklanmoqda: %s", Update.CHECKING: "Fayl tekshirilmoqda: %s", Update.READY: "Yangi versiya %s tayyor.  U: yangilash", Update.FAILED: "Versiya %s yuklanmadi.  U: qayta urinish"}.get(u.state, "Yangi versiya chiqdi: %s.  U: yangilash")) % ("%d%%" % int(u.share * 100) if u.state in [Update.LOADING, Update.CHECKING] else u.version)
	var now := u.version + str(u.state); if u.told == now or toast_t > 0 or menu.visible: return
	if u.state == Update.FOUND: toast(Lang.t("Yangi versiya chiqdi: %s") % u.version, "U: yangilash")
	elif u.state == Update.READY: toast("Yangi versiya tayyor", "U: yangilash")
	u.told = now
func open_update() -> void:
	if Update.one == null or Update.one.state == Update.NONE: toast("Yangi versiya yo'q", Lang.t("Sizda: %s") % Update.current()); return
	if not menu.visible: toggle_menu()
	menu.show_page("Yangilash")

func toast(t: String, s: String) -> void: toast_l.text = t; sub.text = s; toast_t = 5.0

func _process(dt: float) -> void:
	toast_t = maxf(toast_t - dt, 0); var a := clampf(toast_t, 0, 1) * float(not menu.visible and not garage.visible); toast_l.modulate.a = a; sub.modulate.a = a; var c: Vehicle = game.car
	info.text = "%s     %s\n%s %d %s     %s %d°" % [game.weather.time_text(), game.weather.about(), Lang.t("Balandlik"), int(c.global_position.y), Lang.t("m"), Lang.t("Qiyalik"), int(rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1))))]
	var nv: Navigator = game.nav; var m := Lang.t("m"); turn.text = ""
	if nv.goal != Vector2.INF:
		goal.text = "%s     %s" % [Lang.t(NAMES.get(nv.place, "Belgilangan joy")), "%.1f %s" % [nv.left / 1000.0, Lang.t("km")] if nv.left > 950 else "%d %s" % [int(nv.left / 10) * 10, m]]
		turn.text = "↑ " + Lang.t("to'g'ri") if nv.turn == 0 else "%s %d %s" % ["← " + Lang.t("chapga") if nv.turn < 0 else "→ " + Lang.t("o'ngga"), int(nv.turn_in / 10) * 10, m]
	else: goal.text = "Sayohat yakunlandi. M: yangi sayohat" if game.target == "" else ""
	_news(); fps.text = "%d FPS" % Engine.get_frames_per_second(); mini_face.queue_redraw(); if map.visible: map.queue_redraw()
	hint.modulate.a = move_toward(hint.modulate.a, 0.0 if game.played > 14.0 else 1.0, dt)
