class_name Cockpit
extends Node3D
## Dashboard, steering wheel, dials and door trim for the cabin camera. The car models are empty shells, so this is drawn only from inside.

## Per car: base of the windscreen (height, distance ahead), its top edge (height, distance ahead), in metres before the lift.
const SCREEN := {"m4": [1.01, .92, 1.32, .35], "porsche": [.89, .88, 1.20, .25], "mustang": [.93, .80, 1.24, .19], "cobra": [.91, .21, 1.13, .01], "hummer": [1.34, 1.11, 1.75, .80], "jeep41": [1.31, .54, 1.73, .25], "lc250": [1.30, 1.02, 1.77, .55], "lc300vx": [1.35, 1.10, 1.79, .48], "runner06": [1.32, 1.01, 1.76, .40], "rubicon": [1.31, .44, 1.76, .10], "challenger": [.93, 1.16, 1.31, .40], "huracan": [.70, 1.33, 1.01, .56], "lc300": [1.35, 1.09, 1.82, .38], "lc200": [1.23, 1.19, 1.72, .52], "lc70": [1.33, .52, 1.84, .22], "tacoma": [1.15, 1.35, 1.63, .77], "hilux": [1.27, 1.39, 1.70, .66], "runner4": [1.15, 1.2, 1.64, .62], "raptor": [1.19, 1.45, 1.655, .75], "ranger": [1.27, 1.50, 1.72, .72], "bronco": [1.36, .95, 1.76, .50], "wrangler": [1.31, .44, 1.76, .10], "def110": [1.46, .87, 1.98, .42], "defender": [1.30, 1.14, 1.78, .66], "rock-crawler": [1.16, .65, 1.75, .30], "desert-prerunner": [1.18, .80, 1.86, .15]}
## Windows of these models use a material that is not called glass.
const PANES := {"lc70": "Trim_3", "ranger": "Trim_2"}
## The black rim printed on the glass of these stays black, it is no lining.
const RIM := {"lc300vx": "Trim_TMI_Exhaust_030"}
## Seats that do not follow from the windscreen.
const EYE := {"cobra": Vector3(.33, 1.04, -.60), "huracan": Vector3(.36, .90, -.06)}
var eye := Vector3.ZERO
var rear := SubViewport.new()       # what the mirrors show
var back := Camera3D.new()
var turn_ := 0
var sides := []            # outer mirrors: {view, eye, glass, at, turn}
var fill := OmniLight3D.new()
var rim: Node3D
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

