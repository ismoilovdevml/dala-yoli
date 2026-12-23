class_name Hud extends CanvasLayer
## Driving HUD, map, garage menu. Text is Uzbek; keys are listed in the help panel.
signal pick_car(id: String)
signal set_season(i: int)
signal set_weather(i: int)
signal set_hour(h: float)
signal travel(id: String)
signal quality(i: int)
signal music(on: bool)
var game: Node
var speed := Label.new()
var gear := Label.new()
var info := Label.new()
var toast_l := Label.new()
var sub := Label.new()
var goal := Label.new()
var fps := Label.new()
var menu := PanelContainer.new()
var map := Control.new()
var compass := Control.new()
var tacho := Control.new()
var minimap := Control.new()     # round map in the corner, heading up
var mini_face := Control.new()
var hint := Label.new()
var toast_t := 0.0
var root := Control.new()
var bold: SystemFont
var SYMBOLS: Array[Font] = [load("res://assets/fonts/symbols.ttf")] # arrows and marks that a browser has no font for
var hour_s: HSlider
const ICELAND := {start = "Lager", gate = "Tosh darvoza", cape = "Shimoliy burun", beach = "Dengiz yoqasi", forest = "Janubiy o'rmon", southpeak = "Janub tepaligi", lakeside = "Ko'l bo'yi", falls = "Daryo darasi", waterfall = "Katta sharshara", glacier = "Muzlik", basalt = "Bazalt ustunlar", "pass" = "Qorli dovon", ridge = "Shamol tizmasi", northwood = "Shimol o'rmoni", ford = "Daryo kechuvi", delta = "Daryo etagi", snow = "Oq cho'qqi", lakenorth = "Ko'l shimoli", westmeadow = "G'arb yaylovi", fjordhead = "Fyord boshi", fjordmouth = "Fyord og'zi", surf = "To'lqinlar sohili", blacksand = "Qora qum", palmbay = "Palmazor qo'ltig'i", geyser = "Geyzerlar vodiysi", volcano = "Vulqon og'zi", icecave = "Muz g'ori", lavender = "Gullar dalasi", birch = "Oltin qayinzor", sky = "Osmon dovoni", iceroad = "Muzlik yo'li"}
const TROPICS := {start = "Lager", avenue = "Palma xiyoboni", lagoon = "Laguna", surf = "To'lqinlar sohili", terraces = "Sholi zinapoyalari", splitgate = "Bo'lingan darvoza", temple = "Ko'ldagi ibodatxona", falls = "O'rmon sharsharasi", jungle = "Jungli", streamhi = "Daryo-yo'l boshi", streamlo = "Daryo-yo'l etagi", saddle = "Osmon darvozasi", pali = "Shimoliy vodiy", northbeach = "Shimoliy plyaj", cliffroad = "Qoya ustidagi yo'l", cliffwest = "G'arbiy burun", westbay = "G'arbiy qo'ltiq", lavafield = "Lava dalasi", volcano = "Vulqon og'zi", blacksand = "Qora qum", banyan = "Banyan o'rmoni", southbeach = "Janubiy plyaj"}
static var NAMES: Dictionary:
	get: return TROPICS if World.tropic else ICELAND
const MAPS := {world = "Islandiya va Alyaska", tropics = "Tropik orol: Gavayi va Bali"}

func _text(l: Label, size: int, c := Color.WHITE, w := 500) -> Label:
	var f := SystemFont.new(); f.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "Segoe UI", "sans-serif"]); f.font_weight = w; f.fallbacks = SYMBOLS; var s := LabelSettings.new(); s.font = f; s.font_size = size; s.font_color = c; s.shadow_color = Color(0, 0, 0, .7); s.shadow_size = 7; s.shadow_offset = Vector2(0, 1); l.label_settings = s; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l

