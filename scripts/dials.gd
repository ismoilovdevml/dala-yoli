class_name Dials extends Control
## The instruments: a speedometer with a needle, a liquid compass with a floating card, and a drum odometer.
var game: Node
var gauge := Control.new()
var compass := Control.new()
var window := Control.new()  # the glass of the compass, clips the card
var odo := Control.new()
var card := 0.0              # where the floating card points, it lags behind the car and swings
var swing := 0.0
var tilt := 0.0
var needle := 0.0

func build() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	for q: Array in [[gauge, PRESET_BOTTOM_RIGHT, Rect2(-300, -300, 264, 264), _gauge], [compass, PRESET_CENTER_TOP, Rect2(-180, 16, 360, 84), _bezel], [odo, PRESET_CENTER_TOP, Rect2(-400, 30, 200, 60), _odo]]:
		var c: Control = q[0]; add_child(c); c.set_anchors_preset(q[1]); c.offset_left = q[2].position.x; c.offset_top = q[2].position.y; c.offset_right = q[2].end.x; c.offset_bottom = q[2].end.y; c.mouse_filter = MOUSE_FILTER_IGNORE; c.draw.connect(q[3])
	window.position = Vector2(12, 10); window.size = Vector2(336, 64); window.clip_contents = true; window.mouse_filter = MOUSE_FILTER_IGNORE; compass.add_child(window); window.draw.connect(_card)
	card = _heading()

func _heading() -> float: var f: Vector3 = game.car.global_basis.z; return atan2(f.x, -f.z)

func _process(dt: float) -> void:
	if not visible: return
	dt = minf(dt, .05); var d := wrapf(_heading() - card, -PI, PI)
	if absf(d) > 1.6: card = _heading(); swing = 0.0; d = 0.0
	swing += (d * 34.0 - swing * 7.0) * dt; card = wrapf(card + swing * dt, -PI, PI); var b: Basis = game.car.global_basis; tilt = lerpf(tilt, clampf(asin(clampf(b.x.y, -1, 1)) * .8 + swing * .04, -.30, .30), 1.0 - exp(-dt * 4))
	needle = lerpf(needle, absf(game.car.speed) * 3.6, 1.0 - exp(-dt * 12)); gauge.queue_redraw(); window.queue_redraw(); odo.queue_redraw()

func _mid(c: Control, p: Vector2, t: String, f: Font, s: int, col: Color) -> void: c.draw_string(f, p + Vector2(-f.get_string_size(t, 0, -1, s).x * .5, s * .36), t, 0, -1, s, col)

func _gauge() -> void:
	var g := gauge; var car: Vehicle = game.car; var c := Vector2(132, 132); var top: float = car.spec.get("top", 180.0); var a0 := PI * .75; var span := PI * 1.5; var f := Look.font("dial", 600)
	g.draw_circle(c, 130, Color(0, 0, 0, .30), true, -1, true); g.draw_circle(c, 126, Color("3a3d39"), true, -1, true); g.draw_circle(c, 122, Color("0c100d"), true, -1, true); g.draw_circle(c, 119, Look.FACE, true, -1, true); g.draw_arc(c, 124, PI * 1.05, PI * 1.7, 40, Color(1, 1, 1, .35), 2, true)
	# engine speed runs round the rim
	var r := clampf(car.engine * 9.549 / (car.motor.red * 1.11), 0, 1); g.draw_arc(c, 112, a0, a0 + span, 80, Color(1, 1, 1, .10), 5, true); g.draw_arc(c, 112, a0 + span * .87, a0 + span, 16, Color(.85, .20, .12, .75), 5, true)
	if r > .01: g.draw_arc(c, 112, a0, a0 + span * r, 80, Look.CREAM if r < .87 else Color(1, .35, .2), 5, true)
	var step := 5.0 if top <= 200 else 10.0; var n := int(top / step)
	for i in n + 1:
		var a := a0 + span * i / n; var u := Vector2.from_angle(a); var big := i % 4 == 0; g.draw_line(c + u * 104, c + u * (91 if big else 97), Color(Look.CREAM, 1.0 if big else .55), 2.6 if big else 1.4, true)
		if big: _mid(g, c + u * 76, str(int(i * step)), f, 19, Look.CREAM)
	_mid(g, c + Vector2(0, -34), Lang.t("km/soat"), f, 14, Color(Look.CREAM, .6)); _mid(g, c + Vector2(0, 48), str(int(absf(car.speed) * 3.6)), f, 42, Color.WHITE)
	var gt := "P" if car.parked else "R" if car.gear < 0 else str(car.gear); _mid(g, c + Vector2(0, 84), "%s  %s" % [gt, Lang.t("O'CHIQ") if not car.ignition else "4L" if car.low_range else "2H" if car.rear_only else "4H"], f, 21, Look.GOLD)
	var lamps := PackedStringArray(); if car.lock: lamps.append(Lang.t("BLOK"))
	if car.aired: lamps.append("15 PSI")
	_mid(g, c + Vector2(0, 106), "  ".join(lamps), f, 15, Color(1, .55, .3))
	var a := a0 + span * clampf(needle / top, 0, 1.02); var u := Vector2.from_angle(a); var v := Vector2(-u.y, u.x); var shade := Vector2(2, 3)
	for q: Array in [[shade, Color(0, 0, 0, .45)], [Vector2.ZERO, Look.NEEDLE]]: g.draw_colored_polygon(PackedVector2Array([c + q[0] + u * 100, c + q[0] + v * 4.2 - u * 18, c + q[0] - v * 4.2 - u * 18]), q[1])
	g.draw_circle(c, 11, Color("262b27"), true, -1, true); g.draw_arc(c, 11, 0, TAU, 32, Color(1, 1, 1, .25), 1.5, true)