## Which of the modelled cabins (tools/build_cabin.py) a car has, and its colours: leather, lower parts, inlay, thread.
const STYLE := {"lc70": "classic", "wrangler": "classic", "rubicon": "classic", "def110": "classic", "rock-crawler": "classic", "desert-prerunner": "classic", "challenger": "sport", "huracan": "sport", "porsche": "sport", "mustang": "sport", "ferrari": "sport", "m4": "sport", "jeep41": "classic", "cobra": "classic"}
const TONES := {
	"m4": [Color(.028, .028, .030), Color(.13, .012, .011), Color(.05, .05, .052), Color(.55, .05, .04)], "porsche": [Color(.026, .026, .027), Color(.045, .045, .046), Color(.055, .055, .057), Color(.62, .46, .16)], "mustang": [Color(.028, .028, .030), Color(.05, .05, .052), Color(.10, .10, .105), Color(.70, .42, .14)], "cobra": [Color(.030, .028, .027), Color(.05, .048, .046), Color(.22, .11, .045), Color(.50, .47, .42)],
	"lc250": [Color(.15, .068, .028), Color(.036, .035, .034), Color(.12, .06, .025), Color(.75, .55, .35)], "lc300vx": [Color(.030, .029, .029), Color(.12, .014, .013), Color(.07, .07, .072), Color(.70, .16, .12)], "jeep41": [Color(.034, .034, .035), Color(.065, .064, .062), Color(.42, .24, .03), Color(.80, .52, .10)], "hummer": [Color(.05, .050, .052), Color(.09, .088, .084), Color(.16, .10, .045), Color(.72, .50, .28)], "runner06": [Color(.10, .092, .082), Color(.045, .043, .041), Color(.13, .125, .12), Color(.55, .52, .47)],
	"": [Color(.030, .030, .032), Color(.060, .058, .056), Color(.10, .095, .09), Color(.55, .53, .50)], "lc200": [Color(.23, .165, .105), Color(.040, .036, .033), Color(.16, .075, .030), Color(.75, .66, .52)], "lc70": [Color(.050, .050, .050), Color(.10, .097, .088), Color(.33, .31, .26), Color(.45, .44, .40)],
	"hilux": [Color(.030, .030, .032), Color(.055, .055, .056), Color(.16, .025, .02), Color(.62, .06, .04)], "ranger": [Color(.028, .029, .032), Color(.055, .056, .06), Color(.05, .06, .08), Color(.85, .28, .04)], "runner4": [Color(.05, .042, .036), Color(.03, .029, .028), Color(.12, .06, .03), Color(.70, .55, .38)], "tacoma": [Color(.033, .033, .035), Color(.07, .068, .064), Color(.10, .10, .10), Color(.75, .30, .06)],
	"wrangler": [Color(.036, .036, .037), Color(.075, .073, .068), Color(.055, .06, .062), Color(.60, .58, .53)], "rubicon": [Color(.034, .033, .033), Color(.055, .054, .052), Color(.34, .035, .025), Color(.85, .10, .06)], "def110": [Color(.115, .070, .038), Color(.045, .042, .038), Color(.085, .105, .070), Color(.70, .60, .44)], "lc300": [Color(.028, .028, .030), Color(.052, .050, .048), Color(.13, .065, .025), Color(.58, .55, .50)], "raptor": [Color(.030, .030, .032), Color(.055, .056, .058), Color(.03, .07, .15), Color(.10, .35, .75)], "bronco": [Color(.034, .038, .045), Color(.055, .058, .062), Color(.15, .16, .165), Color(.70, .70, .68)], "defender": [Color(.17, .11, .065), Color(.032, .033, .034), Color(.12, .125, .12), Color(.72, .62, .48)],
	"rock-crawler": [Color(.028, .028, .028), Color(.05, .05, .05), Color(.42, .16, .02), Color(.9, .45, .08)], "challenger": [Color(.028, .028, .029), Color(.05, .05, .05), Color(.09, .09, .095), Color(.75, .05, .03)], "huracan": [Color(.024, .024, .025), Color(.045, .045, .046), Color(.16, .30, .02), Color(.40, .75, .05)]}
var dials: Array[ShaderMaterial] = []
var navi: ShaderMaterial
var gear_l: Label3D

## Hangs one part of the modelled cabin in place, in the colours of this car.
func _hang(kit: Dictionary, n: String, at: Transform3D, m: Dictionary, to: Node3D = self) -> void:
	var o := MeshInstance3D.new(); o.mesh = kit[n]; o.transform = at; o.layers = 2; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; to.add_child(o)
	for i in o.mesh.get_surface_count(): o.set_surface_override_material(i, m[o.mesh.surface_get_material(i).resource_name])

func _cloth(tone: Array) -> Dictionary:
	var grain: Texture2D = load("res://assets/cabin/leather_n.png"); var m := {}
	for q: Array in [["soft", tone[0], .62, 0.0, .55], ["mid", tone[1], .72, 0.0, .35], ["accent", tone[2], .42, 0.0, 0.0], ["thread", tone[3], .7, 0.0, 0.0], ["trim", Color(.46, .47, .49), .34, .9, 0.0], ["metal", Color(.70, .70, .71), .2, 1.0, 0.0], ["gloss", Color(.008, .008, .009), .13, 0.0, 0.0], ["dark", Color(.013, .013, .014), .55, 0.0, 0.0], ["carpet", Color(.02, .02, .021), .95, 0.0, 0.0], ["mark", Color(.75, .78, .80), .5, 0.0, 0.0], ["red", Color(.55, .03, .02), .35, 0.0, 0.0], ["liner", Color(.30, .29, .27) if not car.sport else Color(.05, .05, .052), .95, 0.0, .25]]:
		var s := StandardMaterial3D.new(); s.albedo_color = (q[1] as Color) * (1.9 if q[0] in ["soft", "mid", "accent", "carpet"] else 1.0); s.albedo_color.a = 1.0; s.roughness = q[2]; s.metallic = q[3]; s.vertex_color_use_as_albedo = true; s.metallic_specular = .4; m[q[0]] = s
		if q[4] > 0: s.normal_enabled = true; s.normal_texture = grain; s.normal_scale = q[4]; s.uv1_scale = Vector3.ONE * 9.0
		if q[0] == "liner": s.vertex_color_use_as_albedo = false
		if q[0] == "mark": s.emission_enabled = true; s.emission = Color(.7, .85, 1); s.emission_energy_multiplier = .25
	return m