func _at(c: Control, preset: int, off: Rect2) -> void:
	root.add_child(c); c.set_anchors_preset(preset); c.offset_left = off.position.x; c.offset_top = off.position.y; c.offset_right = off.end.x; c.offset_bottom = off.end.y

func build() -> void:
	root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(root); bold = SystemFont.new(); bold.font_names = PackedStringArray(["Avenir Next", "Helvetica Neue", "sans-serif"]); bold.font_weight = 600; bold.fallbacks = SYMBOLS
	_at(tacho, Control.PRESET_BOTTOM_RIGHT, Rect2(-250, -250, 210, 210)); tacho.mouse_filter = Control.MOUSE_FILTER_IGNORE; tacho.draw.connect(_draw_tacho)
	_at(_text(speed, 58, Color.WHITE, 600), Control.PRESET_BOTTOM_RIGHT, Rect2(-250, -188, 210, 70)); speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(gear, 20, Color(1, .78, .42), 600), Control.PRESET_BOTTOM_RIGHT, Rect2(-250, -120, 210, 24)); gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(info, 20, Color(.93, .95, .96)), Control.PRESET_BOTTOM_LEFT, Rect2(290, -124, 800, 64))
	_at(minimap, Control.PRESET_BOTTOM_LEFT, Rect2(40, -260, 220, 220)); minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE; minimap.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW; minimap.draw.connect(func() -> void: minimap.draw_circle(Vector2(110, 110), 110, Color(.05, .06, .07, 1), true, -1, true))
	mini_face.size = Vector2(220, 220); mini_face.mouse_filter = Control.MOUSE_FILTER_IGNORE; minimap.add_child(mini_face); mini_face.draw.connect(_draw_mini)
	_at(compass, Control.PRESET_CENTER_TOP, Rect2(-260, 22, 520, 46)); compass.mouse_filter = Control.MOUSE_FILTER_IGNORE; compass.draw.connect(_draw_compass)
	_at(_text(goal, 20, Color(1, .86, .6)), Control.PRESET_CENTER_TOP, Rect2(-300, 72, 600, 24)); goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(toast_l, 44, Color.WHITE, 600), Control.PRESET_CENTER_TOP, Rect2(-600, 150, 1200, 60)); toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(sub, 24, Color(1, .88, .68)), Control.PRESET_CENTER_TOP, Rect2(-600, 208, 1200, 30)); sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_at(_text(fps, 13, Color(1, 1, 1, .6)), Control.PRESET_TOP_LEFT, Rect2(16, 12, 300, 20)); fps.visible = false
	_at(_text(hint, 17, Color(1, 1, 1, .85)), Control.PRESET_CENTER_BOTTOM, Rect2(-800, -34, 1600, 24)); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.text = "W A S D — haydash    Bo'shliq — tormoz    X — ruchnoy    Z — dvigatel    C — kamera    R — yo'lga qaytish    M — xarita    N — garaj    Esc — menyu va barcha tugmalar"
	_menu(); _help(); _map(); _garage()

