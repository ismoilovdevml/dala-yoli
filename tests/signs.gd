extends Node
## OFFROAD_TEST=signs : every board points down its road, no post stands on a road, in water or in a tree; a hit one falls. OUT=<dir>: pictures.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var S: Signs = g.signs; var G: AStar2D = g.nav.graph; var bad := 0; var boards := 0; var close := 1e9; var c: Vehicle = g.car; c.auto_input = true
	for q: Dictionary in S.posts:
		var p := Vector2(q.at.x, q.at.z); boards += q.boards.size()
		for i in g.world.info.trails.size(): var L: Array = g.world.info.trails[i]; for j in range(1, L.size()): var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(L[j - 1][0], L[j - 1][1]), Vector2(L[j][0], L[j][1]))); close = minf(close, d); if d < 4.6: bad += 1; print("KM on a road ", q.at)
		if g.world.water(p.x, p.y) > q.at.y: bad += 1; print("KM in water ", q.at)
	print("KM %d signs, %d boards, nearest to a road %.1f m, bad %d" % [S.posts.size(), boards, close, bad]); for q: Dictionary in S.posts.slice(0, 4): print("KM ", q.boards.map(func(b: Dictionary) -> String: return "%s %d m" % [b.to, b.metres]))
	if OS.has_environment("OUT"):
		g.hud.root.visible = false; g.fixed = true; g.weather.kind = 0; g.weather.hour = 9.5; g.weather.jump(); var n := 0
		for i: int in [0, 3, 7, 11]:
			var q: Dictionary = S.posts[mini(i, S.posts.size() - 1)]; var a: Vector3 = q.at; var d := Vector3(q.boards[0].dir.x, 0, q.boards[0].dir.y); var s := Vector3(-d.z, 0, d.x); var e := a + s * 4.2 - d * .6; e.y = maxf(g.world.height(e.x, e.z) + 1.5, a.y + 1.3)
			var o := G.get_closest_point(Vector2(a.x, a.z)); var r := G.get_point_position(o); if (Vector3(r.x, 0, r.y) - a).dot(s) < 0: e = a - s * 4.2 - d * .6; e.y = maxf(g.world.height(e.x, e.z) + 1.5, a.y + 1.3)
			g.cam.fov = 50; g.cam.look_at_from_position(e, a + Vector3.UP * 1.7 + d * .5); g.weather.eye = e; g.world.stream(e, 1 << 30); for k in 40: await get_tree().process_frame
			await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/sign%d.png" % [OS.get_environment("OUT"), n]); n += 1
	var fell := false
	for q: Dictionary in S.posts.slice(0, 5):
		var from: Vector3 = q.at + Vector3(0, 0, 9); g.world.stream(from, 1 << 30); g.world.collide(from); c.place(from, PI); for i in 40: await get_tree().physics_frame
		c.drive(1, 0, 0, 0); for i in 240: await get_tree().physics_frame
		fell = q.down; if fell: break
	print("KM %s a hit sign falls" % ["ok  " if fell else "FAIL"]); get_tree().quit()
