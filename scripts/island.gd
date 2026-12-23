class_name Island extends Node3D
## What people built on the tropical island: the stone walls of the pass, the temple in the lake and the split gate over the road.
var world: World

func build() -> void:
	for i in int(world.info.get("walls", 0)): _walls(world._bytes("wall%d.bin" % i).to_float32_array())
	_temple(Vector3(world.info.temple[0], 0, world.info.temple[1])); _gate()

func _stone(tint: Vector3, moss := .3) -> ShaderMaterial: return world.mat("rock", {alb = world.alb, nra = world.nra, triplanar = true, moss = moss, tint = tint})

## A block whose bottom and top may differ in size; a is the middle of its foot.
static func block(st: SurfaceTool, b: Transform3D, y0: float, y1: float, lo: Vector2, hi: Vector2, shift := Vector2.ZERO) -> void:
	var p: Array[Vector3] = []
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: p.append(b * Vector3(q.x * lo.x, y0, q.y * lo.y))
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: p.append(b * Vector3(q.x * hi.x + shift.x, y1, q.y * hi.y + shift.y))
	for f: Array in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7]]:
		var n := (p[f[2]] - p[f[0]]).cross(p[f[1]] - p[f[0]]).normalized(); if n == Vector3.ZERO: n = (p[f[3]] - p[f[0]]).cross(p[f[2]] - p[f[0]]).normalized()
		if n.dot((p[f[0]] + p[f[2]]) * .5 - (p[0] + p[6]) * .5) < 0: n = -n
		for k: int in [0, 1, 2, 0, 2, 3]: st.set_normal(n); st.add_vertex(p[f[k]])

## Retaining walls with a notched parapet wherever the road stands above the slope.
func _walls(a: PackedFloat32Array) -> void:
	var n := a.size() / 3; var per := 60; var m := _stone(Vector3(.62, .60, .56), .55); var cap := _stone(Vector3(1.0, .97, .90), .15)
	for from in range(0, n - 1, per):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var tp := SurfaceTool.new(); tp.begin(Mesh.PRIMITIVE_TRIANGLES); var body := StaticBody3D.new(); var any := false
		for i in range(from, mini(from + per, n - 1)):
			var p := Vector3(a[i * 3], a[i * 3 + 2], a[i * 3 + 1]); var q := Vector3(a[i * 3 + 3], a[i * 3 + 5], a[i * 3 + 4]); var j := maxi(i - 1, 0); var k := mini(i + 2, n - 1)
			var d0 := Vector3(q.x - a[j * 3], 0, q.z - a[j * 3 + 1]).normalized(); var d1 := Vector3(a[k * 3] - p.x, 0, a[k * 3 + 1] - p.z).normalized()
			for e: float in [-1.0, 1.0]:
				var s0 := Vector3(-d0.z, 0, d0.x) * e; var s1 := Vector3(-d1.z, 0, d1.x) * e; var foot := minf(world.height(p.x + s0.x * 7.0, p.z + s0.z * 7.0), world.height(q.x + s1.x * 7.0, q.z + s1.z * 7.0))
				if p.y - foot < 1.3: continue
				var i0 := p + s0 * 4.45; var o0 := p + s0 * 5.45; var i1 := q + s1 * 4.45; var o1 := q + s1 * 5.45; any = true; foot -= 1.2
				var up := .28; var quad := func(t: SurfaceTool, v: Array, nn: Vector3) -> void: for z: int in ([0, 1, 2, 0, 2, 3]): t.set_normal(nn); t.add_vertex(v[z])
				quad.call(st, [Vector3(o0.x + s0.x * .5, foot, o0.z + s0.z * .5), Vector3(o1.x + s1.x * .5, foot, o1.z + s1.z * .5), o1 + Vector3.UP * up, o0 + Vector3.UP * up], (s0 + Vector3.UP * .08).normalized()) # leans a little into the hill
				quad.call(st, [i0 - Vector3.UP * .5, i1 - Vector3.UP * .5, i1 + Vector3.UP * up, i0 + Vector3.UP * up], -s0); quad.call(tp, [i0 + Vector3.UP * up, i1 + Vector3.UP * up, o1 + Vector3.UP * up, o0 + Vector3.UP * up], Vector3.UP)
				var mid := (i0 + o0 + i1 + o1) * .25; var dir := (i1 - i0 + o1 - o0); var len := dir.length() * .5; dir = dir.normalized(); var bas := Basis(dir.cross(Vector3.UP).normalized(), Vector3.UP, -dir)
				block(tp, Transform3D(bas, mid), up, up + .52, Vector2(.42, len * .31), Vector2(.38, len * .29))
				var c := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(1.0, 2.6, len + .3); c.shape = box; c.transform = Transform3D(bas, mid + Vector3.UP * .1); body.add_child(c)
		if not any: body.free(); continue
		add_child(body)
		for part: Array in [[st, m], [tp, cap]]:
			var o := MeshInstance3D.new(); o.mesh = (part[0] as SurfaceTool).commit(); o.material_override = part[1]; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.visibility_range_end = 2600; add_child(o)

func _put(st: SurfaceTool, m: Material) -> void:
	var o := MeshInstance3D.new(); o.mesh = st.commit(); o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(o)

func _solid(at: Transform3D, size: Vector3) -> void:
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c); b.transform = at.translated_local(Vector3(0, size.y * .5, 0)); add_child(b)