const AGAIN := "Sayohatni boshidan boshlash"
func _btn(t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.pressed.connect(f); b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(0, 36); return b

const AUTO := ["O'zi yursin: yo'q", "O'zi yursin: ha"] # day, night, weather and seasons change by themselves
## Starts the journey over. It clears every found place, so it asks once more.
func _again() -> Button:
	var b := Button.new(); b.text = AGAIN; b.focus_mode = Control.FOCUS_ALL; b.custom_minimum_size = Vector2(0, 36)
	b.pressed.connect(func() -> void:
		if b.text == AGAIN: b.text = "Hammasi 0 bo'ladi. Yana bosing"; return
		b.text = AGAIN; if menu.visible: toggle_menu()
		if map.visible: toggle_map()
		game.restart())
	b.mouse_exited.connect(func() -> void: b.text = AGAIN); b.visibility_changed.connect(func() -> void: b.text = AGAIN); return b

func _menu() -> void:
	var th := Theme.new(); th.default_font = bold; th.default_font_size = 15; var mk := func(c: Color, r := 8, b := Color.TRANSPARENT) -> StyleBoxFlat: var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 6; s.content_margin_bottom = 6; s.border_color = b; s.set_border_width_all(1 if b.a > 0 else 0); return s
	th.set_stylebox("normal", "Button", mk.call(Color(1, 1, 1, .07))); th.set_stylebox("hover", "Button", mk.call(Color(1, .72, .35, .28))); th.set_stylebox("pressed", "Button", mk.call(Color(1, .72, .35, .5))); th.set_stylebox("focus", "Button", mk.call(Color(1, 1, 1, .0), 8, Color(1, .78, .42, .9))); th.set_stylebox("panel", "PanelContainer", mk.call(Color(.05, .065, .075, .92), 16)); menu.theme = th
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); var pad := MarginContainer.new(); for m in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + m, 18)
	pad.add_child(v); menu.add_child(pad); _at(menu, Control.PRESET_CENTER, Rect2(-745, -343, 950, 686)); menu.visible = false
	var sec := func(t: String, cols: int, items: Array) -> void:
		v.add_child(_text(Label.new(), 14, Color(1, .8, .5), 600)); (v.get_child(-1) as Label).text = t; var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); v.add_child(g)
		for b: Button in items: b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(b)
	var a := []; for k: String in Vehicle.SPECS: a.append(_btn(Vehicle.SPECS[k].title, func() -> void: pick_car.emit(k)))
	sec.call("Mashina", 4, a); a = []; for k: String in MAPS: a.append(_btn(("✓ " if World.place == k else "") + MAPS[k], func() -> void: if World.place != k: game.move_to(k)))
	sec.call("Xarita", 2, a); a = []; if not World.tropic: for i in 4: a.append(_btn(Weather.SEASONS[i], func() -> void: set_season.emit(i)))
	if a.size() > 0: sec.call("Fasl", 4, a)
	a = []; for i in 7 if World.tropic else 8: a.append(_btn(Weather.KINDS[i] if i != 2 or World.tropic else "Yomg'ir / qor", func() -> void: set_weather.emit(i)))
	sec.call("Ob-havo", 8, a); a = []; for q in [["Quyosh chiqishi", 6.25], ["Ertalab", 8.5], ["Tush", 12.5], ["Quyosh botishi", 17.55], ["Tun", 22.0]]: a.append(_btn(q[0], func() -> void: set_hour.emit(q[1])))
	var fl := _btn("", func() -> void: game.weather.flow = not game.weather.flow; game.weather.next_t = 45.0); a.append(fl); menu.visibility_changed.connect(func() -> void: fl.text = AUTO[int(game.weather.flow)]); fl.pressed.connect(func() -> void: fl.text = AUTO[int(game.weather.flow)])
	sec.call("Vaqt", 6, a); a = []; for i in 3: a.append(_btn(["Tez", "Muvozanat", "Eng chiroyli"][i], func() -> void: quality.emit(i)))
	a.append(_btn("Musiqa: yoq/o'chir", func() -> void: music.emit(true))); sec.call("Grafika va ovoz", 4, a)
	a = [_btn("Davom etish", func() -> void: toggle_menu()), _btn("Garaj: rang va tyuning", func() -> void: toggle_garage()), _again(), _btn("O'yindan chiqish", func() -> void: game.quit_game())]; sec.call("", 4, a)

