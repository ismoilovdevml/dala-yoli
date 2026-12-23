class_name PauseMenu extends Control
## The pause screen: a trail signpost on the left, one page of choices beside it. The world stands still behind it.
var hud: Hud
var game: Node
var boards := {}
var pages := {}
var page := ""
var panel := PanelContainer.new()
var marks: Array = []        # [button, callable that tells whether the choice is on]
var facts := {}
var bar := Control.new()
const BOARDS := ["Davom etish", "Xarita", "Mashinalar", "Ob-havo va vaqt", "Dunyolar", "Sozlamalar", "Tugmalar", "Chiqish"]
## Every key, what it does and when it helps.
const HELP := [
	["Haydash", [["W  S", "Gaz  /  tormoz, orqaga yurish"], ["A  D", "Rul"], ["Bo'shliq", "Qo'l tormozi, bosib turganda"], ["X", "Ruchnoyni qotirish / tushirish"], ["Z", "Dvigatelni o'chirish / yoqish"], ["R", "Yo'lga qaytish: ag'darilsa yoki adashsangiz"]]],
	["Qiyin joylarda", [["Q", "4L, sekin va kuchli: tik qiyalik, tosh, chuqur loy"], ["G", "2H / 4H: ikki yoki to'rt g'ildirak tortadi"], ["E", "Blokirovka: g'ildirak joyida aylansa"], ["P", "Shina bosimi: qum, qor, loy uchun (to'xtab)"], ["F", "Lebyodka: tiqilib qolsangiz tortib chiqaradi"], ["V", "Oynaga suv sepib yuvish"]]],
	["Ko'rinish", [["C", "Kamera: orqa, yaqin, kapot, g'ildirak, kino, salon"], ["Sichqon", "Atrofga qarash"], ["L", "Chiroqlar"], ["T", "Bosib turing: vaqt tez o'tadi"], ["H", "Ekrandagi yozuvlarni yashirish"], ["F12", "Suratga olish"], ["F3", "Kadr tezligi"]]],
	["Xarita", [["M", "Katta xarita va sayohat rejasi. Bir bosish: yo'l chizadi. Topilgan joyga ikki bosish: ko'chiradi"], ["N", "Garaj: mashina, rang, tyuning"], ["U", "O'yinni yangilash, yangi versiya chiqqanda"], ["Esc", "O'yin to'xtaydi, menyu ochiladi"]]]]

func build() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_STOP; theme = Look.theme(); visible = false
	var gr := Gradient.new(); gr.set_color(0, Color(.02, .035, .025, .80)); gr.set_color(1, Color(.02, .035, .025, .10)); var gt := GradientTexture2D.new(); gt.gradient = gr; var bg := TextureRect.new(); bg.texture = gt; bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.mouse_filter = MOUSE_FILTER_IGNORE; add_child(bg); bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var name := Look.text(Label.new(), 58, Look.CREAM, "sign", 700); name.text = "Dala Yo'li"; name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; name.position = Vector2(92, 52); add_child(name)
	var post := Look.plank(Vector2(38, 1000), 3.0, 0.0, true); post.position = Vector2(172, 150); add_child(post)
	for i in BOARDS.size():
		var k: String = BOARDS[i]; var w: float = 372.0 + [30, 0, 22, 46, 6, 26, 14, 0][i]; var b := Button.new(); b.text = k; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.position = Vector2(84 + [0, 8, 2, -4, 6, 0, 10, 4][i], 156 + i * 92); b.size = Vector2(w, 74); b.pivot_offset = Vector2(107, 37); b.rotation = [-.010, .012, -.006, .009, -.013, .007, -.008, .011][i]
		var none := Look.box(Color.TRANSPARENT, 0, Color.TRANSPARENT, Vector2(48, 4)); for s in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, none)
		b.add_theme_font_override("font", Look.font("sign", 700)); b.add_theme_font_size_override("font_size", 28); b.add_theme_color_override("font_outline_color", Color(.09, .05, .03, .9)); b.add_theme_constant_override("outline_size", 5)
		for s in ["font_color", "font_focus_color"]: b.add_theme_color_override(s, Look.CREAM)
		for s in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(s, Color("fff6dc"))
		var pl := Look.plank(b.size, 11.0 + i * 5.3); pl.show_behind_parent = true; b.add_child(pl); add_child(b); boards[k] = b; b.pressed.connect(_press.bind(k)); b.mouse_entered.connect(b.grab_focus); b.focus_entered.connect(_light); b.focus_exited.connect(_light); b.resized.connect(func() -> void: pl.size = b.size; (pl.material as ShaderMaterial).set_shader_parameter("size", b.size))
	add_child(panel); panel.position = Vector2(620, 156); panel.custom_minimum_size = Vector2(960, 0)
	var stack := VBoxContainer.new(); panel.add_child(stack)
	for k: String in ["", "Mashinalar", "Ob-havo va vaqt", "Dunyolar", "Sozlamalar", "Tugmalar", "Yangilash"]: var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); stack.add_child(v); pages[k] = v; v.visible = k == ""
	_home(); _cars(); _sky(); _worlds(); _settings(); _help(); _update()

