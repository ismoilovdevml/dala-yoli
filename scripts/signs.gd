class_name Signs extends Node3D
## Wooden trail signs where roads meet: each board points down one road and names the next place on it with the distance.
var world: World
var nav: Navigator
var car: Vehicle
var posts: Array = []        # {node, at, boards: [{to, metres, dir}], down}
var wood: Array[ShaderMaterial] = []

func build() -> void:
	for i in 4: var m := ShaderMaterial.new(); m.shader = load("res://shaders/sign.gdshader"); m.set_shader_parameter("seed", float(i)); wood.append(m)
	var G := nav.graph; var used := {}
	for id in G.get_point_ids():
		if used.has(id) or G.get_point_connections(id).size() < 3: continue
		var c := G.get_point_position(id); var near: Array[Vector2] = [] # one crossing is several graph points
		for o in G.get_point_ids():
			var q := G.get_point_position(o); var d := q.distance_to(c); if d < 60: near.append(q)
			if d < 60 and G.get_point_connections(o).size() >= 3: used[o] = true
		if _ways(c, near) < 3 or posts.any(func(q: Dictionary) -> bool: return Vector2(q.at.x, q.at.z).distance_to(c) < 140): continue
		var arms := _arms(id, c); if arms.size() < 2: continue
		var at := _spot(c, near); if at == Vector2.INF: continue
		posts.append({at = Vector3(at.x, world.height(at.x, at.y), at.y), boards = arms, down = false, node = null})
	for w in world.ways: # where a crossing leaves the road
		var c := Vector2(w.pts[7].x, w.pts[7].z); var d := Vector2(w.dir(40).x, w.dir(40).z).normalized(); var n := d.orthogonal(); var at := c + n * 6.4; if world.on_road(at.x, at.y): at = c - n * 6.4
		posts.append({at = Vector3(at.x, world.height(at.x, at.y), at.y), boards = [{to = w.to, metres = w.length, dir = d, way = "Ko'prik" if w.bridge() else "Shisha tunnel"}], down = false, node = null})
	_raise()

## In how many directions roads leave: a bend or two roads side by side give two, a crossing three or more.
func _ways(c: Vector2, near: Array[Vector2]) -> int:
	var out: Array[Vector2] = []
	for p in near: var d := p.distance_to(c); var u := (p - c) / maxf(d, .1); if d > 24 and d < 40 and out.all(func(o: Vector2) -> bool: return o.dot(u) < .70): out.append(u)
	return out.size()

## The nearest place down every road from here.
func _arms(id: int, c: Vector2) -> Array:
	var all := []
	for k: String in Hud.NAMES:
		var p := Vector2(world.info.poi[k][0], world.info.poi[k][2]); if p.distance_to(c) < 45 or p.distance_to(c) > 2400: continue
		var way := nav.graph.get_id_path(id, nav.graph.get_closest_point(p)); if way.size() < 3: continue
		var i := 1; while i < way.size() - 1 and nav.graph.get_point_position(way[i]).distance_to(c) < 26: i += 1
		all.append({to = k, metres = nav._length(way), dir = (nav.graph.get_point_position(way[i]) - c).normalized()})
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.metres < b.metres); var out := []
	for a: Dictionary in all: if out.size() < 4 and out.all(func(b: Dictionary) -> bool: return a.dir.dot(b.dir) < .82): out.append(a)
	return out

## A dry, fairly level spot beside the crossing, off every road.
func _spot(c: Vector2, near: Array[Vector2]) -> Vector2:
	var best := -1e9; var at := Vector2.INF
	for r: float in [6.5, 8.0, 10.0, 13.0, 16.0]:
		for i in 24:
			var p := c + Vector2.from_angle(i * TAU / 24) * r; var d := 1e9
			for a in near: for b in near: if a.distance_to(b) < 13: d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
			if d < 5.4 or world.water(p.x, p.y) > world.height(p.x, p.y) - .2 or world.lava(p.x, p.y): continue
			var s := world.normal(p.x, p.y).y * 9.0 - r * .35 - absf(d - 6.2) * .5; if s > best: best = s; at = p
	return at

func _notification(w: int) -> void: if w == NOTIFICATION_TRANSLATION_CHANGED and is_inside_tree(): _raise.call_deferred()