## Every key, what it does and when it helps. Shown beside the menu.
const HELP := [
	["Haydash", [["W  S", "Gaz  /  tormoz, orqaga yurish"], ["A  D", "Rul"], ["Bo'shliq", "Qo'l tormozi, bosib turganda"], ["X", "Ruchnoyni qotirish / tushirish"], ["Z", "Dvigatelni o'chirish / yoqish"], ["R", "Yo'lga qaytish: ag'darilsa yoki adashsangiz"]]],
	["Qiyin joylarda", [["Q", "4L, sekin va kuchli: tik qiyalik, tosh, chuqur loy"], ["G", "2H / 4H: ikki yoki to'rt g'ildirak tortadi"], ["E", "Blokirovka: g'ildirak joyida aylansa"], ["P", "Shina bosimi: qum, qor, loy uchun (to'xtab)"], ["F", "Lebyodka: tiqilib qolsangiz tortib chiqaradi"], ["V", "Loy bosgan oynani yuvish"]]],
	["Ko'rinish", [["C", "Kamera: orqa, yaqin, kapot, g'ildirak, kino, salon"], ["Sichqon", "Atrofga qarash"], ["L", "Chiroqlar"], ["T", "Bosib turing: vaqt tez o'tadi"], ["H", "Ekrandagi yozuvlarni yashirish"], ["F12", "Suratga olish"], ["F3", "Kadr tezligi"]]],
	["Xarita", [["M", "Katta xarita va sayohat rejasi. Bir bosish: yo'l chizadi. Topilgan joyga ikki bosish: ko'chiradi"], ["N", "Garaj: mashina, rang, tyuning"], ["Esc", "Menyu: mashina, fasl, ob-havo, vaqt"]]]]
var keys := PanelContainer.new()
func _help() -> void:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 5); var pad := MarginContainer.new(); for m in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + m, 12)
	pad.add_child(v); keys.add_child(pad); keys.theme = menu.theme; _at(keys, Control.PRESET_CENTER, Rect2(221, -343, 524, 686)); keys.visible = false; menu.visibility_changed.connect(func() -> void: keys.visible = menu.visible)
	var cap := StyleBoxFlat.new(); cap.bg_color = Color(1, 1, 1, .13); cap.set_corner_radius_all(5); cap.border_color = Color(1, 1, 1, .30); cap.border_width_bottom = 2; cap.content_margin_left = 6; cap.content_margin_right = 6; cap.content_margin_top = 1; cap.content_margin_bottom = 2
	for g: Array in HELP:
		var h := Label.new(); h.text = g[0]; v.add_child(_text(h, 14, Color(1, .8, .5), 600))
		for k: Array in g[1]:
			var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); v.add_child(row); var c := Label.new(); row.add_child(_text(c, 14, Color.WHITE, 600)); c.text = k[0]; c.custom_minimum_size.x = 74; c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; c.add_theme_stylebox_override("normal", cap)
			var d := Label.new(); row.add_child(_text(d, 15, Color(.90, .92, .94))); d.text = k[1]; d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func toggle_menu() -> void:
	if garage.visible: toggle_garage()
	menu.visible = not menu.visible; map.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu.visible else Input.MOUSE_MODE_CAPTURED
	if menu.visible: (menu.find_children("*", "Button", true, false)[0] as Button).grab_focus()