func _dial(face: String, r: float, at: Transform3D) -> void:
	var q := QuadMesh.new(); q.size = Vector2.ONE * r * 2; var m := ShaderMaterial.new(); m.shader = load("res://shaders/dial.gdshader"); m.set_shader_parameter("face", load("res://assets/cabin/%s.png" % face)); dials.append(m); var o := _part(q, m, Vector3.ZERO); o.transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)

func _lcd(size: int, at: Transform3D, c: Color) -> Label3D:
	var l := Label3D.new(); l.font = Look.font("dial", 600); l.font_size = size; l.pixel_size = .00030; l.transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO); l.modulate = c; l.outline_size = 0; l.layers = 2; l.double_sided = false; l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; add_child(l); return l

func build(c: Vehicle) -> void:
	car = c; var q: Array = SCREEN[c.look]; var up: float = c.spec.lift; var low: float = q[0] + up; var far: float = q[1]; var top: float = q[2] + up
	eye = EYE.get(c.look, Vector3(.36, minf(low + .25, top - .13), float(q[3]) - .32))
	fill.position = eye + Vector3(-.36, .05, .15); fill.omni_range = 1.9; fill.light_cull_mask = 2; fill.light_specular = .1; fill.light_volumetric_fog_energy = 0; add_child(fill)
	var style: String = STYLE.get(c.look, "truck"); var kit := {}; var s: Node = load("res://assets/cabin/cabin_%s.glb" % style).instantiate()
	for o: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false): kit[String(o.name)] = o.mesh
	s.free(); var m := _cloth(TONES.get(c.look, TONES[""])); _mirror(top, low, kit.Mirror, m)
	var h := minf(low - .015, eye.y - .20); var dz := eye.z + .60; far = maxf(far, dz + .25); 
	var zero := Vector3(0, h, dz); var slim := .80 if c.spec.get("open", false) else .93 if c.sport else 1.0
	_hang(kit, "Dash", Transform3D(Basis.from_scale(Vector3(slim, 1, 1)), zero), m); _hang(kit, "Shelf", Transform3D(Basis.from_scale(Vector3(slim, 1, far - dz - .16)), zero + Vector3(0, -.003, .215)), m)
	var column := Node3D.new(); column.position = zero + Vector3(.36 * slim, -.05, -.13); column.rotation = Vector3(.38, 0, 0); add_child(column); rim = Node3D.new(); column.add_child(rim); _hang(kit, "Wheel", Transform3D(), m, rim); _hang(kit, "Column", Transform3D(), m, column)
	var floor_ := eye.y - .90; _hang(kit, "Console", Transform3D(Basis(), Vector3(0, floor_, dz - .20)), m)
	for sd: float in [1.0, -1.0]:
		_hang(kit, "Door", Transform3D(Basis.from_scale(Vector3(sd, 1, 1)), Vector3(sd * .735 * slim, h, dz)), m); _hang(kit, "Seat", Transform3D(Basis(), Vector3(sd * .37 * slim, eye.y - .90, eye.z + .08)), m); if style != "sport" and not c.spec.get("open", false): _hang(kit, "Visor", Transform3D(Basis(Vector3.RIGHT, .10), Vector3(sd * .36, top + .005, float(q[3]) - .17)), m)
	_box(Vector3(1.5, .03, far - eye.z + 1.5), m.carpet, Vector3(0, floor_ - .02, (far + eye.z - 1.3) * .5)); _box(Vector3(1.5, .50, .03), m.carpet, Vector3(0, floor_ + .22, dz + .24))
	var ledge := .75 if c.look == "ranger" else .16 # this model has nothing between the glass and the bonnet
	_sweep(PackedVector2Array([Vector2(far - .06, h - .012), Vector2(far + .03, low - .004), Vector2(far + ledge, low - .012), Vector2(far + ledge, h - .30)]), -.74 * slim, .74 * slim, m.dark) # closes the gap up to the windscreen
	dials.clear(); var tilt := Basis(Vector3.RIGHT, -.16); var gz := zero + Vector3(.36 * slim, -.012, .003)
	if style == "sport":
		_dial("rev_sport", .0665, Transform3D(tilt, gz)); digits = _lcd(96, Transform3D(tilt, gz + Vector3(0, -.016, -.004)), Color(.92, .95, 1)); gear_l = _lcd(120, Transform3D(tilt, gz + Vector3(-.112, .004, .012)), Color(1, .75, .25))
		var kmh := _lcd(34, Transform3D(tilt, gz + Vector3(0, -.050, -.0045)), Color(.6, .64, .68)); kmh.text = "km/h"
	else:
		var old := "_old" if style == "classic" else ""; _dial("rev" + old, .0585, Transform3D(tilt, gz + Vector3(.098, 0, 0))); _dial("speed" + old, .0585, Transform3D(tilt, gz - Vector3(.098, 0, 0))); digits = _lcd(70, Transform3D(tilt, gz + Vector3(0, .022, .010)), Color(.92, .95, 1)); gear_l = _lcd(64, Transform3D(tilt, gz + Vector3(0, -.022, .012)), Color(1, .75, .25))
	var size: Vector2 = {truck = Vector2(.272, .156), classic = Vector2(.104, .022), sport = Vector2(.220, .112)}[style]
	var at: Transform3D = {truck = Transform3D(Basis(Vector3.RIGHT, -.12), Vector3(-.03, -.030, -.0520)), classic = Transform3D(Basis(Vector3.RIGHT, -.05), Vector3(-.03, -.084, -.0005)), sport = Transform3D(Basis(Vector3.RIGHT, -.16), Vector3(0, -.196, -.0720))}[style]
	at.origin += zero; at.origin.x *= slim
	if style == "classic": var r := _lcd(56, at.translated_local(Vector3(0, 0, -.001)), Color(1, .55, .15)); r.text = "FM  101.5"
	else:
		var p := QuadMesh.new(); p.size = size; navi = ShaderMaterial.new(); navi.shader = load("res://shaders/navi.gdshader"); navi.set_shader_parameter("map", load(World.DIR + "map.jpg")); navi.set_shader_parameter("frame", load("res://assets/cabin/screen.png")); navi.set_shader_parameter("aspect", size.x / size.y); var o := _part(p, navi, Vector3.ZERO); o.transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)

