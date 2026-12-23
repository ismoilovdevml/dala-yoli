extends Node
## OFFROAD_TEST=view PLACE=<map> OUT=<dir> [ONLY=a,b] [CAR=hilux] : photographs the maps without seasons and prints the GPU cost of each view.
## A view is either the car seen from behind on a road: [name, hour, weather, kind of road, share of its length, turn of the camera, distance, height, fov]
## or free: [name, hour, weather, eye x, z, metres up, target x, z, metres up, fov].
var g: Node
const VIEWS := {
	america = [["valley", 9.0, 0, "straight", .12, 0.0, 9.0, 2.6, 50], ["valley2", 17.2, 1, "straight", .62, .25, 8.0, 1.8, 55], ["red", 9.5, 0, "red", .30, .3, 9.0, 3.0, 62], ["red2", 16.0, 1, "red", .62, -.4, 9.0, 4.0, 62], ["arch", 10.0, 0, "red", .425, .0, 9.0, 2.6, 62], ["giants", 11.0, 0, "giants", .25, .0, 9.0, 2.2, 62], ["tunnel", 12.0, 0, "giants", .405, .15, 14.0, 2.6, 62], ["tree", 12.0, 0, true, 65], ["bigsur", 16.5, 0, "cliff", .45, .7, 12.0, 5.0, 62], ["pass", 9.5, 0, "serp", .35, .9, 16.0, 12.0, 65],
		["horseshoe", 14.0, 0, 1130, 215, 14, 1205, -10, -30, 80], ["buttes", 9.0, 0, 905, 1395, 3, 770, 1440, 70, 65], ["hoodoo", 9.0, 0, 330, -700, 30, 420, -860, 40, 60], ["dunes", 17.2, 0, 1450, 720, 6, 1700, 560, 5, 60], ["desert", 10.0, 0, 330, 330, 2, 500, 900, 20, 60], ["high", 10.0, 0, 300, 700, 260, 900, 1500, 40, 65]],
	isles = [["moher", 10.0, 1, "cliff", .55, .75, 15.0, 8.0, 65], ["cliffs", 16.5, 0, -1300, 520, 45, -1130, 0, 55, 62], ["cliffs2", 11.0, 1, -1172, 330, 5, -1105, 40, -8, 65], ["home", 10.0, 0, "home", 0, .7, 17.0, 3.0, 50], ["home2", 15.0, 0, "home", 1, -.6, 15.0, 2.5, 50], ["sheep", 10.0, 0, "herd", "sheep", .9, 4.0, 1.3, 45], ["cow", 15.0, 0, "herd", "cow", 1.2, 6.0, 1.7, 45], ["highland", 11.0, 1, "herd", "highland", .8, 5.5, 1.6, 45], ["coast", 17.0, 0, "cliff", .85, .5, 11.0, 4.0, 62], ["light", 16.8, 0, -1480, 1075, 5, -1614, 1103, 12, 60], ["lightnight", 21.5, 0, -1400, 1040, 9, -1614, 1103, 18, 65], ["castle", 8.5, 1, 1330, -190, 5, 1240, -78, 8, 55], ["glen", 10.0, 1, "paved", .5, .3, 11.0, 3.5, 62], ["pass", 11.0, 0, 420, -640, 70, 330, -1000, 30, 65], ["pass2", 9.5, 1, "serp", .30, .7, 14.0, 8.0, 65],
		["village", 15.0, 0, -160, 1400, 6, -100, 1300, 2, 60], ["fields", 10.0, 0, -400, 1000, 45, -200, 500, 0, 62], ["stones", 18.0, 0, -345, 725, 3, -306, 740, 2, 62], ["bog", 13.0, 1, "mud", .4, .3, 9.0, 3.0, 62], ["heather", 11.0, 0, 760, -560, 3, 500, -900, 10, 62]]}
func tick() -> void:
	await get_tree().process_frame; if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false)
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: Weather = g.weather; var W: World = g.world; g.hud.root.visible = false; g.fixed = true; var car := OS.get_environment("CAR"); g.car.setup(car if car != "" else "hilux"); var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true); print("KM start ", World.place)
	for q: Array in VIEWS[World.place]:
		if OS.has_environment("ONLY") and not q[0] in OS.get_environment("ONLY").split(","): continue
		w.hour = q[1]; w.night = smoothstep(.04, -.14, w.sun_dir(w.hour).y); w.kind = q[2]; w.jump(); var e: Vector3; var to: Vector3; var at := Vector3.INF; var yaw := 0.0
		if q[3] is String and q[3] == "home":
			var hm: Array = W.info.homes[q[4]]; var c0 := Vector3(hm[0], hm[3], hm[1]); var fr := Vector3(sin(float(hm[2]) + PI / 2), 0, cos(float(hm[2]) + PI / 2)); e = c0 + fr.rotated(Vector3.UP, q[5]) * float(q[6]); e.y = maxf(W.height(e.x, e.z), c0.y) + q[7]; to = c0 + Vector3.UP * 1.8
		elif q[3] is String and q[3] == "herd":
			var bs: Array = g.farm.all.filter(func(b: Variant) -> bool: return b.kind == q[4]); var b0: Vector3 = bs[1].pos; var f0 := Vector3(sin(q[5]), 0, cos(q[5])); e = b0 + f0 * float(q[6]); e.y = W.height(e.x, e.z) + q[7]; to = Vector3(b0.x, W.height(b0.x, b0.z) + .6, b0.z)
		elif q[3] is String:
			var T: Array = W.info.trails[W.info.trail_kinds.find(q[3])]; var i := clampi(int(q[4] * T.size()), 2, T.size() - 3); at = Vector3(T[i][0], 0, T[i][1]); var f := Vector3(T[i + 1][0] - T[i - 1][0], 0, T[i + 1][1] - T[i - 1][1]).normalized(); yaw = atan2(f.x, f.z); at.y = W.height(at.x, at.z); e = at - f.rotated(Vector3.UP, q[5]) * float(q[6]); e.y = maxf(W.height(e.x, e.z) + 1.0, at.y + q[7]); to = at + f * 6 + Vector3.UP * 1.4
		elif q[3] is bool: var tt: Array = W.info.tunnel_tree; at = Vector3(tt[0] - tt[2] * 20, 0, tt[1] - tt[3] * 20); at.y = W.height(at.x, at.z); yaw = atan2(tt[2], tt[3]); e = at - Vector3(tt[2], 0, tt[3]) * 9 + Vector3.UP * 3; to = Vector3(tt[0], at.y + 4, tt[1])
		else: e = Vector3(q[3], maxf(W.height(q[3], q[4]), 0) + q[5], q[4]); to = Vector3(q[6], maxf(W.height(q[6], q[7]), 0) + q[8], q[7])
		w.eye = e; W.stream(e, 1 << 30); W.collide(e); g.car.freeze = true; g.car.place(at if at != Vector3.INF else Vector3(e.x, 0, e.z) - (to - e).normalized() * 300, yaw); g.cam.fov = q[-1]; g.cam.look_at_from_position(e, to)
		var a := []; for i in 40: await tick(); w.eye = e; if i > 22: a.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		await tick(); get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), q[0]], .9); a.sort(); print("KM %-9s GPU %.1f ms" % [q[0], a[a.size() / 2]])
	get_tree().quit()