const SIDE := 380.0          # the list of stops beside the map
var zoom := 1.0
var mid := Vector2.ZERO      # what the middle of the map shows, world metres
var press := Vector2.INF
var dragged := false
var garage := PanelContainer.new()
var car_name := Label.new()
var picks := {}              # list name -> its buttons
func _garage() -> void:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 9); var pad := MarginContainer.new(); for m in ["left", "right", "top", "bottom"]: pad.add_theme_constant_override("margin_" + m, 16)
	pad.add_child(v); garage.add_child(pad); garage.theme = menu.theme; _at(garage, Control.PRESET_CENTER_RIGHT, Rect2(-540, -335, 500, 670)); garage.visible = false
	var top := HBoxContainer.new(); v.add_child(top); top.add_child(_btn("◀", func() -> void: _step(-1))); top.add_child(_text(car_name, 20, Color.WHITE, 600)); car_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL; car_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; top.add_child(_btn("▶", func() -> void: _step(1)))
	for q: Array in [["color", "Rang", Vehicle.COLORS, 7], ["finish", "Qoplama", Vehicle.FINISH, 3], ["lift", "Ko'tarish: past joyga kamroq tegadi", Vehicle.LIFT, 3], ["ride", "Amortizator", Vehicle.RIDE, 3], ["tyre", "Shina: MT loy va qorda, Yo'l asfaltda yaxshi", Vehicle.TYRES, 3], ["power", "Dvigatel kuchi", Vehicle.POWER, 3]]:
		var h := Label.new(); h.text = q[1]; v.add_child(_text(h, 14, Color(1, .8, .5), 600)); var g := GridContainer.new(); g.columns = q[3]; g.add_theme_constant_override("h_separation", 8); g.add_theme_constant_override("v_separation", 8); v.add_child(g); picks[q[0]] = []
		for i in q[2].size():
			var b := _btn(q[2][i][0], func() -> void: game.car.choose(q[0], i); _marks()); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; g.add_child(b); picks[q[0]].append(b)
			if q[0] == "color" and i > 0: # a swatch in the colour itself, brightened the way daylight does
				b.text = ""; b.tooltip_text = q[2][i][0]; for st in ["normal", "hover", "pressed"]: var x := StyleBoxFlat.new(); x.bg_color = (q[2][i][1] as Color).linear_to_srgb(); x.set_corner_radius_all(8); x.border_color = Color(1, 1, 1, .30); x.set_border_width_all(1); b.add_theme_stylebox_override(st, x)
			elif q[0] == "color": b.text = "Zavod"; b.add_theme_font_size_override("font_size", 12)
	v.add_child(_btn("Hammasini zavod holatiga qaytarish", func() -> void: game.car.tunes.erase(game.car.kind); _step(0))); v.add_child(_btn("Tayyor", func() -> void: toggle_garage(); game.save()))
func _step(d: int) -> void: var all := Vehicle.SPECS.keys(); pick_car.emit(all[posmod(all.find(game.car.kind) + d, all.size())]); toast_t = 0; _marks()
func _marks() -> void:
	car_name.text = Vehicle.SPECS[game.car.kind].title
	for k: String in picks: for i in picks[k].size(): var b: Button = picks[k][i]; b.modulate = Color.WHITE if game.car.tune[k] == i else Color(1, 1, 1, .62); b.text = ("✓" if game.car.tune[k] == i else "") if k == "color" and i > 0 else b.text.trim_prefix("✓ ") if game.car.tune[k] != i else "✓ " + b.text.trim_prefix("✓ ")
func toggle_garage() -> void:
	garage.visible = not garage.visible; menu.visible = false; map.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if garage.visible else Input.MOUSE_MODE_CAPTURED
	for c: Control in [tacho, speed, gear]: c.visible = not garage.visible
	if garage.visible: _marks()

func _map() -> void:
	_at(map, Control.PRESET_FULL_RECT, Rect2()); map.visible = false; map.clip_contents = true; map.draw.connect(_draw_map); map.gui_input.connect(_map_input)
	var b := _again(); map.add_child(b); b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); b.offset_left = 24; b.offset_right = SIDE - 24; b.offset_top = -118; b.offset_bottom = -78; b.focus_mode = Control.FOCUS_NONE; b.add_theme_font_override("font", bold)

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
	if map.visible: zoom = 1.0; mid = Vector2.ZERO; game.nav.plan_tour(Vector2(game.car.global_position.x, game.car.global_position.z))
