class_name West extends Node3D
## What stands along the American roads: telegraph poles, the stone arch over the canyon road and the redwood one drives through.
var world: World

func build() -> void: _poles(world.info.poles); _arch(world.info.arch); _tunnel_tree()

func _put(st: SurfaceTool, m: Material, seen := 0.0) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = st.commit(); o.material_override = m; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.visibility_range_end = seen; add_child(o); return o

## Wooden poles with two cross arms and sagging wires, 45 m apart on the south side of the straight road.
func _poles(a: Array) -> void:
	var woods: Array[SurfaceTool] = []; var wires: Array[SurfaceTool] = []; var tips := [] # a mesh for every few poles: the distance at which it vanishes counts from its middle
	for i in ceili(a.size() / 5.0): for l: Array in [woods, wires]: var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); l.append(st)
	for i in a.size():
		var wood := woods[i / 5]; var wire := wires[i / 5]; var p := Vector2(a[i][0], a[i][1]); var q := Vector2(a[mini(i + 1, a.size() - 1)][0], a[mini(i + 1, a.size() - 1)][1]); var o := Vector2(a[maxi(i - 1, 0)][0], a[maxi(i - 1, 0)][1]); var d := (q - o).normalized(); var s := Vector2(-d.y, d.x); var at := p + s * 15.0
		var foot := Vector3(at.x, world.height(at.x, at.y) - .6, at.y); var b := Transform3D(Basis(Vector3(s.x, 0, s.y), Vector3.UP, Vector3(-d.x, 0, -d.y)) * Basis(Vector3(0, 0, 1), .012 * sin(i * 2.7)), foot); Island.block(wood, b, 0, 9.6, Vector2(.15, .15), Vector2(.10, .10)); var row: Array[Vector3] = []
		for y: float in [8.9, 7.9]:
			Island.block(wood, b.translated_local(Vector3(0, 0, .12)), y, y + .13, Vector2(1.25, .06), Vector2(1.25, .06))
			for x: float in [-1.1, -.55, .55, 1.1]: row.append(b * Vector3(x, y + .26, .12)); Island.block(wire, b.translated_local(Vector3(x, 0, .12)), y + .13, y + .28, Vector2(.035, .035), Vector2(.025, .025))
		tips.append(row); var body := StaticBody3D.new(); var c := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = .16; cy.height = 9; c.shape = cy; body.add_child(c); body.position = foot + Vector3.UP * 4.5; add_child(body)
	for i in tips.size() - 1:
		var wire := wires[i / 5]
		for k in 8:
			var p: Vector3 = tips[i][k]; var q: Vector3 = tips[i + 1][k]
			for j in 8:
				var u := j / 8.0; var v := (j + 1) / 8.0; var g := p.lerp(q, u) - Vector3.UP * 3.2 * u * (1 - u); var h := p.lerp(q, v) - Vector3.UP * 3.2 * v * (1 - v)
				for w: Vector3 in [Vector3(0, .014, 0), (q - p).cross(Vector3.UP).normalized() * .014]: for e: Vector3 in [g - w, g + w, h + w, g - w, h + w, h - w]: wire.set_normal(Vector3.UP); wire.add_vertex(e)
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(.20, .15, .11); wm.roughness = .95; var lm := StandardMaterial3D.new(); lm.albedo_color = Color(.05, .05, .055); lm.roughness = .6; lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	for st in woods: _put(st, wm, 1500)
	for st in wires: _put(st, lm, 540).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A rib of sandstone that the weather has eaten through; the road runs under it.
func _arch(a: Array) -> void:
	var at := Vector3(a[0], 0, a[1]); at.y = world.height(at.x, at.z); var f := Vector3(a[2], 0, a[3]); var s := Vector3(-f.z, 0, f.x); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var nz := FastNoiseLite.new(); nz.frequency = .16; nz.seed = 3; var N := 40; var R := 22; var ring := []
	for i in N + 1:
		var t := lerpf(-.16, 1.16, float(i) / N) * PI; var c := at + s * -cos(t) * 11.5 + Vector3.UP * sin(t) * 10.5; var out := (s * -cos(t) * 10.5 + Vector3.UP * sin(t) * 11.5).normalized(); var w := 2.0 + 2.6 * pow(absf(cos(t)), 2.0); var row := PackedVector3Array()
		for j in R + 1: var q := TAU * (j % R) / R; var d := out * cos(q) * w + f * sin(q) * (w * .85 + .5); var p := c + d; row.append(p + d.normalized() * (nz.get_noise_3dv(p) * 1.5 + .28 * sin(p.y * 2.1) + nz.get_noise_3dv(p * 3.3) * .45))
		ring.append(row)
	for i in N: for j in R: for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: st.set_smooth_group(0); st.add_vertex(ring[i + q[0]][j + q[1]])
	st.index(); st.generate_normals(); var o := _put(st, world.mat("rock", {alb = world.alb, nra = world.nra, triplanar = true, moss = 0.0, beds = 1.0, tint = Vector3(1.5, 1.5, 1.5)})); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var shape := o.mesh.create_trimesh_shape(); shape.backface_collision = true; cs.shape = shape; b.add_child(cs); add_child(b); world.info.arch_top = at.y + 8.0

