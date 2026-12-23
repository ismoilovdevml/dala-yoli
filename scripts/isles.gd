class_name Isles extends Node3D
## What people built in Ireland and Scotland: lighthouses with turning beams, whitewashed cottages, a tower house in the loch and a stone circle.
var world: World
var beams: Array[Node3D] = []
var lamps: Array = []

func build() -> void: _homes(world.info.homes); _castle(world.info.castle); _circle(world.poi("stones")); for i in world.info.lights.size(): _light(world.info.lights[i], i)

func _paint(c: Color, rough := .85, glow := 0.0) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.emission_enabled = glow > 0; m.emission = c; m.emission_energy_multiplier = glow; return m
func _new() -> SurfaceTool: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); return st
func _put(st: SurfaceTool, m: Material, seen := 0.0) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = st.commit(); o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.visibility_range_end = seen; add_child(o); return o
func _solid(b: Transform3D, size: Vector3) -> void: var o := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; o.add_child(c); o.transform = b.translated_local(Vector3(0, size.y * .5, 0)); add_child(o)
func _stone(tint: Vector3, moss := .3) -> ShaderMaterial: return world.mat("rock", {alb = world.alb, nra = world.nra, triplanar = true, moss = moss, tint = tint})

func _quad(st: SurfaceTool, v: Array, out: Vector3) -> void:
	var n: Vector3 = (v[2] - v[0]).cross(v[1] - v[0]).normalized(); var o := [0, 1, 2, 0, 2, 3]
	if n.dot(out) < 0: n = -n; o = [0, 2, 1, 0, 3, 2]
	for k: int in o: st.set_normal(n); st.add_vertex(v[k])

## A round wall between two heights.
func _drum(st: SurfaceTool, b: Transform3D, y0: float, y1: float, r0: float, r1: float, n := 28, lid := false) -> void:
	for i in n:
		var a := TAU * i / n; var c := TAU * (i + 1) / n; var p := Vector3(cos(a), 0, sin(a)); var q := Vector3(cos(c), 0, sin(c)); var v := [p * r0 + Vector3.UP * y0, p * r1 + Vector3.UP * y1, q * r1 + Vector3.UP * y1, q * r0 + Vector3.UP * y0]; var o := (p if (p - q).dot(v[1] - v[0]) >= 0 else q); var up := (r0 - r1) / maxf(absf(y1 - y0), .001)
		for t: Array in [[0, p], [1, p], [2, q], [0, p], [2, q], [3, q]]: st.set_normal((b.basis * (t[1] + Vector3.UP * up).normalized()).normalized()); st.add_vertex(b * v[t[0]])
		if lid: for w: Vector3 in [Vector3.UP * y1, q * r1 + Vector3.UP * y1, p * r1 + Vector3.UP * y1]: st.set_normal(b.basis.y); st.add_vertex(b * w)

