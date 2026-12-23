class_name Windscreen
extends Node3D
## Mud, dust and drops on the windscreen, and the two wipers that clear exactly the arcs they sweep.
## The glass is unrolled into a small picture: red is mud, green is water.
const W := 192
const H := 116
const PX := 120.0          # pixels per metre of glass
const GX := 24
const GS := 15
var car: Vehicle
var low := 0.0             # lower edge of the glass, metres along it
var high := .7
var base := Vector3.ZERO   # a point on the lower edge, in car space
var along := Vector3.UP    # up the glass
var out := Vector3.BACK    # out of the glass
var off := PackedFloat32Array() # how far the curved glass stands out from the flat plane
var film := PackedByteArray()
var img: Image
var tex: ImageTexture
var mats: Array[ShaderMaterial] = []
var arms: Array[Node3D] = []
var pivots: Array[float] = []
var reach := .5
var phase := 0.0           # 0..1 up, 1..2 back down
var moving := false
var washing := 0           # sweeps left with washer fluid
var rest := 0.0
var row := 0
var due := {"mud": 0.0, "water": 0.0, "dust": 0.0}
var changed := false
signal swept

func material(to_car: Transform3D) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/film.gdshader"); m.set_shader_parameter("to_car", to_car); mats.append(m); return m

## tris: windscreen triangles in car space.
func build(c: Vehicle, tris: PackedVector3Array) -> void:
	car = c; var q: Array = Cockpit.SCREEN[c.look]; var up: float = c.spec.lift; base = Vector3(0, float(q[0]) + up, q[1]); var top := Vector3(0, float(q[2]) + up, q[3]); along = (top - base).normalized(); out = Vector3(0, -along.z, along.y); if out.z < 0: out = -out
	off.resize(GX * GS); off.fill(-9.0); var lo := 9.0; var hi := -9.0; var wide := 0.0
	for i in range(0, tris.size(), 3): # rasterise the glass into a small height map
		var a := _flat(tris[i]); var b := _flat(tris[i + 1]); var d := _flat(tris[i + 2])
		if maxf(absf(a.z), maxf(absf(b.z), absf(d.z))) > .32: continue
		var x0 := maxi(0, floori(_gx(minf(a.x, minf(b.x, d.x))))); var x1 := mini(GX - 1, ceili(_gx(maxf(a.x, maxf(b.x, d.x))))); var y0 := maxi(0, floori(_gs(minf(a.y, minf(b.y, d.y))))); var y1 := mini(GS - 1, ceili(_gs(maxf(a.y, maxf(b.y, d.y)))))
		var den := (b.y - d.y) * (a.x - d.x) + (d.x - b.x) * (a.y - d.y); if absf(den) < 1e-8: continue
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var px := (x + .5) / GX * 1.6 - .8; var ps := (y + .5) / GS - .12; var u := ((b.y - d.y) * (px - d.x) + (d.x - b.x) * (ps - d.y)) / den; var v := ((d.y - a.y) * (px - d.x) + (a.x - d.x) * (ps - d.y)) / den
				if u < -.01 or v < -.01 or u + v > 1.01: continue
				off[y * GX + x] = maxf(off[y * GX + x], u * a.z + v * b.z + (1.0 - u - v) * d.z); lo = minf(lo, ps); hi = maxf(hi, ps); wide = maxf(wide, absf(px))
	low = lo if hi > lo else 0.0; high = hi if hi > lo else (top - base).length(); if wide < .3: wide = .7
	for pass_ in 12: # carry the edge values outwards
		var was := off.duplicate()
		for i in GX * GS:
			if was[i] > -5: continue
			var s := 0.0; var n := 0
			for j: int in [i - 1 if i % GX > 0 else -1, i + 1 if i % GX < GX - 1 else -1, i - GX, i + GX]: if j >= 0 and j < GX * GS and was[j] > -5: s += was[j]; n += 1
			if n > 0: off[i] = s / n
	for i in GX * GS: if off[i] < -5: off[i] = 0.0
	film.resize(W * H * 2); film.fill(0); img = Image.create_from_data(W, H, false, Image.FORMAT_RG8, film); tex = ImageTexture.create_from_image(img)
	for m in mats: m.set_shader_parameter("film", tex); m.set_shader_parameter("base", base); m.set_shader_parameter("along", along); m.set_shader_parameter("outward", out)
	if c.kind == "rock-crawler": return
	reach = minf(.70, (high - low) * .90); var edge := minf(wide, .74) - .08; pivots = [edge, edge - minf(reach + .04, .66)]; var dark := StandardMaterial3D.new(); dark.albedo_color = Color(.012, .012, .013); dark.roughness = .55
	for i in 2:
		var n := Node3D.new(); add_child(n); arms.append(n)
		for p: Array in [[Vector3(reach * .62, .010, .014), Vector3(reach * .31, .022, 0)], [Vector3(reach * .80, .014, .007), Vector3(reach * .60, .007, 0)], [Vector3(reach * .80, .005, .018), Vector3(reach * .60, .016, 0)], [Vector3(.035, .03, .035), Vector3(0, .010, 0)]]:
			var o := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = p[0]; o.mesh = b; o.position = p[1]; o.material_override = dark; o.layers = 2; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; n.add_child(o)
	_pose(0.0)