## An old redwood beside the avenue has a passage cut through its foot, and the road goes in.
func _tunnel_tree() -> void:
	var near := world.poi("giants"); var best := PackedFloat32Array(); var k := 0; var bd := 1e9
	for r in int(world.info.roads):
		var a := world._bytes("road%d.bin" % r).to_float32_array()
		if a.size() < 2400: continue
		for i in range(60, a.size() / 3 - 60): var d := Vector2(a[i * 3] - near.x, a[i * 3 + 1] - near.z).length(); if d < bd: bd = d; best = a; k = i
	k += 70; var at := Vector3(best[k * 3], best[k * 3 + 2], best[k * 3 + 1]); var f := Vector3(best[k * 3 + 6] - best[k * 3 - 6], 0, best[k * 3 + 7] - best[k * 3 - 5]).normalized(); var basis := Basis(f.cross(Vector3.UP).normalized(), Vector3.UP, -f); at.y = world.height(at.x, at.z) - .1; world.info.tunnel_tree = [at.x, at.z, f.x, f.z]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var W := 2.55; var H := 4.6; var n := 96; var body := StaticBody3D.new(); body.transform = Transform3D(basis, at)
	var rad := func(y: float, a: float) -> float: return (5.2 - 1.9 * World.ss(0, 17, y) - 1.9 * World.ss(14, 31, y) + 1.3 * exp(-maxf(y, 0) / 1.4)) * (1.0 + (.05 + .07 * exp(-maxf(y, 0) / 3.0)) * (sin(a * 9.0 + 1.0) * .6 + sin(a * 17.0) * .4))
	var ys := [-1.5, 0.0, .5, 1.1, 2.0, 3.2, H, 5.6, 7.5, 10.0, 13.0, 17.0, 21.0, 26.0, 31.0]
	var pt := func(y: float, a: float) -> Vector3: var q: float = rad.call(y, a); return Vector3(cos(a) * q, y, sin(a) * q)
	var tri := func(v: Array, uv: Array, c: float) -> void: for z: int in [0, 1, 2, 0, 2, 3]: st.set_uv(uv[z]); st.set_color(Color(0, c, 0)); st.add_vertex(v[z])
	for i in ys.size() - 1:
		for j in n:
			var a0 := TAU * j / n; var a1 := TAU * (j + 1) / n; var y0: float = ys[i]; var y1: float = ys[i + 1]; var p: Array = [pt.call(y0, a0), pt.call(y1, a0), pt.call(y1, a1), pt.call(y0, a1)]
			if y0 < H: # the cut: the ends of the bark are drawn to the side walls
				if absf(p[0].x) < W and absf(p[3].x) < W: continue
				for z in 4: if absf(p[z].x) < W: var sz: float = signf(p[z].z); p[z] = Vector3(signf(p[z].x) * W, p[z].y, sz * sqrt(maxf(pow(Vector2(p[z].x, p[z].z).length(), 2) - W * W, 1.0)))
			tri.call(p, [Vector2(j / 5.0, y0 * .45), Vector2(j / 5.0, y1 * .45), Vector2((j + 1) / 5.0, y1 * .45), Vector2((j + 1) / 5.0, y0 * .45)], .8)
	for e: float in [-1.0, 1.0]:
		for i in 12:
			var z0 := lerpf(-5.9, 5.9, i / 12.0); var z1 := lerpf(-5.9, 5.9, (i + 1) / 12.0)
			for j in 4: var y0 := H * j / 4.0 - .1; var y1 := H * (j + 1) / 4.0; if maxf(absf(z0), absf(z1)) > 5.0 and y0 > .8: continue
			for j in 4:
				var y0 := H * j / 4.0 - .1; var y1 := H * (j + 1) / 4.0 - .1; var lim: float = sqrt(pow(rad.call(y0, .0), 2) - W * W) * .96; var a := clampf(z0, -lim, lim); var b := clampf(z1, -lim, lim); if b - a < .01: continue
				var v := [Vector3(e * W, y0, a), Vector3(e * W, y1, a), Vector3(e * W, y1, b), Vector3(e * W, y0, b)]; if e > 0: v.reverse()
				tri.call(v, [Vector2(v[0].z, v[0].y) * .5, Vector2(v[1].z, v[1].y) * .5, Vector2(v[2].z, v[2].y) * .5, Vector2(v[3].z, v[3].y) * .5], .45)
		var c := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(2.4, 7, 7.6); c.shape = box; c.position = Vector3(e * (W + 1.2), 3, 0); body.add_child(c)
	tri.call([Vector3(-W, H, -4.9), Vector3(-W, H, 4.9), Vector3(W, H, 4.9), Vector3(W, H, -4.9)], [Vector2(0, 0), Vector2(0, 5), Vector2(2.5, 5), Vector2(2.5, 0)], .35)
	var top := CollisionShape3D.new(); var tb := BoxShape3D.new(); tb.size = Vector3(8, 6, 7.6); top.shape = tb; top.position = Vector3(0, H + 3, 0); body.add_child(top); add_child(body)
	st.index(); st.generate_normals(); var P := "res://assets/plants/"; var bark := {tex = load(P + "bark_oak.jpg"), nrm = load(P + "bark_oak_n.jpg"), tint = Color(1.02, .68, .54), lod = Vector2(-20, 1e6), give = 0.0}; var o := _put(st, world.mat("bark", bark), 1800); o.transform = Transform3D(basis, at)
	var t: Mesh = world.meshes_of(P + "west.glb")["tree0_l0"].duplicate(); t.surface_set_material(0, world.mat("bark", bark)); t.surface_set_material(1, world.mat("foliage", {tex = load(P + "leaf_pine.png"), lod = Vector2(-20, 1e6), conifer = 1.0, sway = .5, give = 0.0, tint = Color(1.15, 1.15, 1.1), back = Color(.25, .32, .08)}))
	var crown := MeshInstance3D.new(); crown.mesh = t; crown.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; crown.transform = Transform3D(Basis().scaled(Vector3(1.25, 1.1, 1.25)), at + Vector3.UP * 6.5); crown.visibility_range_end = 1800; add_child(crown)