## Finds the housings of the outer mirrors in the car model and hangs a third one under the roof.
func _mirror(top: float, low: float, shell: Mesh, m: Dictionary) -> void:
	var e: Environment = car.weather.env.duplicate() if "env" in car.weather and car.weather.env is Environment else null
	if e: e.volumetric_fog_enabled = false; e.ssao_enabled = false; e.ssil_enabled = false; e.ssr_enabled = false; e.sdfgi_enabled = false; e.glow_enabled = false
	back.environment = e; _view(rear, back, Vector2i(768, 204), 46)
	# it hangs from the windscreen and looks half way between the driver and the road behind
	var foot := Vector3(0, minf(top - .04, eye.y + .25), 0); var glass: Windscreen = car.screen; foot.z = glass._at(0, (foot.y - glass.base.y) / glass.along.y).z if glass and glass.along.y > .1 else eye.z + .60
	var turn := Vector3(-.10, -.28, 0); var hang := foot - Basis.from_euler(turn) * Vector3(0, .080, .085); var n := ((eye - hang).normalized() + Vector3(0, 0, -1)).normalized(); turn = Vector3(asin(n.y), asin(-n.x / cos(asin(n.y))), 0); hang = foot - Basis.from_euler(turn) * Vector3(0, .080, .085)
	_hang({m = shell}, "m", Transform3D(Basis.from_euler(turn).scaled_local(Vector3.ONE * .87), hang), m); _glass(Vector2(.205, .057), hang, turn, .0035); var b := Basis.from_euler(turn); _part(BoxMesh.new(), m.dark, hang + b.z * .006, turn).mesh.size = Vector3(.202, .054, .010)
	for sd: float in [1.0, -1.0]:
		var f := _find_glass(sd, low)
		if f.is_empty(): continue
		var v := SubViewport.new(); var c := Camera3D.new(); c.environment = e; _view(v, c, Vector2i(384, clampi(int(384 * f.size.y / f.size.x), 160, 384)), 42)
		var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/mirror.gdshader"); mt.set_shader_parameter("rear", v.get_texture()); mt.set_shader_parameter("shape", Vector2.ZERO); plates.append(mt)
		if car.look in PANES: var black: StandardMaterial3D = m.dark.duplicate(); black.cull_mode = BaseMaterial3D.CULL_DISABLED; black.vertex_color_use_as_albedo = false; _part(f.mesh, black, Vector3.ZERO).transform = Transform3D(Basis.from_scale(Vector3(1.20, 1.20, 1)), (f.at as Vector3) * Vector3(-.20, -.20, 0) + Vector3(0, 0, .012)) # the housing went clear with the windows
		sides.append({view = v, eye = c, glass = _part(f.mesh, mt, Vector3.ZERO), at = f.at + Vector3(sd * .06, 0, -.03), turn = Vector3(sd * .16, -.07, -1.0), size = f.size, area = f.area})

