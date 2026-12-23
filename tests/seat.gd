extends Node
## How much the view from the driver's seat jumps about: drives down a road at a steady speed and measures the fast part of the motion of the car and of the camera.
## OFFROAD_TEST=seat [CAR=hilux] [KIND=dirt] [KMH=50] [FROM=.3] [OUT=<dir>: a film, 30 pictures a second from the 8th to the 14th second]
## "dash" is what the player sees most: how the top of the dashboard, half a metre away, moves in the picture (degrees).
var g: Node
var L: Array
var kmh := 50.0
var t := 0.0
var hist := {car = [], eye = []}
var dash := PackedFloat32Array()
var surf := {}
func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.has_environment(k) else d
func _ready() -> void:
	kmh = float(_env("KMH", "50")); var c: Vehicle = g.car; c.setup(_env("CAR", "hilux")); g.mode = 5; c.clear_glass(true); c.auto_input = true; get_viewport().set_disable_input(true); var kinds: Array = g.world.info.get("trail_kinds", []); var k := kinds.find(_env("KIND", "dirt")); L = g.world.info.trails[maxi(k, 0)]
	if k < 0: print("KM no road of the kind ", _env("KIND", "dirt"), ", there are ", kinds); set_physics_process(false); set_process(false); get_tree().quit(); return
	var i := int(L.size() * float(_env("FROM", ".3"))); var a := Vector3(L[i][0], 0, L[i][1]); g.world.collide(a); c.place(a, atan2(L[i + 1][0] - L[i][0], L[i + 1][1] - L[i][1])); g._snap()
func _physics_process(dt: float) -> void:
	t += dt; var c: Vehicle = g.car; var p := Vector2(c.global_position.x, c.global_position.z); var best := 0; var bd := 1e9
	for i in L.size(): var d := Vector2(L[i][0], L[i][1]).distance_squared_to(p); if d < bd: bd = d; best = i
	var to: Array = L[mini(best + 2 + int(c.speed * .25), L.size() - 1)]; var l := c.global_transform.affine_inverse() * Vector3(to[0], c.global_position.y, to[1]); var v := kmh / 3.6
	c.drive(clampf((v - c.speed) * .5, 0, 1), clampf((c.speed - v - 1) * .3, 0, 1), clampf(atan2(l.x, l.z) * 2.0, -1, 1), 0); surf[c.wheels[0].surf] = surf.get(c.wheels[0].surf, 0) + 1
	if t > 18.0: _report(); set_physics_process(false)
var shot := 0
func _film() -> void: # by the clock of the game, so a slow computer films just as smoothly
	if OS.has_environment("OUT") and t > 8.0 + shot / 30.0 and shot < 180: var im := get_viewport().get_texture().get_image(); im.resize(960, 543); im.save_jpg("%s/film_%03d.jpg" % [OS.get_environment("OUT"), shot], .88); shot += 1
func _process(_dt: float) -> void:
	_film()
	if t < 6.0: return
	var c: Vehicle = g.car; hist.car.append(c.get_global_transform_interpolated() * Transform3D(Basis(), c.cockpit.eye)); hist.eye.append(g.cam.global_transform)
	var o: Vector3 = g.cam.global_transform.affine_inverse() * (c.get_global_transform_interpolated() * (c.cockpit.eye + Vector3(0, -.22, .55))); dash.append(rad_to_deg(atan2(o.y, -o.z)))
## Fast part: each sample against the mean of the quarter second round it.
func _report() -> void:
	var out := []
	for n: String in hist:
		var H: Array = hist[n]; var up := 0.0; var pit := 0.0; var worst := 0.0; var w := 15; var m := 0; var flips := 0; var was := 0.0
		for i in range(w, H.size() - w):
			var y := 0.0; var a := 0.0; for k in range(-w, w + 1): y += H[i + k].origin.y; a += asin(clampf(H[i + k].basis.z.y, -1, 1))
			var e: float = H[i].origin.y - y / (2 * w + 1); var f := rad_to_deg(asin(clampf(H[i].basis.z.y, -1, 1)) - a / (2 * w + 1)); up += e * e; pit += f * f; worst = maxf(worst, absf(f)); m += 1; if f * was < 0: flips += 1
			if absf(f) > .01: was = f
		out.append("%s: up %.1f mm, pitch %.2f deg rms, worst %.2f, %.1f Hz" % [n, sqrt(up / m) * 1000, sqrt(pit / m), worst, flips / 2.0 / (m / 120.0)])
	var fast := 0.0; var lo := 1e9; var hi := -1e9; var m2 := 0
	for i in range(15, dash.size() - 15):
		var a := 0.0; for k in range(-15, 16): a += dash[i + k]
		fast += (dash[i] - a / 31) ** 2; lo = minf(lo, dash[i]); hi = maxf(hi, dash[i]); m2 += 1
	var J := {car = 0.0, eye = 0.0, dash = 0.0}; var top := {car = 0.0, eye = 0.0, dash = 0.0}; var m3 := 0 # jerks: how far a frame lies off the middle of its neighbours, as the eye sees them
	for i in range(1, dash.size() - 1):
		m3 += 1
		for n: String in J:
			var e: float = dash[i] - (dash[i - 1] + dash[i + 1]) * .5 if n == "dash" else rad_to_deg(asin(clampf(hist[n][i].basis.z.y, -1, 1)) - (asin(clampf(hist[n][i - 1].basis.z.y, -1, 1)) + asin(clampf(hist[n][i + 1].basis.z.y, -1, 1))) * .5)
			J[n] += e * e; top[n] = maxf(top[n], absf(e))
	for n: String in J: out.append("jerk of %s %.3f rms %.2f top" % [n, sqrt(J[n] / m3), top[n]])
	out.append("dash: %.2f deg rms fast, %.1f deg from lowest to highest" % [sqrt(fast / m2), hi - lo])
	print("KM %s %s %.0f km/h %s | %s" % [g.car.kind, _env("KIND", "dirt"), g.car.speed * 3.6, surf, " | ".join(out)]); get_tree().quit()
