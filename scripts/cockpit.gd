class_name Cockpit
extends Node3D
## Dashboard, steering wheel, dials and door trim for the cabin camera. The car models are empty shells, so this is drawn only from inside.

## Per car: base of the windscreen (height, distance ahead), its top edge (height, distance ahead), in metres before the lift.
const SCREEN := {"challenger": [.93, 1.16, 1.31, .40], "huracan": [.70, 1.33, 1.01, .56], "lc300": [1.35, 1.09, 1.82, .38], "lc200": [1.23, 1.19, 1.72, .52], "lc70": [1.33, .52, 1.84, .22], "tacoma": [1.15, 1.35, 1.63, .77], "hilux": [1.27, 1.39, 1.70, .66], "runner4": [1.15, 1.2, 1.64, .62], "raptor": [1.19, 1.45, 1.655, .75], "ranger": [1.27, 1.50, 1.72, .72], "bronco": [1.30, .95, 1.76, .50], "wrangler": [1.31, .44, 1.76, .10], "def110": [1.46, .87, 1.98, .42], "defender": [1.30, 1.14, 1.78, .66], "rock-crawler": [1.16, .65, 1.75, .30], "desert-prerunner": [1.18, .80, 1.86, .15]}
## These models come with an interior of their own.
const OWN := ["lc300", "lc200", "tacoma", "raptor", "bronco", "desert-prerunner"]
## Windows of these models use a material that is not called glass.
const PANES := {"lc70": "Trim_3", "ranger": "Trim_2"}
var eye := Vector3.ZERO
var fill := OmniLight3D.new()
var rim: Node3D
var needles: Array[Node3D] = []
var digits: Label3D
var car: Vehicle

func _mat(c: Color, rough := .8, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m

func _part(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, to: Node3D = self) -> MeshInstance3D:
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = m; o.position = at; o.rotation = rot; o.layers = 2; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; to.add_child(o); return o

func _box(size: Vector3, m: Material, at: Vector3, rot := Vector3.ZERO, to: Node3D = self) -> MeshInstance3D: var b := BoxMesh.new(); b.size = size; return _part(b, m, at, rot, to)

## A side profile (distance ahead, height) drawn across the car from x0 to x1, with closed ends.
func _sweep(p: PackedVector2Array, x0: float, x1: float, m: Material) -> void:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in p.size() - 1:
		var a := p[i]; var b := p[i + 1]; var n := Vector3(0, a.x - b.x, b.y - a.y).normalized(); if n.y < -.01 and a.y > b.y and absf(a.x - b.x) > absf(a.y - b.y): n = -n
		for v: Vector3 in [Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)]: s.set_normal(n); s.add_vertex(v)
	for x: float in [x0, x1]:
		for i in range(1, p.size() - 1):
			for q: Vector2 in [p[0], p[i], p[i + 1]]: s.set_normal(Vector3(signf(x - (x0 + x1) * .5), 0, 0)); s.add_vertex(Vector3(x, q.y, q.x))
	_part(s.commit(), m, Vector3.ZERO)