func _row() -> float: return clampf((map.size.y - 230.0) / maxf(game.nav.tour.size(), 1), 18.0, 34.0)
func _scale() -> float: return minf(map.size.y - 32.0, map.size.x - SIDE - 32.0) / 4096.0 * zoom
func _centre() -> Vector2: return Vector2(SIDE + (map.size.x - SIDE) * .5, map.size.y * .5)
func _mp(x: float, z: float) -> Vector2: return _centre() + (Vector2(x, z) - mid) * _scale()
func _pm(at: Vector2) -> Vector2: return (at - _centre()) / _scale() + mid
var map_tex: Texture2D
func _draw_map() -> void:
	if map_tex == null: map_tex = load(World.DIR + "map.jpg")
	var nv: Navigator = game.nav; var bg := Color(.05, .06, .07); map.draw_rect(Rect2(Vector2.ZERO, map.size), bg); var line := func(l: PackedVector2Array, c: Color, w: float) -> void: if l.size() > 1: map.draw_polyline(l, Color(0, 0, 0, .5), w + 3.5, true); map.draw_polyline(l, c, w, true)
	map.draw_texture_rect(map_tex, Rect2(_mp(-2048, -2048), Vector2.ONE * 4096 * _scale()), false)
	for l in nv.legs: var o := PackedVector2Array(); for p in l: o.append(_mp(p.x, p.y)); line.call(o, Color(1, .78, .42, .85), 2.5)
	var ln := PackedVector2Array(); for i in range(nv.at, nv.route.size()): ln.append(_mp(nv.route[i].x, nv.route[i].y))
	line.call(ln, Color(.25, .70, 1.0), 5.0)
	if nv.goal != Vector2.INF: map.draw_circle(_mp(nv.goal.x, nv.goal.y), 17, Color(.25, .70, 1.0), false, 3, true)
	for i in nv.tour.size():
		var k: String = nv.tour[i]; var p := _mp(game.world.info.poi[k][0], game.world.info.poi[k][2]); var done := nv.seen.has(k); map.draw_circle(p, 12, Color(.20, .45, .28) if done else Color(1, .78, .4), true, -1, true); map.draw_circle(p, 12, Color(0, 0, 0, .7), false, 1.5, true); _mid(p, "✓" if done else str(i + 1), 13, Color.WHITE if done else Color(.1, .08, .05))
		map.draw_string_outline(bold, p + Vector2(17, 5), NAMES[k], 0, -1, 15, 6, Color(0, 0, 0, .75)); map.draw_string(bold, p + Vector2(17, 5), NAMES[k], 0, -1, 15, Color(1, 1, 1, .7) if done else Color.WHITE)
	var c: Vehicle = game.car; var q := _mp(c.global_position.x, c.global_position.z); var d := Vector2(c.global_basis.z.x, c.global_basis.z.z).normalized(); var n := Vector2(-d.y, d.x)
	for g: Array in [[1.35, Color.WHITE], [1.0, Color(.95, .22, .10)]]: map.draw_colored_polygon(PackedVector2Array([q + d * 17 * g[0], q - d * 10 * g[0] + n * 10 * g[0], q - d * 5, q - d * 10 * g[0] - n * 10 * g[0]]), g[1])
	# the journey, in order
	map.draw_rect(Rect2(0, 0, SIDE, map.size.y), bg); map.draw_string(bold, Vector2(24, 44), "Sayohat", 0, -1, 28); var km := 0.0; for l in nv.legs: for i in l.size() - 1: km += l[i].distance_to(l[i + 1]) / 1000.0
	map.draw_string(bold, Vector2(24, 72), "%d / %d joy     yana %.0f km" % [nv.seen.size(), nv.tour.size(), km], 0, -1, 16, Color(1, .86, .6)); var h := _row(); var now := nv.next_stop()
	for i in nv.tour.size():
		var k: String = nv.tour[i]; var y := 92 + i * h; var done := nv.seen.has(k)
		if k == nv.place: map.draw_rect(Rect2(12, y, SIDE - 24, h - 1), Color(.25, .70, 1.0, .30))
		map.draw_string(bold, Vector2(24, y + h * .5 + 6), "✓" if done else str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 28, 15, Color(.55, .85, .6) if done else Color(1, .78, .4)); map.draw_string(bold, Vector2(64, y + h * .5 + 6), NAMES[k], 0, -1, 16, Color(1, 1, 1, .5) if done else Color.WHITE)
		if k == now: map.draw_string(bold, Vector2(24, y + h * .5 + 6), "keyingi", HORIZONTAL_ALIGNMENT_RIGHT, SIDE - 60, 14, Color(1, .78, .4))
	var tip := ["Bosing: yo'l ko'rsatadi. Ikki marta: ko'chadi", "Suring, g'ildirak: kattalashtirish. O'ng tugma: sayohatga"]
	for i in 2: map.draw_string(bold, Vector2(24, map.size.y - 48 + i * 22), tip[i], 0, -1, 12, Color(1, 1, 1, .7))