func _raise() -> void:
	for i in posts.size():
		var q: Dictionary = posts[i]; if q.node: q.node.queue_free()
		var n := Node3D.new(); n.position = q.at; add_child(n); q.node = n; q.down = false; var top: float = 1.55 + q.boards.size() * .33
		var post := MeshInstance3D.new(); post.mesh = _box(Vector3(.11, top + .5, .11)); post.position.y = (top - .5) * .5; post.material_override = wood[i % 4]; post.visibility_range_end = 500; n.add_child(post)
		for j in q.boards.size():
			var b: Dictionary = q.boards[j]; var km: float = b.metres / 1000.0; var t := "%s   %s" % [Lang.t(b.way) + ": " + Lang.t(Hud.SHORT[b.to]) if b.has("way") else Lang.t(Hud.NAMES[b.to]), "%.1f %s" % [km, Lang.t("km")] if km > .95 else "%d %s" % [int(b.metres / 50) * 50, Lang.t("m")]]
			var f := Look.font("sign", 700); var w := f.get_string_size(t, 0, -1, 64).x * .0021 + .42; var h := Node3D.new(); h.position.y = top - .20 - j * .33; h.rotation = Vector3(0, atan2(-b.dir.y, b.dir.x), [.012, -.018, .02, -.01][(i + j) % 4]); n.add_child(h)
			var m := MeshInstance3D.new(); m.mesh = _plank(w, .27, .045); m.position.x = w * .5 - .32; m.material_override = wood[(i + j + 1) % 4]; m.visibility_range_end = 400; h.add_child(m)
			for e in 2:
				var l := Label3D.new(); l.text = t; l.font = f; l.font_size = 64; l.pixel_size = .0021; l.modulate = Color(.86, .72, .44); l.outline_modulate = Color(.03, .018, .01); l.outline_size = 9; l.shaded = true; l.double_sided = false; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; l.visibility_range_end = 130; l.rotation.y = PI * e; l.position = Vector3(w * .5 - .32 - .05, 0, (.0225 + .056) * (1 - 2 * e)); h.add_child(l)

func _box(s: Vector3) -> BoxMesh: var b := BoxMesh.new(); b.size = s; return b

## A plank with one end cut to a point, thick enough to hold the post between two halves.
func _plank(w: float, h: float, d: float) -> ArrayMesh:
	d = .15; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var o := [Vector2(-w * .5, -h * .5), Vector2(w * .5 - .14, -h * .5), Vector2(w * .5, 0), Vector2(w * .5 - .14, h * .5), Vector2(-w * .5, h * .5)]
	for e: float in [-1, 1]: for i in [1, 2, 3]: for k: int in ([0, i + 1, i] if e > 0 else [0, i, i + 1]): st.set_normal(Vector3(0, 0, e)); st.set_uv(o[k]); st.add_vertex(Vector3(o[k].x, o[k].y, e * d * .5))
	for i in 5:
		var a: Vector2 = o[i]; var b: Vector2 = o[(i + 1) % 5]; var n := Vector2(b.y - a.y, a.x - b.x).normalized()
		for v: Array in [[a, -1.0], [b, 1.0], [b, -1.0], [a, -1.0], [a, 1.0], [b, 1.0]]: st.set_normal(Vector3(n.x, n.y, 0)); st.set_uv(Vector2(v[0].x + v[0].y, v[1] * .07)); st.add_vertex(Vector3(v[0].x, v[0].y, v[1] * d * .5))
	return st.commit()

var tick := 0.0
func _process(dt: float) -> void: # a sign that is hit falls over, and stands again once nobody is near
	tick -= dt; if tick > 0: return
	tick = .05; var p := car.global_position
	for q: Dictionary in posts:
		var d: Vector3 = q.at - p; d.y = 0; var l := d.length()
		if not q.down and l < 4.0 and _touch(q.at): q.down = true; var ax := Vector3.UP.cross(car.linear_velocity.normalized() if car.linear_velocity.length() > .5 else d.normalized()).normalized(); (q.node as Node).create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT).tween_property(q.node, "quaternion", Quaternion(ax, 1.42), .7)
		elif q.down and l > 160: q.down = false; q.node.quaternion = Quaternion.IDENTITY
func _touch(at: Vector3) -> bool: var o := car.global_transform.affine_inverse() * (at + Vector3.UP * .6); return absf(o.x) < 1.1 and absf(o.z) < 2.6