func _flat(p: Vector3) -> Vector3: var d := p - base; return Vector3(p.x, d.dot(along), d.dot(out))
func _gx(x: float) -> float: return (x + .8) / 1.6 * GX - .5
func _gs(s: float) -> float: return (s + .12) * GS - .5
func _at(x: float, s: float) -> Vector3:
	var gx := clampf(_gx(x), 0, GX - 1.001); var gs := clampf(_gs(s), 0, GS - 1.001); var i := int(gs) * GX + int(gx); var fx := gx - int(gx)
	return base + Vector3(x, 0, 0) + along * s + out * lerpf(lerpf(off[i], off[i + 1], fx), lerpf(off[i + GX], off[i + GX + 1], fx), gs - int(gs))

func _angle(p: float) -> float: var k := p if p < 1 else 2.0 - p; return lerpf(.03, 1.50, .5 - .5 * cos(k * PI))

func _pose(a: float) -> void:
	var t := lerpf(.03, 1.50, a)
	for i in arms.size():
		var d := Vector2(-cos(t), sin(t)); var x: float = pivots[i]; var r := _at(x, low + .015); var e := _at(x + d.x * reach, low + .015 + d.y * reach); var mid := _at(x + d.x * reach * .6, low + .015 + d.y * reach * .6); var lift := maxf(0.0, (mid - r.lerp(e, .6)).dot(out)) + .004
		var ax := (e - r).normalized(); var az := ax.cross(out).normalized(); arms[i].transform = Transform3D(Basis(ax, az.cross(ax), az), r + out * lift)

func blob(x: float, s: float, r: float, ch: int, v: float, tall := 1.0) -> void:
	var cx := (x + .8) * PX; var cy := (s + .05) * PX; var ry := r * tall
	for y in range(maxi(0, floori(cy - ry)), mini(H - 1, ceili(cy + ry)) + 1):
		for q in range(maxi(0, floori(cx - r)), mini(W - 1, ceili(cx + r)) + 1):
			var k := 1.0 - Vector2((q - cx) / r, (y - cy) / ry).length() * (.8 + .35 * sin(q * 2.3 + y * 1.7)); if k <= 0: continue
			var i := (y * W + q) * 2 + ch; film[i] = maxi(film[i], int(clampf(k * 2.4, 0, 1) * v * 255))
	changed = true

func throw(kind: String, n: int) -> void:
	for i in n:
		var x := randf_range(-.76, .76); var s := lerpf(low, high, pow(randf(), .8))
		match kind:
			"mud":
				var r := .9 + 3.4 * pow(randf(), 3.0); blob(x, s, r, 0, randf_range(.7, 1.0), randf_range(1.0, 1.7))
				for j in int(r): blob(x + randfn(0, .035), s + randfn(.01, .04), randf_range(.7, 1.2), 0, .8)
			"dust": blob(x, s, randf_range(.7, 1.1), 0, randf_range(.25, .6))
			"water": blob(x, s, randf_range(.8, 2.1), 1, randf_range(.6, 1.0), randf_range(1.0, 1.4))