func _btn(t: String, f: Callable, on := Callable()) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(0, 46); b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: f.call(); refresh()); if on.is_valid(): marks.append([b, on])
	return b
func _head(v: Control, t: String) -> void: var l := Look.text(Label.new(), 23, Look.CREAM, "sign", 600, false); l.text = t; v.add_child(l)
func _grid(v: Control, cols: int, items: Array) -> void:
	var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", 9); g.add_theme_constant_override("v_separation", 9); v.add_child(g); for b: Control in items: g.add_child(b)
	var gap := Control.new(); gap.custom_minimum_size.y = 6; v.add_child(gap)

func _home() -> void: # what the traveller has done so far
	var v: Control = pages[""]; _head(v, "To'xtab turibmiz"); var w := Look.text(Label.new(), 34, Color.WHITE, "sign", 600, false); w.text = Hud.MAPS[World.place]; v.add_child(w)
	bar.custom_minimum_size.y = 30; v.add_child(bar); bar.draw.connect(func() -> void:
		var n: int = maxi(game.nav.tour.size(), 1); var s: float = bar.size.x / n
		for i in n: bar.draw_rect(Rect2(i * s + 1, 10, s - 3, 9), Look.DONE if i < game.nav.seen.size() else Color(1, 1, 1, .14)))
	var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 40); g.add_theme_constant_override("v_separation", 14); v.add_child(g)
	for k in ["Ko'rilgan joylar", "Bosib o'tilgan yo'l", "Keyingi manzil", "Mashina", "Soat", "Ob-havo"]: var a := Look.text(Label.new(), 19, Color(1, 1, 1, .62), "ui", 500, false); a.text = k; g.add_child(a); var b := Look.text(Label.new(), 21, Color.WHITE, "ui", 600, false); g.add_child(b); facts[k] = b

func _cars() -> void:
	var v: Control = pages["Mashinalar"]; var a := []
	for k: String in Vehicle.garage(): a.append(_btn(Vehicle.of(k).title, func() -> void: hud.pick_car.emit(k), func() -> bool: return game.car.kind == k))
	_grid(v, 3, a); v.add_child(_btn("Garaj: rang va tyuning", func() -> void: hud.toggle_garage()))

var up_head := Label.new()
var up_text := Label.new()
var up_bar := ProgressBar.new()
var up_go: Button
var up_home: Button          # the same, offered on the first page
func _update() -> void: # a new release: load it while driving on, then let the installer swap the game
	var v: Control = pages["Yangilash"]; v.add_child(Look.text(up_head, 34, Color.WHITE, "sign", 600, false)); v.add_child(Look.text(up_text, 19, Color(1, 1, 1, .8), "ui", 500, false)); up_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; up_text.custom_minimum_size.x = 880
	up_bar.max_value = 1.0; up_bar.step = .001; up_bar.show_percentage = false; up_bar.custom_minimum_size.y = 10; up_bar.add_theme_stylebox_override("background", Look.box(Color(1, 1, 1, .14), 5, Color.TRANSPARENT, Vector2.ZERO)); up_bar.add_theme_stylebox_override("fill", Look.box(Look.DONE, 5, Color.TRANSPARENT, Vector2.ZERO)); v.add_child(up_bar)
	up_go = _btn("Yangilash", _go_on); _grid(v, 2, [up_go, _btn("O'ynashda davom etish", func() -> void: hud.toggle_menu())]); up_home = _btn("Yangilash", func() -> void: show_page("Yangilash")); pages[""].add_child(up_home); up_home.visible = false
	for l: Control in [up_head, up_text, up_go, up_home]: l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if Update.one: Update.one.changed.connect(refresh)

