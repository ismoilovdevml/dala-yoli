class_name Look
## Colours, letters and boxes of everything drawn on the screen: stained trail-sign wood, routed cream letters, instrument faces.
const CREAM := Color("f1deab")
const MOSS := Color(.075, .098, .082, .90)
const FACE := Color("151b17")
const NEEDLE := Color("ee6a2c")
const ROUTE := Color("46a7e0")
const GOLD := Color("ffc766")
const DONE := Color("7fb069")
static var fonts := {}

## kind: sign (carved boards), ui (text), dial (figures on instruments)
static func font(kind: String, w := 500) -> Font:
	var k := kind + str(w); if fonts.has(k): return fonts[k]
	var f := SystemFont.new(); f.font_names = PackedStringArray({sign = ["Rockwell", "Roboto Slab", "Georgia", "serif"], ui = ["Avenir Next", "Helvetica Neue", "Segoe UI", "sans-serif"], dial = ["Avenir Next Condensed", "Arial Narrow", "sans-serif"]}[kind]); f.font_weight = w; f.fallbacks = [load("res://assets/fonts/symbols.ttf")] as Array[Font]; fonts[k] = f; return f

static func text(l: Label, size: int, c := Color.WHITE, kind := "ui", w := 500, shade := true) -> Label:
	var s := LabelSettings.new(); s.font = font(kind, w); s.font_size = size; s.font_color = c
	if shade: s.shadow_color = Color(0, 0, 0, .7); s.shadow_size = 7; s.shadow_offset = Vector2(0, 1)
	l.label_settings = s; l.mouse_filter = Control.MOUSE_FILTER_IGNORE; return l

static func box(c: Color, r := 5, line := Color.TRANSPARENT, pad := Vector2(14, 7)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.content_margin_left = pad.x; s.content_margin_right = pad.x; s.content_margin_top = pad.y; s.content_margin_bottom = pad.y; s.border_color = line; s.set_border_width_all(2 if line.a > 0 else 0); return s

static func theme() -> Theme:
	var t := Theme.new(); t.default_font = font("ui", 600); t.default_font_size = 17
	for q: Array in [["normal", box(Color(1, 1, 1, .075))], ["hover", box(Color(CREAM, .22))], ["pressed", box(Color(CREAM, .40))], ["focus", box(Color.TRANSPARENT, 5, Color(CREAM, .85))]]: t.set_stylebox(q[0], "Button", q[1])
	t.set_stylebox("panel", "PanelContainer", box(MOSS, 6, Color.TRANSPARENT, Vector2(30, 26))); return t

## Shows which of several choices is on: cream with dark letters.
static func mark(b: Button, on: bool) -> void:
	if on == b.get_meta("on", false): return
	b.set_meta("on", on)
	for k in ["normal", "hover"]:
		if on: b.add_theme_stylebox_override(k, box(CREAM))
		else: b.remove_theme_stylebox_override(k)
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		if on: b.add_theme_color_override(k, Color("2b1b10"))
		else: b.remove_theme_color_override(k)

static func plank(size: Vector2, seed: float, tip := 34.0, upright := false) -> ColorRect:
	var r := ColorRect.new(); r.size = size; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/board.gdshader"); m.set_shader_parameter("size", size); m.set_shader_parameter("seed", seed); m.set_shader_parameter("tip", tip); m.set_shader_parameter("upright", upright); r.material = m; return r
