class_name RunningGear
extends Node3D
## Springs, dampers, arms, axles and shafts that follow the wheels, so the suspension can be seen working.
const DAMPER := {"lc300": Color(.75, .55, .06), "lc200": Color(.75, .55, .06), "lc70": Color(.75, .55, .06), "tacoma": Color(.62, .04, .03), "hilux": Color(.75, .55, .06), "runner4": Color(.62, .04, .03), "raptor": Color(.05, .16, .50), "ranger": Color(.05, .16, .50), "bronco": Color(.70, .28, .03), "wrangler": Color(.62, .04, .03), "def110": Color(.70, .28, .03), "defender": Color(.03, .03, .035), "rock-crawler": Color(.05, .16, .50), "desert-prerunner": Color(.05, .16, .50)}
var car: Vehicle
var corner: Array[Dictionary] = []
var axle: Array[Dictionary] = []
var mats: Array[StandardMaterial3D] = []
var clean: Array[Color] = []
var shown := -1.0
static var coil_mesh: ArrayMesh

func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; mats.append(m); clean.append(c); return m

func _bar(r: float, m: Material) -> MeshInstance3D: var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = 1.0; c.radial_segments = 14; c.rings = 1; return _put(c, m)

func _put(mesh: Mesh, m: Material) -> MeshInstance3D: var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = m; o.layers = 2; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(o); return o

## A spring one metre long and one metre in radius, scaled to fit.
static func _coil() -> ArrayMesh:
	if coil_mesh: return coil_mesh
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var turns := 6.5; var n := 130; var k := 7
	for i in n + 1:
		var t := float(i) / n; var a := t * turns * TAU; var c := Vector3(cos(a), t - .5, sin(a)); var rad := Vector3(cos(a), 0, sin(a))
		for j in k: var b := float(j) / k * TAU; s.set_normal(rad * cos(b) + Vector3.UP * sin(b)); s.add_vertex(c + rad * cos(b) * .13 + Vector3.UP * sin(b) * .028)
	for i in n:
		for j in k: var a := i * k + j; var b := i * k + (j + 1) % k; for q: int in [a, a + k, b, b, a + k, b + k]: s.add_index(q)
	coil_mesh = s.commit(); return coil_mesh

static func _span(o: Node3D, a: Vector3, b: Vector3, thick := 1.0) -> void:
	var d := b - a; var l := maxf(d.length(), .01); var y := d / l; var x := y.cross(Vector3.BACK if absf(y.z) < .9 else Vector3.RIGHT).normalized(); o.transform = Transform3D(Basis(x * thick, y * l, x.cross(y) * thick), (a + b) * .5)

func build(c: Vehicle) -> void:
	car = c; var steel := _mat(Color(.045, .045, .048), .6, .5); var rod := _mat(Color(.75, .76, .78), .18, 1.0); var body := _mat(DAMPER.get(c.kind, Color(.62, .04, .03)), .4, .2); var spring := _mat({"def110": Color(.5, .5, .5), "rock-crawler": Color(.62, .04, .03)}.get(c.kind, Color(.03, .03, .032)), .45, .2)
	for w in c.wheels:
		var half := .16; var box := AABB(); for m: MeshInstance3D in ([w.node] if w.node is MeshInstance3D else []) + w.node.find_children("*", "MeshInstance3D", true, false): box = box.merge(m.get_aabb())
		if box.size.x > .1: half = box.size.x * .5 * c.spec.wheel
		var d := {w = w, half = half, solid = ("f" if w.front else "r") in c.spec.solid, rod = _bar(.013, rod), can = _bar(.034, body), coil = _put(_coil(), spring), seat = _bar(.075, steel)}
		if not d.solid: d.lower = _bar(.026, steel); d.lower2 = _bar(.026, steel); d.upper = _bar(.018, steel); d.shaft = _bar(.021, steel); d.boot = _bar(.042, steel); d.knuckle = _bar(.035, steel)
		corner.append(d)
	for i in 2:
		var s := SphereMesh.new(); s.radius = .15; s.height = .27; s.radial_segments = 20; s.rings = 10; var a := {diff = _put(s, steel), tube = null, tie = null}
		if corner[i * 2].solid: a.tube = _bar(.045, steel)
		if i == 0: a.tie = _bar(.014, steel)
		axle.append(a)

func _process(_dt: float) -> void:
	if car == null: return
	var hub: Array[Vector3] = []
	for d in corner:
		var w: Vehicle.Wheel = d.w; var sd := 1.0 if w.left else -1.0; var c := w.node.position; var h := c - Vector3(sd * (float(d.half) + .02), 0, 0); hub.append(h); var fz := -.10 if w.front == bool(d.solid) else .10
		var foot := h + Vector3(-sd * .10, .02, fz) if d.solid else h + Vector3(-sd * .10, -.07, fz * .6); var top := Vector3(foot.x - sd * .06, w.rest.y + (.50 if w.front else .42), w.rest.z + fz * .8)
		var y := (top - foot).normalized(); var l := foot.distance_to(top); _span(d.can, foot, foot + y * minf(.26, l * .7)); _span(d.rod, foot + y * .15, top); _span(d.seat, foot + y * .085, foot + y * .10); _span(d.coil, foot + y * .10, top, .062)
		if d.solid: continue
		var ix := sd * .27; _span(d.lower, Vector3(ix, w.rest.y - .07, w.rest.z + .17), h + Vector3(0, -.11, 0)); _span(d.lower2, Vector3(ix, w.rest.y - .07, w.rest.z - .17), h + Vector3(0, -.11, 0)); _span(d.upper, Vector3(sd * .36, w.rest.y + .15, w.rest.z), h + Vector3(0, .13, 0))
		_span(d.shaft, Vector3(sd * .10, w.rest.y + .01, w.rest.z), h); _span(d.boot, h - Vector3(sd * .09, 0, 0), h); _span(d.knuckle, h + Vector3(0, -.13, 0), h + Vector3(0, .15, 0))
	for i in 2:
		var a := axle[i]; var l := hub[i * 2]; var r := hub[i * 2 + 1]; var side := l.lerp(r, .35 if i == 0 else .5)
		a.diff.position = side if a.tube else Vector3(0, car.wheels[i * 2].rest.y + .01, car.wheels[i * 2].rest.z)
		if a.tube: _span(a.tube, l, r)
		if a.tie: var z := Vector3(0, -.02, -.15); _span(a.tie, l + z + Vector3(-.03, 0, 0), r + z + Vector3(.03, 0, 0))
	if absf(car.rim - shown) > .04:
		shown = car.rim
		for i in mats.size(): mats[i].albedo_color = clean[i].lerp(car.dirt, shown * .85); mats[i].metallic = (1.0 if i == 1 else .3) * (1.0 - shown)