func build(c: Vehicle) -> void:
	car = c; var q: Array = SCREEN[c.look]; var up: float = c.spec.lift; var low: float = q[0] + up; var far: float = q[1]; var top: float = q[2] + up
	eye = Vector3(.36, minf(low + .25, top - .13), float(q[3]) - .32); var w := Vector3(.36, eye.y - .315, eye.z + .47); var dz := w.z + .13; far = maxf(far, dz + .25); var h := minf(low - .015, eye.y - .16)
	fill.position = eye + Vector3(-.36, .05, .15); fill.omni_range = 1.9; fill.light_cull_mask = 2; fill.light_specular = .1; fill.light_volumetric_fog_energy = 0; add_child(fill)
	if c.kind in OWN: return
	var soft := _mat(Color(.035, .036, .038), .85); var mid := _mat(Color(.10, .098, .095), .8); var dark := _mat(Color(.012, .012, .013), .5); var trim := _mat(Color(.42, .43, .44), .35, .8)
	_sweep(PackedVector2Array([Vector2(far + .05, h), Vector2(dz + .08, h + .012), Vector2(dz + .02, h - .003), Vector2(dz, h - .04), Vector2(dz + .02, h - .10)]), -.76, .76, soft)
	_box(Vector3(1.6, .16, .02), soft, Vector3(0, low - .06, far + .06))
	_sweep(PackedVector2Array([Vector2(dz + .02, h - .10), Vector2(dz - .015, h - .12), Vector2(dz + .01, h - .24), Vector2(dz + .12, h - .36), Vector2(dz + .20, h - .85)]), -.76, .76, mid)
	_box(Vector3(1.5, .008, .012), trim, Vector3(0, h - .108, dz - .004))
	_sweep(PackedVector2Array([Vector2(dz + .20, h + .010), Vector2(dz + .06, h + .058), Vector2(dz - .01, h + .055), Vector2(dz + .015, h - .10)]), w.x - .19, w.x + .19, soft) # hood over the dials
	var tilt := Vector3(-.16, 0, 0); var fz := dz - .012; needles.clear()
	_box(Vector3(.33, .125, .006), dark, Vector3(w.x, h - .025, fz + .004), tilt)
	var white := _mat(Color(.85, .88, .9), .6, 0, .55); var red := _mat(Color(1, .16, .05), .6, 0, 1.3)
	for sd in [1.0, -1.0]:
		var face := Node3D.new(); face.position = Vector3(w.x + sd * .098, h - .025, fz); face.rotation = tilt; add_child(face)
		for i in 11: var a := deg_to_rad(-120 + 24 * i); _box(Vector3(.0022, .010 if i % 2 == 0 else .006, .001), red if sd > 0 and i > 8 else white, Vector3(-sin(a) * .050, cos(a) * .050, 0), Vector3(0, 0, a), face)
		var hand := Node3D.new(); face.add_child(hand); _box(Vector3(.0028, .046, .001), red, Vector3(0, .021, -.003), Vector3.ZERO, hand); needles.append(hand)
	digits = Label3D.new(); digits.font_size = 64; digits.pixel_size = .00042; digits.position = Vector3(w.x, h - .025, fz - .004); digits.rotation = Vector3(.16, PI, 0); digits.modulate = Color(.9, .94, 1); digits.outline_size = 0; digits.layers = 2; digits.double_sided = false; add_child(digits)
	_box(Vector3(.27, .15, .016), dark, Vector3(-.03, h - .035, dz - .02), tilt); _box(Vector3(.25, .13, .002), _mat(Color(.03, .07, .10), .15, 0, .6), Vector3(-.03, h - .035, dz - .030), tilt) # screen
	for x: float in [.68, .13, -.20, -.68]: # air vents
		_box(Vector3(.10, .05, .01), dark, Vector3(x, h - .165, dz - .012), tilt)
		for i in 3: _box(Vector3(.096, .004, .008), mid, Vector3(x, h - .150 - i * .015, dz - .018), tilt)
	for sd in [1.0, -1.0]: # doors, seats
		_box(Vector3(.05, .75, far + 1.3 - eye.z), mid, Vector3(sd * .765, h - .41, (far + eye.z - 1.3) * .5)); _box(Vector3(.10, .04, .55), soft, Vector3(sd * .71, h - .20, eye.z + .12)); _box(Vector3(.012, .02, .12), trim, Vector3(sd * .732, h - .09, eye.z + .32))
		_box(Vector3(.50, .16, .52), soft, Vector3(sd * .37, eye.y - .82, eye.z + .12)); _box(Vector3(.48, .62, .13), soft, Vector3(sd * .37, eye.y - .46, eye.z - .27), Vector3(-.2, 0, 0)); _box(Vector3(.26, .17, .09), soft, Vector3(sd * .37, eye.y - .02, eye.z - .36), Vector3(-.15, 0, 0))
	_box(Vector3(1.5, .04, far - eye.z + 1.3), dark, Vector3(0, eye.y - .92, (far + eye.z - 1.3) * .5)); _box(Vector3(.22, .26, .85), mid, Vector3(0, eye.y - .76, eye.z + .22))
	var column := Node3D.new(); column.position = w; column.rotation = Vector3(.38, 0, 0); add_child(column); rim = Node3D.new(); column.add_child(rim)
	var ring := TorusMesh.new(); ring.inner_radius = .168; ring.outer_radius = .196; ring.rings = 48; ring.ring_segments = 12; _part(ring, soft, Vector3.ZERO, Vector3(PI / 2, 0, 0), rim)
	var hub := CylinderMesh.new(); hub.top_radius = .048; hub.bottom_radius = .056; hub.height = .04; _part(hub, mid, Vector3.ZERO, Vector3(-PI / 2, 0, 0), rim)
	for a: float in [0.0, PI, PI / 2]: _box(Vector3(.14, .034 if a != PI / 2 else .028, .012), mid if a != PI / 2 else trim, Vector3(-cos(a) * .108, -sin(a) * .108, .006), Vector3(0, 0, a), rim)
	var tube := CylinderMesh.new(); tube.top_radius = .035; tube.bottom_radius = .035; tube.height = .22; _part(tube, dark, Vector3(0, 0, .12), Vector3(PI / 2, 0, 0), column)

func _process(_dt: float) -> void:
	if not visible: return
	fill.light_energy = .03 + .45 * clampf(car.weather.sun.light_energy, 0, 1)
	if rim == null: return
	rim.rotation.z = -(car.steer + car.kick) * 15.0; needles[0].rotation.z = deg_to_rad(-120 + 240 * clampf(car.engine * 9.549 / (float(car.motor.red) * 1.12), 0, 1)); needles[1].rotation.z = deg_to_rad(-120 + 240 * clampf(absf(car.speed) * 3.6 / 200.0, 0, 1)); digits.text = "%d" % int(absf(car.speed) * 3.6)