## Long low houses: thick white walls, a slate or thatched roof, small deep windows, a chimney on each gable and a coloured door.
func _homes(a: Array) -> void:
	var white := _paint(Color(.80, .79, .74)); var tiles := _stone(Vector3(.52, .56, .64), .25); var reed := _paint(Color(.42, .33, .18), 1.0); var pane := _paint(Color(.05, .065, .08), .08); var frame := _paint(Color(.88, .87, .83)); var base := _stone(Vector3(.8, .78, .74), .35)
	var paints := [Color(.55, .06, .05), Color(.05, .22, .42), Color(.06, .30, .16), Color(.70, .42, .04)].map(func(c: Color) -> Material: return _paint(c, .5))
	for h: Array in a:
		var wall := _new(); var slate := _new(); var straw := _new(); var glass := _new(); var trim := _new(); var stone := _new(); var doors := [_new(), _new(), _new(), _new()] # every house is a model of its own: the distance at which it vanishes counts from its middle
		var b := Transform3D(Basis(Vector3.UP, float(h[2]) + PI / 2), Vector3(h[0], h[3], h[1])); var kind := int(h[4]); var L := 5.2 + .5 * (kind % 3); var D := 2.7; var H := 2.75 if kind < 3 else 4.6; var R := 2.1; Island.block(stone, b, -2.4, .22, Vector2(L + .08, D + .08), Vector2(L + .06, D + .06)); Island.block(wall, b, .2, H, Vector2(L, D), Vector2(L, D))
		for e: float in [-1.0, 1.0]: # the gables, then the two roof slopes with their thickness
			var g := [b * Vector3(e * L, H, -D), b * Vector3(e * L, H, D), b * Vector3(e * L, H + R, 0)]; var n := b.basis * Vector3(e, 0, 0); for k: int in ([0, 1, 2] if (g[2] - g[0]).cross(g[1] - g[0]).dot(n) > 0 else [0, 2, 1]): wall.set_normal(n); wall.add_vertex(g[k])
			var r: SurfaceTool = straw if kind == 1 else slate; var th := .34 if kind == 1 else .12; var x := L + .22; var z := D + .32; var y := H - .22; var nn := b.basis * Vector3(0, D, e * R).normalized(); _quad(r, [b * Vector3(-x, y + th, e * z), b * Vector3(-x, H + R + th, 0), b * Vector3(x, H + R + th, 0), b * Vector3(x, y + th, e * z)], nn); _quad(r, [b * Vector3(-x, y, e * z), b * Vector3(-x, y + th, e * z), b * Vector3(x, y + th, e * z), b * Vector3(x, y, e * z)], b.basis * Vector3(0, 0, e))
			for q: float in [-1.0, 1.0]: _quad(r, [b * Vector3(q * x, y, e * z), b * Vector3(q * x, y + th, e * z), b * Vector3(q * x, H + R + th, 0), b * Vector3(q * x, H + R, 0)], b.basis * Vector3(q, 0, 0))
			var c := b.translated_local(Vector3(e * (L - .45), 0, 0)); Island.block(wall, c, H + 1.2, H + R + .75, Vector2(.42, .36), Vector2(.42, .36)); Island.block(stone, c, H + R + .75, H + R + .88, Vector2(.48, .42), Vector2(.48, .42)); for q: float in [-.16, .16]: _drum(trim, c.translated_local(Vector3(q, 0, 0)), H + R + .88, H + R + 1.2, .10, .085, 8, true)
			for fl in 1 if kind < 3 else 2:
				for wx: float in [-L * .62, -L * .28 if e < 0 or fl > 0 else 99.0, L * .28 if e < 0 or fl > 0 else 99.0, L * .62]:
					if wx > 50: continue
					var w := b.translated_local(Vector3(wx, .95 + fl * 2.0, e * (D + .012))); Island.block(trim, w.translated_local(Vector3(0, -.10, 0)), 0, .08, Vector2(.48, .07), Vector2(.48, .07)); Island.block(glass, w, 0, 1.0, Vector2(.36, .012), Vector2(.36, .012)); Island.block(trim, w, .47, .52, Vector2(.36, .03), Vector2(.36, .03)); Island.block(trim, w, 0, 1.0, Vector2(.022, .03), Vector2(.022, .03))
		Island.block(doors[kind], b.translated_local(Vector3(0, 0, D + .02)), .2, 2.15, Vector2(.46, .03), Vector2(.46, .03)); Island.block(stone, b.translated_local(Vector3(0, 0, D + .4)), -1.5, .2, Vector2(.7, .4), Vector2(.7, .4)); _solid(b, Vector3(L * 2, H + 1.4, D * 2))
		_put(wall, white, 1500); _put(straw if kind == 1 else slate, reed if kind == 1 else tiles, 1500); _put(glass, pane, 700); lamps.append(_put(trim, frame, 700)); _put(stone, base, 1500); _put(doors[kind], paints[kind], 700)