func _go_on() -> void:
	if Update.one == null: return
	if Update.one.state == Update.READY:
		if Update.one.install(): game.quit_game()
	else: Update.one.load_it()

func _show_update() -> void:
	var u := Update.one; if u == null or u.state == Update.NONE: up_home.visible = false; return
	up_home.visible = true; up_home.text = Lang.t("Yangi versiya chiqdi: %s") % u.version; up_head.text = up_home.text; up_bar.value = u.share; up_bar.visible = u.state in [Update.LOADING, Update.CHECKING]; up_go.disabled = up_bar.visible
	var mb := "%d MB" % roundi(u.size / 1e6); up_text.text = Lang.t("Sizda: %s") % Update.current() + "\n" + {
		Update.FOUND: Lang.t("Yuklab olinadi: %s. Shu payt o'ynab turaverasiz, saqlangan sayohat qoladi.") % mb if u.home != "" else Lang.t("Bu nusxa o'zini yangilay olmaydi. Yuklab olish sahifasi ochiladi."),
		Update.LOADING: Lang.t("Yuklanmoqda: %d%%. Bemalol o'ynab turing.") % int(u.share * 100), Update.CHECKING: Lang.t("Fayl tekshirilmoqda: %d%%") % int(u.share * 100),
		Update.READY: Lang.t("Hammasi tayyor. O'yin yopiladi, yangilanadi va o'zi qayta ochiladi."), Update.FAILED: Lang.t("Yuklab bo'lmadi. Internetni tekshirib, yana urinib ko'ring.")}[u.state]
	up_go.text = Lang.t({Update.FAILED: "Yana urinish", Update.READY: "Yangilab, qayta ochish"}.get(u.state, "Yangilash" if u.home != "" else "Sahifani ochish"))
func _process(_dt: float) -> void: if visible and Update.one and Update.one.state in [Update.LOADING, Update.CHECKING]: _show_update()

func _now() -> void: game.weather.jump(); game.weather._process(0.0) # the world is paused, so show the choice at once
func _sky() -> void:
	var v: Control = pages["Ob-havo va vaqt"]; var we: Weather = game.weather; var a := []
	if not World.mild: _head(v, "Fasl"); for i in 4: a.append(_btn(Weather.SEASONS[i], func() -> void: hud.set_season.emit(i); _now(), func() -> bool: return we.season == i))
	if a.size() > 0: _grid(v, 4, a)
	a = []; _head(v, "Ob-havo"); for i in 7 if World.mild else 8: a.append(_btn(Weather.KINDS[i] if i != 2 or World.mild else "Yomg'ir / qor", func() -> void: hud.set_weather.emit(i); _now(), func() -> bool: return we.kind == i))
	_grid(v, 4, a); a = []; _head(v, "Vaqt")
	for q in [["Quyosh chiqishi", 6.25], ["Ertalab", 8.5], ["Tush", 12.5], ["Quyosh botishi", 17.55], ["Tun", 22.0]]: a.append(_btn(q[0], func() -> void: hud.set_hour.emit(q[1]); _now(), func() -> bool: return absf(we.hour - q[1]) < .4))
	_grid(v, 5, a); a = []; for on: bool in [true, false]: a.append(_btn("Vaqt o'zi yursin: ha" if on else "Vaqt o'zi yursin: yo'q", func() -> void: we.flow = on; we.next_t = 45.0, func() -> bool: return we.flow == on))
	_grid(v, 2, a)

func _worlds() -> void:
	var v: Control = pages["Dunyolar"]; var row := GridContainer.new(); row.columns = 2; row.add_theme_constant_override("h_separation", 24); row.add_theme_constant_override("v_separation", 18); v.add_child(row)
	for k: String in Hud.MAPS.keys().filter(World.there):
		var c := VBoxContainer.new(); c.add_theme_constant_override("separation", 10); row.add_child(c); var t := TextureRect.new(); t.texture = load(World.PLACES[k] + "map.jpg"); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED; t.custom_minimum_size = Vector2(438, 216); c.add_child(t)
		var l := Look.text(Label.new(), 20, Color.WHITE, "ui", 600, false); l.text = Hud.MAPS[k]; c.add_child(l); var here := World.place == k; c.add_child(_btn("Shu yerdasiz" if here else "Yo'lga chiqish", func() -> void: if not here: game.move_to(k), func() -> bool: return here))
	var gap := Control.new(); gap.custom_minimum_size.y = 6; v.add_child(gap); v.add_child(hud._again())