func _bezel() -> void:
	var s := Look.box(Color("23211d"), 20, Color("4d4a42")); s.shadow_color = Color(0, 0, 0, .35); s.shadow_size = 8; compass.draw_style_box(s, Rect2(0, 0, 360, 84))

## The card is a cylinder seen from the side: marks crowd together towards the edges.
func _card() -> void:
	var w := window; var c := Vector2(168, 32); var f := Look.font("dial", 700); var R := 172.0
	for i in 42: var x := i * 8.0; var k := absf(x + 4 - 168) / 168; w.draw_rect(Rect2(x, 0, 8.2, 64), Color(.085, .115, .095).lerp(Color(.012, .016, .014), k * k))
	w.draw_set_transform(c, -tilt); var put := func(b: float) -> float: return wrapf(b - card, -PI, PI)
	w.draw_line(Vector2(-200, 21), Vector2(200, 21), Color(Look.CREAM, .30), 1.2, true)
	for i in 72:
		var d: float = put.call(i * TAU / 72); if absf(d) > 1.45: continue
		var x := R * sin(d); var al := pow(cos(d), .7); var big := i % 6 == 0; w.draw_line(Vector2(x, 21), Vector2(x, 21 - (11.0 if big else 8.0 if i % 3 == 0 else 5.0)), Color(Look.CREAM, al * (1.0 if big else .6)), maxf(2.0 * cos(d), .7), true)
		if not big: continue
		var t: String = {0: "Shim", 18: "Sharq", 36: "Jan", 54: "G'arb"}.get(i, ""); var name := t != ""; t = Lang.t(t) if name else str(i * 5); var s := 25 if name else 15; var sz := f.get_string_size(t, 0, -1, s)
		w.draw_set_transform_matrix(Transform2D(-tilt, c) * Transform2D(0, Vector2(maxf(cos(d), .05), 1), 0, Vector2(x, 0))); w.draw_string(f, Vector2(-sz.x * .5, 4 if name else 2), t, 0, -1, s, Color(Look.NEEDLE if i == 0 else Look.CREAM if name else Color(Look.CREAM, .7), al)); w.draw_set_transform(c, -tilt)
	var nv: Navigator = game.nav
	if nv.goal != Vector2.INF: var p: Vector3 = game.car.global_position; var d: float = put.call(atan2(nv.goal.x - p.x, -(nv.goal.y - p.z))); var x := R * sin(clampf(d, -1.3, 1.3)); w.draw_colored_polygon(PackedVector2Array([Vector2(x, -30), Vector2(x + 7, -22), Vector2(x, -14), Vector2(x - 7, -22)]), Look.ROUTE)
	w.draw_set_transform(Vector2.ZERO); w.draw_line(Vector2(168, 0), Vector2(168, 64), Color(0, 0, 0, .5), 5); w.draw_line(Vector2(168, 0), Vector2(168, 64), Look.NEEDLE, 2.4, true)
	w.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(336, 0), Vector2(336, 9), Vector2(168, 17), Vector2(0, 9)]), Color(1, 1, 1, .085)) # light on the glass

func _odo() -> void:
	var o := odo; var f := Look.font("dial", 600); var tenths: float = game.driven_m / 100.0; var w := 25.0; var x0 := 200.0 - w * 5
	o.draw_style_box(Look.box(Color("23211d"), 5, Color("4d4a42")), Rect2(x0 - 5, 0, w * 5 + 10, 38)); var carry := fmod(tenths, 1.0)
	for i in 5: # from the tenths leftwards; a drum turns while the one before it passes from 9 to 0
		var u := pow(10.0, i); var dg := int(tenths / u) % 10; var roll := carry if i == 0 else (carry if int(tenths) % int(u) == int(u) - 1 else 0.0); var r := Rect2(x0 + w * (4 - i) + 1, 5, w - 2, 28); var ink := Color("1a1a16") if i == 0 else Look.CREAM
		o.draw_rect(r, Look.CREAM if i == 0 else Color("0c0f0d")); var e := smoothstep(.0, 1.0, roll)
		for q: Array in [[dg, 0.0], [(dg + 1) % 10, 1.0]]:
			var y: float = 14.0 + (q[1] - e) * 24.0; var al := clampf(1.0 - absf(y - 14.0) / 15.0, 0, 1); if al > 0: _mid(o, Vector2(r.position.x + r.size.x * .5, 5 + y), str(q[0]), f, 23, Color(ink, al))
	for q: Array in [[Vector2(0, 1), Color(0, 0, 0, .75)], [Vector2.ZERO, Color.WHITE]]: _mid(o, Vector2(200 - w * 2.5, 50) + q[0], "%s, %s" % [Lang.t("Yurildi"), Lang.t("km")], Look.font("ui", 600), 14, q[1])