func _mid(p: Vector2, t: String, s: int, c: Color) -> void: map.draw_string(bold, p + Vector2(-bold.get_string_size(t, 0, -1, s).x * .5, s * .36), t, 0, -1, s, c)

## 440 m of map around the car, turned so that the way ahead is up.
func _draw_mini() -> void:
	if map_tex == null: map_tex = load(World.DIR + "map.jpg")
	var c: Vehicle = game.car; var o := Vector2(c.global_position.x, c.global_position.z); var f := Vector2(c.global_basis.z.x, c.global_basis.z.z); var rot := -PI / 2 - f.angle(); var k := .5; var mid := Vector2(110, 130)
	mini_face.draw_set_transform_matrix(Transform2D(rot, Vector2(k, k), 0, mid) * Transform2D(0, -o)); mini_face.draw_texture_rect(map_tex, Rect2(-2048, -2048, 4096, 4096), false, Color(1.15, 1.15, 1.15))
	var nv: Navigator = game.nav; var ln := PackedVector2Array(); for i in range(nv.at, clampi(nv.at + 90, 0, nv.route.size())): ln.append(nv.route[i])
	if ln.size() > 0: ln.insert(0, o); mini_face.draw_polyline(ln, Color(0, 0, 0, .6), 15); mini_face.draw_polyline(ln, Color(.25, .70, 1.0), 9)
	mini_face.draw_set_transform_matrix(Transform2D.IDENTITY); var at := func(p: Vector2) -> Vector2: var v := (p - o).rotated(rot) * k; var lim := (mid + v - Vector2(110, 110)); return Vector2(110, 110) + lim.limit_length(98)
	for n: String in NAMES: var q := Vector2(game.world.info.poi[n][0], game.world.info.poi[n][2]); if q.distance_to(o) < 260: mini_face.draw_circle(at.call(q), 5, Color(1, .78, .4) if game.found.has(n) else Color(1, 1, 1, .8), true, -1, true)
	if nv.goal != Vector2.INF: var q: Vector2 = at.call(nv.goal); mini_face.draw_circle(q, 7, Color(.25, .70, 1.0), true, -1, true); mini_face.draw_circle(q, 3, Color.WHITE, true, -1, true)
	mini_face.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -12), mid + Vector2(8, 9), mid + Vector2(0, 4), mid + Vector2(-8, 9)]), Color(.98, .28, .14)); mini_face.draw_arc(Vector2(110, 110), 108, 0, TAU, 72, Color(1, 1, 1, .55), 3, true)

func _draw_tacho() -> void:
	var c := Vector2(105, 105); var a0 := PI * .78; var a1 := PI * 2.22; var r: float = clampf(game.car.engine * 9.549 / (game.car.motor.red * 1.11), 0, 1); tacho.draw_arc(c, 92, a0, a1, 64, Color(0, 0, 0, .35), 9, true); tacho.draw_arc(c, 92, a0, a1, 64, Color(1, 1, 1, .22), 4, true); tacho.draw_arc(c, 92, lerpf(a0, a1, .87), a1, 16, Color(1, .25, .15, .6), 4, true); tacho.draw_arc(c, 92, a0, lerpf(a0, a1, r), 64, Color(1, .8, .45) if r < .87 else Color(1, .3, .2), 5, true)
	for i in 4: # wheel state: load and slip
		var w: Vehicle.Wheel = game.car.wheels[i]; var p := c + Vector2(-9 if w.left else 9, 66 + (0 if w.front else 16)); tacho.draw_rect(Rect2(p - Vector2(3.5, 6), Vector2(7, 12)), Color(1, 1, 1, .25) if not w.contact else (Color(1, .35, .2) if w.slip > 3 else Color(.6, .9, .55)))

