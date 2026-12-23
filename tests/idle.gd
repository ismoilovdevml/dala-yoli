extends Node
## OFFROAD_TEST=idle [CARS=hilux,m4] : how much a standing car shakes with the engine off, idling and revved, at the driver's eye. Millimetres and degrees, largest swing.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; g.mode = 5; get_viewport().set_disable_input(true); g.go("start")
	for k in (OS.get_environment("CARS") if OS.has_environment("CARS") else "hilux,lc300,wrangler,m4,mustang,hummer").split(","):
		c.setup(k); c.clear_glass(true); var out := []
		for m: Array in [["parked", 0.0, 1.0], ["brake off", 0.0, 0.0], ["revved", 1.0, 1.0]]:
			c.drive(0, 0, 0, m[2]); for i in 240: await get_tree().physics_frame
			var lo := Vector3.INF; var hi := -lo; var pl := 1e9; var ph := -1e9; var rl := 1e9; var rh := -1e9; var dl := 1e9; var dh := -1e9; var flips := 0; var was := 0.0; var y0 := 0.0; var bl := Vector3.INF; var bh := -bl
			for i in 240:
				if m[1] > 0: c.drive(m[1], 0, 0, 1)
				await get_tree().process_frame; var q: Vector3 = (c.global_transform.affine_inverse() * c.body.global_transform) * Vector3(.7, 1.5, .5); bl = bl.min(q); bh = bh.max(q); var t := c.get_global_transform_interpolated(); var e := t * c.cockpit.eye; lo = lo.min(e); hi = hi.max(e); var p := rad_to_deg(asin(clampf(t.basis.z.y, -1, 1))); var r := rad_to_deg(asin(clampf(t.basis.x.y, -1, 1))); pl = minf(pl, p); ph = maxf(ph, p); rl = minf(rl, r); rh = maxf(rh, r)
				var o: Vector3 = g.cam.global_transform.affine_inverse() * (t * (c.cockpit.eye + Vector3(0, -.22, .55))); var d := rad_to_deg(atan2(o.y, -o.z)); dl = minf(dl, d); dh = maxf(dh, d); var vy := e.y - y0; if vy * was < 0: flips += 1
				was = vy; y0 = e.y
			out.append("%s: %.1f mm up, %.1f across, pitch %.2f, roll %.2f, dash %.2f deg, %.0f Hz, pillar against dash %.2f mm" % [m[0], (hi.y - lo.y) * 1000, Vector2(hi.x - lo.x, hi.z - lo.z).length() * 1000, ph - pl, rh - rl, dh - dl, flips / 4.0, (bh - bl).length() * 1000])
		print("KM %s | %s" % [k, " | ".join(out)])
	get_tree().quit()