func _view(v: SubViewport, c: Camera3D, size: Vector2i, fov: float) -> void:
	v.size = size; v.render_target_update_mode = SubViewport.UPDATE_DISABLED; v.positional_shadow_atlas_size = 0; v.mesh_lod_threshold = 10.0; v.use_occlusion_culling = false; add_child(v); v.add_child(c)
	c.keep_aspect = Camera3D.KEEP_WIDTH; c.fov = fov; c.near = .3; c.far = 700; c.cull_mask = 0xFFFFF ^ 2; c.current = true

## The glass of an outer mirror is a part of the car model that nobody marked. It is the largest nearly flat piece that looks back, on the outermost thing
## beside the driver above the sill. Its own triangles carry the picture, so it fits whatever the shape and the angle of the housing.
func _find_glass(sd: float, low: float) -> Dictionary:
	var P := PackedVector3Array(); var L := PackedFloat32Array() # corners of the triangles in the space of the mirror, and how likely their material is
	for mi: MeshInstance3D in car.body.find_children("*", "MeshInstance3D", true, false) + ([car.body] if car.body is MeshInstance3D else []):
		var rel := car.global_transform.affine_inverse() * mi.global_transform
		for i in mi.mesh.get_surface_count():
			var A := mi.mesh.surface_get_arrays(i); var V: PackedVector3Array = rel * (A[Mesh.ARRAY_VERTEX] as PackedVector3Array); var I: PackedInt32Array = A[Mesh.ARRAY_INDEX] if A[Mesh.ARRAY_INDEX] else PackedInt32Array(range(V.size())); var ok := PackedByteArray(); ok.resize(V.size()); var any := false
			for k in V.size():
				var q := V[k]; if q.x * sd > .74 and q.y > low - .12 and q.y < eye.y + .20 and q.z > eye.z + .05 and q.z < eye.z + 1.25: ok[k] = 1; any = true
			if not any: continue
			var mt := mi.get_active_material(i); var n := mt.resource_name.to_lower() if mt else ""; var like := 2.0 if "glass" in n or "chrome" in n or "mirror" in n else 1.0
			for k in range(0, I.size(), 3):
				if ok[I[k]] and ok[I[k + 1]] and ok[I[k + 2]]: P.append(V[I[k]]); P.append(V[I[k + 1]]); P.append(V[I[k + 2]]); L.append(like)
	var wide := 0.0; var floor_ := low + .02
	for q in P: if q.y > floor_: wide = maxf(wide, q.x * sd)
	var T := [] # triangles that look back: [area, normal, centre, number, weight]
	for k in L.size():
		var a := P[k * 3]; var c := (P[k * 3 + 1] - a).cross(P[k * 3 + 2] - a); var ar := c.length() * .5; if ar < 1e-7: continue
		var n := c / (ar * 2.0); if n.z > 0: n = -n
		var o := (a + P[k * 3 + 1] + P[k * 3 + 2]) / 3.0; if n.z < -.80 and o.x * sd > wide - .27: T.append([ar, n, o, k, L[k]])
	T.sort_custom(func(a: Array, b: Array) -> bool: return a[0] * a[4] > b[0] * b[4])
	var best := []; var top := 0.0
	for s in mini(T.size(), 24):
		var got := []; var sum := 0.0
		for q: Array in T: if (q[1] as Vector3).dot(T[s][1]) > .975 and absf((q[2] - T[s][2]).dot(T[s][1])) < .007 and (q[2] as Vector3).distance_to(T[s][2]) < .20: got.append(q); sum += q[0] * q[4]
		if sum > top: top = sum; best = got
	if best.is_empty(): return {}
	var n := Vector3.ZERO; var area := 0.0
	for q: Array in best: n += q[1] * q[0]; area += q[0]
	n = n.normalized(); var x := Vector3.UP.cross(n).normalized(); var y := n.cross(x); var lo := Vector2(1e9, 1e9); var hi := -lo
	for q: Array in best: for j in 3: var u := P[q[3] * 3 + j]; var w := Vector2(u.dot(x), u.dot(y)); lo = lo.min(w); hi = hi.max(w)
	var size := hi - lo; if area < .006 or size.x < .08 or size.y < .05 or size.x > .36 or size.y > .30: return {}
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Array in best: for j in 3: var u := P[q[3] * 3 + j]; st.set_uv(Vector2((u.dot(x) - lo.x) / size.x, 1.0 - (u.dot(y) - lo.y) / size.y)); st.add_vertex(u + n * .003)
	return {mesh = st.commit(), at = x * (lo.x + hi.x) * .5 + y * (lo.y + hi.y) * .5 + n * (best[0][2] as Vector3).dot(n), size = size, area = area, normal = n}