func wash() -> void: washing = 3; if not moving: moving = true; phase = 0.0

## Share of the driver's part of the glass that is covered.
func dirt() -> float:
	var n := 0; var t := 0
	for y in range(20, H - 30, 5):
		for x in range(110, 168, 4): t += 1; if film[(y * W + x) * 2] > 90: n += 1
	return float(n) / t

func _physics_process(dt: float) -> void:
	if car == null or car.weather == null or arms.is_empty(): return
	var v := absf(car.speed); var mud := 0.0; var water := 0.0; var dust := 0.0; var wx := car.weather
	for w: Vehicle.Wheel in [car.wheels[0], car.wheels[1]]:
		if not w.contact: continue
		var spin := absf(w.w * w.r)
		if w.water > .08: water += clampf((spin - 2.0) * 3.0, 0, 40)
		elif w.surf == "mud": mud += clampf((spin - 3.0) * .45 + w.slip * .5, 0, 9) * clampf(v / 5.0, 0, 1)
		elif w.surf in ["dirt", "sand", "gravel"]: dust += clampf((v - 6.0) * .22, 0, 3) * (1.0 - wx.wetness); mud += clampf((v - 4.0) * .12, 0, 1.2) * wx.wetness
	water += (wx.rain * 90.0 + wx.snowfall * 30.0) * (1.0 + v / 18.0)
	for k: Array in [["mud", mud], ["water", water], ["dust", dust]]:
		due[k[0]] = minf(float(due[k[0]]) + float(k[1]) * dt, 12.0); var n := int(due[k[0]]); if n > 0: due[k[0]] -= n; throw(k[0], n)

func _process(dt: float) -> void:
	if arms.is_empty(): return
	var wet: float = car.weather.rain + car.weather.snowfall * .7 if car.weather else 0.0; rest -= dt
	if not moving and wet > .12 and rest <= 0: moving = true; phase = 0.0
	if moving:
		var a := _angle(phase); phase += dt / (.52 if washing > 0 or wet > .6 else .70)
		if washing > 0 and phase < .9: throw("water", 5)
		if phase >= 2.0:
			swept.emit(); phase = 0.0; washing = maxi(washing - 1, 0)
			if washing == 0: moving = false; rest = lerpf(3.2, .25, clampf(wet, 0, 1))
		var b := _angle(phase) if moving else .03; _sweep(a, b); _pose((b - .03) / 1.47)
	# drops dry or are blown off, a few rows per frame
	for k in 4:
		row = (row + 1) % H
		for x in W: var i := (row * W + x) * 2 + 1; if film[i] > 0: film[i] = maxi(0, int(film[i] * .90) - 2); changed = true
	if changed: changed = false; img.set_data(W, H, false, Image.FORMAT_RG8, film); tex.update(img)
	for m in mats: m.set_shader_parameter("mud", car.dirt)

func _sweep(a: float, b: float) -> void:
	var n := clampi(ceili(absf(b - a) * reach * PX / .8), 1, 60); var clean: bool = washing > 0 or (car.weather and car.weather.rain > .2)
	for k in n:
		var t := lerpf(a, b, (k + 1.0) / n); var c := cos(t); var s := sin(t)
		for p in pivots:
			var r := reach * .20
			while r < reach:
				var x := int((p - c * r + .8) * PX); var y := int((low + .015 + s * r + .05) * PX); r += .8 / PX
				if x < 0 or x > W - 2 or y < 0 or y > H - 2: continue
				# dry mud smears: some lines along the blade hardly come off
				var keep := 0.0 if clean else (.80 if fmod(r * 97.0, 1.0) > .72 else .35); var i := (y * W + x) * 2
				film[i] = int(film[i] * keep); film[i + 2] = int(film[i + 2] * keep); film[i + 1] = 0; film[i + 3] = 0
	changed = true