## A white tower with red bands on a rock over the sea; after dark two beams turn around it.
func _light(at: Array, i: int) -> void:
	var p := Vector3(at[0], 1e9, at[1])
	for k in 9: p.y = minf(p.y, world.height(p.x + (k % 3 - 1) * 4.0, p.z + (k / 3 - 1) * 4.0))
	var b := Transform3D(Basis(), p); var H: float = [27.0, 21.0, 24.0][i]; var white := _new(); var band := _new(); var dark := _new(); var stone := _new(); var glass := _new(); var top := p.y
	for k in 9: top = maxf(top, world.height(p.x + (k % 3 - 1) * 4.0, p.z + (k / 3 - 1) * 4.0))
	var f := top - p.y + .5; _drum(stone, b, -3, f, 6.4, 6.0, 32, true); b.origin.y += f; var r := func(y: float) -> float: return 3.3 - 1.25 * pow(y / H, .75)
	var n := 7
	for k in n: _drum(band if k % 2 == 1 and i != 1 or i == 1 and k == 3 else white, b, H * k / n, H * (k + 1) / n, r.call(H * k / n), r.call(H * (k + 1) / n))
	_drum(white, b, H, H + .5, 2.05, 2.9, 28); _drum(dark, b, H + .5, H + .68, 2.95, 2.95, 28, true)
	for k in 16: var a := TAU * k / 16; Island.block(dark, b.translated_local(Vector3(cos(a) * 2.8, H + .6, sin(a) * 2.8)), 0, 1.05, Vector2(.03, .03), Vector2(.03, .03))
	for y: float in [1.1, 1.6]: _drum(dark, b, H + y, H + y + .05, 2.83, 2.83)
	_drum(white, b, H + .6, H + 1.5, 1.6, 1.6); _drum(glass, b, H + 1.5, H + 3.6, 1.5, 1.5, 16); _drum(band, b, H + 3.6, H + 3.8, 1.75, 1.75); _drum(band, b, H + 3.8, H + 5.0, 1.75, .25, 20, true); _drum(dark, b, H + 5.0, H + 6.2, .06, .02, 6)
	for k in 8: var a := TAU * k / 8; Island.block(dark, b.translated_local(Vector3(cos(a) * 1.52, 0, sin(a) * 1.52)), H + 1.5, H + 3.6, Vector2(.04, .04), Vector2(.04, .04))
	for k in 4: Island.block(dark, b.translated_local(Vector3(0, 4.0 + k * H * .2, -r.call(4.6 + k * H * .2) - .01)), 0, 1.2, Vector2(.32, .06), Vector2(.32, .06))
	Island.block(dark, b.translated_local(Vector3(0, 0, 3.27)), 0, 2.2, Vector2(.55, .10), Vector2(.55, .10)); var c := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 3.3; cy.height = 14; c.shape = cy; var body := StaticBody3D.new(); body.add_child(c); body.position = b.origin + Vector3.UP * 7; add_child(body); var c2 := CollisionShape3D.new(); var foot := CylinderShape3D.new(); foot.radius = 6.0; foot.height = 6; c2.shape = foot; c2.position.y = -10.0; body.add_child(c2)
	_put(white, _paint(Color(.86, .86, .83), .7)); _put(band, _paint([Color(.62, .045, .035), Color(.62, .045, .035), Color(.05, .06, .075)][i], .6)); _put(dark, _paint(Color(.035, .04, .045), .5)); _put(stone, _stone(Vector3(.85, .83, .8), .4)); var gm := _paint(Color(1.0, .86, .55), .1, .6); _put(glass, gm); lamps.append(gm)
	var turn := Node3D.new(); turn.position = b.origin + Vector3.UP * (H + 2.55); add_child(turn); var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/beam.gdshader"); lamps.append(sm)
	for e: float in [0.0, PI]:
		var o := MeshInstance3D.new(); var cone := CylinderMesh.new(); cone.height = 420; cone.bottom_radius = .7; cone.top_radius = 17; cone.radial_segments = 24; cone.rings = 6; cone.cap_top = false; cone.cap_bottom = false; o.mesh = cone; o.material_override = sm; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.transform = Transform3D(Basis(Vector3.UP, e) * Basis(Vector3(1, 0, 0), PI / 2 + .015), Vector3.ZERO).translated_local(Vector3(0, 210, 0)); o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; turn.add_child(o)
		var s := SpotLight3D.new(); s.light_color = Color(1, .9, .7); s.spot_range = 420; s.spot_angle = 5; s.spot_attenuation = .4; s.rotation = Vector3(-.05, e + PI, 0); s.shadow_enabled = false; s.distance_fade_enabled = true; s.distance_fade_begin = 700; s.distance_fade_length = 200; turn.add_child(s); lamps.append(s)
	turn.set_meta("pace", [.62, .8, .5][i]); beams.append(turn)