var plates: Array[ShaderMaterial] = [] # every mirror glass
func _glass(size: Vector2, at: Vector3, rot: Vector3, off: float) -> void:
	var q := QuadMesh.new(); q.size = size; var m := ShaderMaterial.new(); m.shader = load("res://shaders/mirror.gdshader"); m.set_shader_parameter("rear", rear.get_texture()); m.set_shader_parameter("shape", size); plates.append(m); var b := Basis.from_euler(rot); _part(q, m, at - b.z * off, (b * Basis(Vector3.UP, PI)).get_euler())

func _process(_dt: float) -> void:
	if not visible: return
	# the mirrors take turns, one small picture every other frame, and only those in sight
	if Engine.get_process_frames() % 2 == 0:
		var t := car.get_global_transform_interpolated(); var cam := get_viewport().get_camera_3d(); var seen := sides.filter(func(s: Dictionary) -> bool: return cam != null and (t * (s.at as Vector3) - cam.global_position).normalized().dot(-cam.global_basis.z) > .48); turn_ = (turn_ + 1) % (1 + seen.size())
		if turn_ == 0: var from := t * Vector3(0, eye.y + .05, -1.2); back.look_at_from_position(from, from - t.basis.z * 10.0 + t.basis.y * -.35, t.basis.y); rear.render_target_update_mode = SubViewport.UPDATE_ONCE
		else: var s: Dictionary = seen[turn_ - 1]; var from: Vector3 = t * s.at; (s.eye as Camera3D).look_at_from_position(from, from + t.basis * (s.turn as Vector3), t.basis.y); s.view.render_target_update_mode = SubViewport.UPDATE_ONCE
		if back.environment: for k: String in ["fog_enabled", "fog_density", "fog_light_color", "fog_light_energy", "fog_sky_affect", "ambient_light_sky_contribution", "ambient_light_energy", "ambient_light_color", "background_energy_multiplier", "tonemap_exposure"]: back.environment.set(k, car.weather.env.get(k))
		for m in plates: m.set_shader_parameter("gain", 1.0 / maxf(car.weather.env.tonemap_exposure, .1) if back.environment else 1.0)
	fill.light_energy = .03 + .45 * clampf(car.weather.sun.light_energy, 0, 1)
	if rim == null: return
	rim.rotation.z = -(car.steer + car.kick) * 15.0; var kmh := absf(car.speed) * 3.6; var day: float = clampf(car.weather.sun.light_energy * .5, 0, 1) * (1.0 - car.weather.under * .5); var rev: float = car.engine * 9.549 / (float(car.motor.red) * 1.12)
	if dials.size() == 1: dials[0].set_shader_parameter("value", rev * 7.8 / 9.0 * 1.12)
	else: dials[0].set_shader_parameter("value", rev * 5.6 / 7.0 * 1.12); dials[1].set_shader_parameter("value", kmh / 200.0)
	for d in dials: d.set_shader_parameter("day", day)
	digits.text = "%d" % int(kmh); gear_l.text = "R" if car.gear < 0 else "P" if car.parked else "N" if car.gear == 0 else str(car.gear)
	if navi: var p := car.global_position; var z := car.global_basis.z; navi.set_shader_parameter("at", Vector2(p.x, p.z)); navi.set_shader_parameter("ahead", Vector2(z.x, z.z).normalized()); navi.set_shader_parameter("day", day)