## Two Balinese towers with stacked thatched roofs on a walled islet.
func _temple(at: Vector3) -> void:
	at.y = world.height(at.x, at.z) - .1; var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES); var wood := SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES); var gold := SurfaceTool.new(); gold.begin(Mesh.PRIMITIVE_TRIANGLES); var roof := SurfaceTool.new(); roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	block(stone, Transform3D(Basis(), at), -5, .55, Vector2(8.6, 8.6), Vector2(8.2, 8.2))
	for t: Array in [[Vector3(-2.2, .55, -1.5), 11, 2.5], [Vector3(4.2, .55, 3.2), 3, 1.7]]:
		var b := Transform3D(Basis(), at + t[0]); var tiers: int = t[1]; var w: float = t[2]; block(stone, b, 0, .5, Vector2(w * .95, w * .95), Vector2(w * .9, w * .9)); block(stone, b, .5, 1.1, Vector2(w * .7, w * .7), Vector2(w * .62, w * .62)); block(wood, b, 1.1, 2.7, Vector2(w * .48, w * .48), Vector2(w * .48, w * .48)); block(gold, b, 2.55, 2.75, Vector2(w * .56, w * .56), Vector2(w * .60, w * .60)); var y := 2.7
		for i in tiers:
			var k := lerpf(1.0, .34, float(i) / maxf(tiers - 1, 1)); var hw := w * 1.02 * k; var hh := .30 + .62 * k
			block(gold, b, y - .05, y + .05, Vector2(hw * .90, hw * .90), Vector2(hw * .96, hw * .96)); block(roof, b, y + .05, y + .05 + hh * .28, Vector2(hw, hw), Vector2(hw * .93, hw * .93)); block(roof, b, y + .05 + hh * .28, y + hh, Vector2(hw * .93, hw * .93), Vector2(hw * .36, hw * .36))
			block(wood, b, y + hh, y + hh + .34 * k + .10, Vector2(hw * .30, hw * .30), Vector2(hw * .30, hw * .30)); y += hh + .34 * k + .08
		block(gold, b, y, y + .75, Vector2(.13, .13), Vector2(.02, .02)); _solid(b, Vector3(w * 1.6, 4, w * 1.6))
	for i in 28: # a low wall with posts round the islet, open towards the shore
		var side := i / 7; var u := (i % 7 + .5) / 7.0 * 16.0 - 8.0; if side == 2 and absf(u) < 2.4: continue
		var bas := Basis(Vector3.UP, side * PI * .5); var p := at + bas * Vector3(u, .55, -7.9); block(stone, Transform3D(bas, p), 0, .75, Vector2(1.14, .16), Vector2(1.14, .16)); block(stone, Transform3D(bas, p + bas * Vector3(1.14, 0, 0)), 0, 1.25, Vector2(.24, .24), Vector2(.12, .12))
	var paint := func(c: Color, metal: float, rough: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough; return m
	_put(stone, _stone(Vector3(.62, .60, .58), .5)); _put(wood, paint.call(Color(.30, .055, .03), 0.0, .6)); _put(gold, paint.call(Color(.78, .52, .16), .75, .38)); _put(roof, _stone(Vector3(.30, .27, .24), .25))

## Candi bentar: one carved tower split down the middle, and the road runs through the cut.
func _gate() -> void:
	var near := world.poi("splitgate"); var g := near; var dir := Vector3.BACK
	for r in int(world.info.roads): # on the road that starts at the crossing, a little way in
		var a := world._bytes("road%d.bin" % r).to_float32_array(); if Vector2(a[0] - near.x, a[1] - near.z).length() < 12 and a[-2] < near.z: g = Vector3(a[60], a[62], a[61]); dir = Vector3(a[66] - a[54], 0, a[67] - a[55]).normalized()
	world.info.gate = [g.x, g.z, dir.x, dir.z]
	var brick := SurfaceTool.new(); brick.begin(Mesh.PRIMITIVE_TRIANGLES); var stone := SurfaceTool.new(); stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: float in [-1.0, 1.0]:
		var x := Vector3(dir.z, 0, -dir.x) * e; var foot := g + x * 4.7; foot.y = minf(world.height(foot.x, foot.z), world.height(foot.x + x.x * 3, foot.z + x.z * 3)) - .4; var b := Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), foot); var y := 0.0
		# every storey is narrower on the outside only, so that the cut stays one sheer face
		for q: Array in [[1.5, 1.9, 1.5], [2.0, 1.55, 1.25], [1.5, 1.3, 1.05], [1.2, 1.0, .85], [1.0, .75, .65], [.8, .5, .45], [.7, .28, .26]]:
			var hh: float = q[0]; var w: float = q[1]; var dp: float = q[2]; var c := b.translated_local(Vector3(w, 0, 0)); block(brick, c, y, y + hh, Vector2(w, dp), Vector2(w * .96, dp * .94)); block(stone, c, y + hh - .16, y + hh + .05, Vector2(w + .12, dp + .14), Vector2(w + .16, dp + .20)); block(stone, b.translated_local(Vector3(w * 2.0 - .1, 0, 0)), y + hh, y + hh + .62, Vector2(.16, dp * .5), Vector2(.03, dp * .15), Vector2(.12, 0)); y += hh
		block(stone, b.translated_local(Vector3(.2, 0, 0)), y, y + .9, Vector2(.2, .16), Vector2(.02, .02), Vector2(-.18, 0)); _solid(b.translated_local(Vector3(1.9, 0, 0)), Vector3(3.8, 6, 3.0))
		block(brick, b.translated_local(Vector3(6.6, 0, 0)), -4, 1.9, Vector2(2.9, .35), Vector2(2.9, .33)); block(stone, b.translated_local(Vector3(6.6, 0, 0)), 1.9, 2.1, Vector2(3.0, .48), Vector2(3.0, .42)); _solid(b.translated_local(Vector3(6.6, 0, 0)), Vector3(5.8, 2.1, .7))
	_put(brick, _stone(Vector3(1.05, .46, .28), .22)); _put(stone, _stone(Vector3(.62, .60, .58), .45))