func _process(dt: float) -> void:
	var w: Weather = world.get_parent().weather; var dim := clampf(w.night + .55 * smoothstep(.75, 1.0, float(w.kind == 4)), 0, 1)
	for b in beams: b.rotate_y(dt * float(b.get_meta("pace"))); b.visible = dim > .03
	for l: Variant in lamps:
		if l is ShaderMaterial: l.set_shader_parameter("power", dim)
		elif l is StandardMaterial3D: l.emission_energy_multiplier = .3 + 9.0 * dim
		elif l is SpotLight3D: l.light_energy = 26.0 * dim

## A tower house with a hall and a broken yard wall on the islet.
func _castle(at: Array) -> void:
	var y := world.height(at[0], at[1]) - .3; var b := Transform3D(Basis(Vector3.UP, .22), Vector3(at[0], y, at[1])); var st := _new(); var dark := _new(); var roof := _new(); var tower := b.translated_local(Vector3(6, 0, 3)); var keep := func(o: Transform3D, w: Vector2, h: float) -> void:
		Island.block(st, o, -4, h, w + Vector2(.25, .25), w); Island.block(st, o, h, h + .5, w + Vector2(.35, .35), w + Vector2(.35, .35))
		for s in 4: # battlements
			var u := Basis(Vector3.UP, s * PI / 2); var len := w.x if s % 2 == 0 else w.y; var dep := w.y if s % 2 == 0 else w.x; var m := int(len / .75)
			for k in m: Island.block(st, Transform3D(o.basis * u, o * (u * Vector3(-len + (k + .5) * 2.0 * len / m, h + .5, dep + .12))), 0, .95, Vector2(len / m * .56, .22), Vector2(len / m * .56, .22))
	keep.call(tower, Vector2(5.2, 4.4), 15.5); keep.call(b.translated_local(Vector3(-9.5, 0, -9)), Vector2(2.4, 2.4), 8.5)
	for s: Vector2 in [Vector2(4.4, 3.6), Vector2(-4.4, -3.6)]: var t := tower.translated_local(Vector3(s.x, 0, s.y)); _drum(st, t, 11.5, 12.8, .5, 1.25, 16); _drum(st, t, 12.8, 18.2, 1.25, 1.25, 16); _drum(roof, t, 18.2, 21.0, 1.5, .05, 16, true)
	var gable := tower.translated_local(Vector3(0, 15.9, 0)); for e: float in [-1.0, 1.0]: _quad(roof, [gable * Vector3(-3.9, .2, e * 3.2), gable * Vector3(-3.9, 3.6, 0), gable * Vector3(3.9, 3.6, 0), gable * Vector3(3.9, .2, e * 3.2)], gable.basis * Vector3(0, 1, e)); var g := [gable * Vector3(e * 3.9, 0, -3.2), gable * Vector3(e * 3.9, 0, 3.2), gable * Vector3(e * 3.9, 3.6, 0)]; for k: int in ([0, 1, 2] if (g[2] - g[0]).cross(g[1] - g[0]).dot(gable.basis.x * e) > 0 else [0, 2, 1]): st.set_normal(gable.basis.x * e); st.add_vertex(g[k])
	var hall := b.translated_local(Vector3(-4.6, 0, 4.2)); Island.block(st, hall, -4, 6.2, Vector2(5.4, 3.3), Vector2(5.3, 3.2)); for e: float in [-1.0, 1.0]: _quad(roof, [hall * Vector3(-5.5, 6.0, e * 3.5), hall * Vector3(-5.5, 9.2, 0), hall * Vector3(5.4, 9.2, 0), hall * Vector3(5.4, 6.0, e * 3.5)], hall.basis * Vector3(0, 1, e)); var g := [hall * Vector3(e * 5.3, 6.2, -3.2), hall * Vector3(e * 5.3, 6.2, 3.2), hall * Vector3(e * 5.3, 9.1, 0)]; for k: int in ([0, 1, 2] if (g[2] - g[0]).cross(g[1] - g[0]).dot(hall.basis.x * e) > 0 else [0, 2, 1]): st.set_normal(hall.basis.x * e); st.add_vertex(g[k])
	var r := RandomNumberGenerator.new(); r.seed = 6
	for side: Array in [[Vector3(-9.5, 0, -1.5), PI / 2, 5.2], [Vector3(1.0, 0, -9.6), 0.0, 8.2], [Vector3(10.0, 0, -5.4), PI / 2, 4.0]]: # the yard wall has lost stones along its top
		var o := b.translated_local(side[0]) * Transform3D(Basis(Vector3.UP, side[1]), Vector3.ZERO); var m := 7
		for k in m:
			if side[1] == 0.0 and k == 3: continue
			Island.block(st, o.translated_local(Vector3(-side[2] + (k + .5) * 2.0 * side[2] / m, 0, 0)), -4, r.randf_range(2.1, 3.9), Vector2(side[2] / m + .02, .55), Vector2(side[2] / m - .1, .45))
		_solid(o, Vector3(side[2] * 2, 3.0, 1.0) if side[1] != 0.0 else Vector3(.1, 1, .1))
	for q: Array in [[tower, 5.23, 4.43, [3.0, 7.0, 11.2]], [hall, 5.36, 3.27, [2.6]]]:
		for yy: float in q[3]: for e: float in [-1.0, 1.0]: for x: float in [-.45, .45]: Island.block(dark, (q[0] as Transform3D).translated_local(Vector3(q[1] * x, yy, e * (q[2] + .06))), 0, 1.35, Vector2(.27, .16), Vector2(.25, .16))
	Island.block(dark, tower.translated_local(Vector3(0, 0, -4.6)), .1, 2.5, Vector2(.75, .14), Vector2(.7, .14)); _put(st, _stone(Vector3(.95, .90, .82), .35)); _put(dark, _paint(Color(.02, .02, .022), .9)); _put(roof, _stone(Vector3(.42, .44, .50), .3)); _solid(tower, Vector3(10.4, 12, 8.8)); _solid(hall, Vector3(10.6, 7, 6.4)); _solid(b.translated_local(Vector3(-9.5, 0, -9)), Vector3(4.8, 8, 4.8))

## Thirteen tall stones that somebody raised five thousand years ago.
func _circle(at: Vector3) -> void:
	var st := world.meshes_of("res://assets/rocks/stones.glb"); var m := _stone(Vector3(1.0, .97, .92), .5); var r := RandomNumberGenerator.new(); r.seed = 21; var c := Vector2(at.x + 24, at.z - 20)
	for i in 14:
		var a := i * TAU / 13; var p := c + Vector2(cos(a), sin(a)) * 11.5 * float(i < 13); if world.surface(p.x, p.y).r > .3: continue
		var b := StaticBody3D.new(); var o := MeshInstance3D.new(); o.mesh = st["stone%d" % (i % 3)]; o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; var size := o.mesh.get_aabb().size; var k := (4.6 if i == 13 else r.randf_range(2.6, 3.8)) / maxf(size.x, maxf(size.y, size.z)); o.scale = Vector3.ONE * k; b.add_child(o); var s := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = size * k * .85; s.shape = box; b.add_child(s); b.position = Vector3(p.x, world.height(p.x, p.y) + size.y * k * .42, p.y); b.rotation = Vector3(r.randf_range(-.07, .07), a + r.randf_range(-.4, .4), r.randf_range(-.07, .07)); add_child(b)