func _draw_compass() -> void:
	var f: Vector3 = -game.cam.global_basis.z; var h := atan2(f.x, -f.z); var w := 520.0; compass.draw_rect(Rect2(0, 42, w, 1), Color(1, 1, 1, .35))
	var put := func(b: float, t: String, c: Color, s: int) -> void: var d := wrapf(b - h, -PI, PI); if absf(d) < 1.05: var x := w * .5 + d / 1.05 * w * .5; var al := 1.0 - pow(absf(d) / 1.05, 3); var sz := bold.get_string_size(t, 0, -1, s); var cc := Color(c, c.a * al); compass.draw_string_outline(bold, Vector2(x - sz.x * .5, 34), t, 0, -1, s, 4, Color(0, 0, 0, .4 * al)); compass.draw_string(bold, Vector2(x - sz.x * .5, 34), t, 0, -1, s, cc)
	for q in [["Shim", 0.0], ["Sharq", PI / 2], ["Jan", PI], ["G'arb", -PI / 2]]: put.call(q[1], q[0], Color.WHITE, 17)
	for i in 24: if i % 6 != 0: put.call(i * TAU / 24, "·", Color(1, 1, 1, .6), 17)
	if game.nav.goal != Vector2.INF: var p: Vector2 = game.nav.goal; var c: Vector3 = game.car.global_position; put.call(atan2(p.x - c.x, -(p.y - c.z)), "◆", Color(1, .75, .3), 22)

func toast(t: String, s: String) -> void: toast_l.text = t; sub.text = s; toast_t = 5.0

func _process(dt: float) -> void:
	toast_t = maxf(toast_t - dt, 0); var a := clampf(toast_t, 0, 1) * float(not menu.visible and not garage.visible); toast_l.modulate.a = a; sub.modulate.a = a; var c: Vehicle = game.car; speed.text = str(int(absf(c.speed) * 3.6)); var gt := "R" if c.gear < 0 else str(c.gear); gear.text = "%s   %s%s" % ["P" if c.parked else gt, "O'CHIQ" if not c.ignition else "4L" if c.low_range else ("2H" if c.rear_only else "4H"), ("   BLOK" if c.lock else "") + ("   15 PSI" if c.aired else "")]
	info.text = "%s\n%s   ·   balandlik %d m   ·   qiyalik %d°" % [Vehicle.SPECS[c.kind].title, game.weather.label(), int(c.global_position.y), int(rad_to_deg(acos(clampf(c.global_basis.y.y, -1, 1))))]
	var nv: Navigator = game.nav
	if nv.goal != Vector2.INF:
		var nm: String = NAMES.get(nv.place, "Belgilangan joy"); var dist := "%.1f km" % (nv.left / 1000.0) if nv.left > 950 else "%d m" % (int(nv.left / 10) * 10)
		goal.text = "◆ %s: %s    %s    Sayohat: %d / %d" % [nm, dist, "↑ to'g'ri" if nv.turn == 0 else "%s %d m" % ["← chapga" if nv.turn < 0 else "→ o'ngga", int(nv.turn_in / 10) * 10], nv.seen.size(), nv.tour.size()]
	else: goal.text = "Sayohat yakunlandi. M: yangi sayohat" if game.target == "" else ""
	fps.text = "%d FPS" % Engine.get_frames_per_second(); tacho.queue_redraw(); mini_face.queue_redraw(); compass.queue_redraw(); if map.visible: map.queue_redraw()
	hint.modulate.a = move_toward(hint.modulate.a, 0.0 if game.played > 14.0 else 1.0, dt)