func _settings() -> void:
	var v: Control = pages["Sozlamalar"]; var a := []; _head(v, "Til"); for k: String in Lang.ALL: var b := _btn(Lang.ALL[k], func() -> void: Lang.use(k), func() -> bool: return TranslationServer.get_locale() == k); b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; a.append(b)
	_grid(v, 3, a); a = []; _head(v, "Grafika"); for i in 3: a.append(_btn(["Tez", "Muvozanat", "Eng chiroyli"][i], func() -> void: hud.quality.emit(i); Lang.keep("quality", i), func() -> bool: return game.level == i))
	_grid(v, 3, a); a = []; _head(v, "Musiqa")
	for on: bool in [true, false]: a.append(_btn("Musiqa: yoniq" if on else "Musiqa: o'chiq", _music.bind(on), func() -> bool: return game.sound.music_on == on))
	_grid(v, 2, a)

func _music(on: bool) -> void:
	Lang.keep("music", on)
	if game.sound.music_on != on: hud.music.emit(on)

func _help() -> void:
	var v: Control = pages["Tugmalar"]; var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 34); v.add_child(row); var cap := Look.box(Color(1, 1, 1, .13), 5, Color.TRANSPARENT, Vector2(7, 2)); cap.border_color = Color(1, 1, 1, .32); cap.border_width_bottom = 2
	for half: Array in [[0, 1], [2, 3]]:
		var col := VBoxContainer.new(); col.add_theme_constant_override("separation", 8); col.size_flags_horizontal = SIZE_EXPAND_FILL; row.add_child(col)
		for i: int in half:
			if i != half[0]: var gap := Control.new(); gap.custom_minimum_size.y = 8; col.add_child(gap)
			_head(col, HELP[i][0])
			for k: Array in HELP[i][1]:
				var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 14); col.add_child(r); var c := Look.text(Label.new(), 16, Color.WHITE, "ui", 600, false); r.add_child(c); c.text = k[0]; c.custom_minimum_size.x = 84; c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; c.size_flags_vertical = SIZE_SHRINK_BEGIN; c.add_theme_stylebox_override("normal", cap)
				var d := Look.text(Label.new(), 17, Color(.92, .94, .92), "ui", 500, false); r.add_child(d); d.text = k[1]; d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.size_flags_horizontal = SIZE_EXPAND_FILL

func _press(k: String) -> void:
	match k:
		"Davom etish": hud.toggle_menu()
		"Xarita": hud.toggle_map()
		"Chiqish": game.quit_game()
		_: show_page("" if page == k else k)
func show_page(k: String) -> void:
	page = k; for q: String in pages: pages[q].visible = q == k
	refresh(); _light(); for i in 3: panel.reset_size(); await get_tree().process_frame # wrapped lines find their height a frame later
	panel.reset_size()
func _light() -> void:
	for k: String in boards: # the board in hand comes forward
		var b: Button = boards[k]; var on := b.has_focus() or (page == k and k != ""); (b.get_child(0).material as ShaderMaterial).set_shader_parameter("lit", 1.0 if on else 0.0)
		var x: float = 84.0 + [0, 8, 2, -4, 6, 0, 10, 4][BOARDS.find(k)] + (26.0 if on else 0.0); if absf(b.position.x - x) > .5 and is_inside_tree(): create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(b, "position:x", x, .14)

func refresh() -> void:
	_show_update()
	for q: Array in marks: Look.mark(q[0], q[1].call())
	var nv: Navigator = game.nav; var nxt := nv.next_stop(); facts["Ko'rilgan joylar"].text = "%d / %d" % [nv.seen.size(), nv.tour.size()]; facts["Bosib o'tilgan yo'l"].text = "%.1f %s" % [game.driven_m / 1000.0, Lang.t("km")]; facts["Keyingi manzil"].text = Hud.NAMES.get(nxt, "—"); facts["Mashina"].text = Vehicle.of(game.car.kind).title; facts["Soat"].text = game.weather.time_text(); facts["Ob-havo"].text = game.weather.about(); bar.queue_redraw()

func open() -> void: visible = true; show_page(""); boards["Davom etish"].grab_focus()
