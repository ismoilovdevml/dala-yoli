class_name Cockpit
extends Node3D
## Dashboard, steering wheel, dials and door trim for the cabin camera. The car models are empty shells, so this is drawn only from inside.

## Per car: base of the windscreen (height, distance ahead), its top edge (height, distance ahead), in metres before the lift.
const SCREEN := {"m4": [1.01, .92, 1.32, .35], "porsche": [.89, .88, 1.20, .25], "mustang": [.93, .80, 1.24, .19], "cobra": [.91, .21, 1.13, .01], "hummer": [1.34, 1.11, 1.75, .80], "jeep41": [1.31, .54, 1.73, .25], "lc250": [1.30, 1.02, 1.77, .55], "lc300vx": [1.35, 1.10, 1.79, .48], "runner06": [1.32, 1.01, 1.76, .40], "rubicon": [1.31, .44, 1.76, .10], "challenger": [.93, 1.16, 1.31, .40], "huracan": [.70, 1.33, 1.01, .56], "lc300": [1.35, 1.09, 1.82, .38], "lc200": [1.23, 1.19, 1.72, .52], "lc70": [1.33, .52, 1.84, .22], "tacoma": [1.15, 1.35, 1.63, .77], "hilux": [1.27, 1.39, 1.70, .66], "runner4": [1.15, 1.2, 1.64, .62], "raptor": [1.19, 1.45, 1.655, .75], "ranger": [1.27, 1.50, 1.72, .72], "bronco": [1.36, .95, 1.76, .50], "wrangler": [1.31, .44, 1.76, .10], "def110": [1.46, .87, 1.98, .42], "defender": [1.30, 1.14, 1.78, .66], "rock-crawler": [1.16, .65, 1.75, .30], "desert-prerunner": [1.18, .80, 1.86, .15]}
## Windows of these models use a material that is not called glass.
const PANES := {"lc70": "Trim_3", "ranger": "Trim_2"}
## Seats that do not follow from the windscreen.
const EYE := {"cobra": Vector3(.33, 1.04, -.60), "huracan": Vector3(.36, .90, -.06)}
var eye := Vector3.ZERO
var rear: SubViewport       # what the mirrors show
var back := Camera3D.new()
var plates := 0
var seen := []             # tests: size and place of what was taken for a mirror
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
	s.free(); var m := _cloth(TONES.get(c.look, TONES[""])); _mirrors(top, low, kit.Mirror, m)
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
func _mirrors(top: float, low: float, shell: Mesh, m: Dictionary) -> void:
	rear = SubViewport.new(); rear.size = Vector2i(640, 188); rear.render_target_update_mode = SubViewport.UPDATE_DISABLED; rear.positional_shadow_atlas_size = 0; rear.mesh_lod_threshold = 10.0; rear.scaling_3d_scale = 1.0; rear.use_occlusion_culling = false; add_child(rear); rear.add_child(back)
	back.keep_aspect = Camera3D.KEEP_WIDTH; back.fov = 96; back.near = .3; back.far = 700; back.cull_mask = 0xFFFFF ^ 2; back.current = true
	var e: Environment = car.weather.env.duplicate() if "env" in car.weather and car.weather.env is Environment else null
	if e: e.volumetric_fog_enabled = false; e.ssao_enabled = false; e.ssil_enabled = false; e.ssr_enabled = false; e.sdfgi_enabled = false; e.glow_enabled = false; back.environment = e
	plates = 1; var turn := Vector3(.10, .20, 0); var hang: Vector3 = Vector3(0, minf(top - .085, eye.y + .15), eye.z + .52); _hang({m = shell}, "m", Transform3D(Basis.from_euler(turn), hang), m); _glass(Vector2(.226, .060), hang, turn, Vector2(.30, .70), .0075)
	for sd: float in [1.0, -1.0]:
		var P: Array[Vector3] = []; var wide := 0.0
		for mi: MeshInstance3D in car.body.find_children("*", "MeshInstance3D", true, false) + ([car.body] if car.body is MeshInstance3D else []):
			var rel := car.global_transform.affine_inverse() * mi.global_transform
			for i in mi.mesh.get_surface_count():
				for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var q := rel * v; if q.x * sd > .80 and q.y > eye.y - .40 and q.y < eye.y + .16 and q.z > eye.z + .05 and q.z < eye.z + 1.25 and q.y > low - .10: P.append(q); wide = maxf(wide, q.x * sd)
		var box := AABB()
		for step in 5: # raise the lower limit until only the housing is left, not the fender under it
			var floor_ := low - .10 + step * .07; var Q := P.filter(func(q: Vector3) -> bool: return q.y > floor_); if Q.size() < 12: break
			wide = 0.0; for q: Vector3 in Q: wide = maxf(wide, q.x * sd)
			box = _around(Q.filter(func(q: Vector3) -> bool: return q.x * sd > wide - .12)); if box.size.y > .05 and box.size.y < .34 and box.size.z < .30: break
		seen.append([P.size(), box.position.snappedf(.01), box.size.snappedf(.01)]); if box.size.y < .05 or box.size.y > .34 or box.size.z > .30: continue
		var near := box.grow(.012); var full := _around(P.filter(func(q: Vector3) -> bool: return q.x * sd > maxf(wide - .25, .83) and q.y > near.position.y and q.y < near.end.y and q.z > near.position.z - .05 and q.z < near.end.z))
		seen[-1].append([full.position.snappedf(.01), full.size.snappedf(.01), eye]); plates += 1; _glass(Vector2(clampf(full.size.x * .80, .10, .20), clampf(box.size.y * .74, .07, .20)), Vector3(full.get_center().x + sd * .012, box.get_center().y, full.position.z), Vector3(0, .10 * sd, 0), Vector2(.60, .98) if sd > 0 else Vector2(.02, .40), .018)

func _around(a: Array) -> AABB:
	var b := AABB(a[0], Vector3.ZERO) if a.size() > 0 else AABB()
	for q: Vector3 in a: b = b.expand(q)
	return b

func _glass(size: Vector2, at: Vector3, rot: Vector3, part: Vector2, off: float) -> void:
	var q := QuadMesh.new(); q.size = size; var m := ShaderMaterial.new(); m.shader = load("res://shaders/mirror.gdshader"); m.set_shader_parameter("rear", rear.get_texture()); m.set_shader_parameter("part", part); m.set_shader_parameter("shape", size); var b := Basis.from_euler(rot); _part(q, m, at - b.z * off, (b * Basis(Vector3.UP, PI)).get_euler())

func _process(_dt: float) -> void:
	if not visible: return
	if plates > 0 and Engine.get_process_frames() % 3 == 0: # one small picture for all three mirrors, every third frame
		var t := car.get_global_transform_interpolated(); var from := t * Vector3(0, eye.y + .05, -1.2); back.look_at_from_position(from, from - t.basis.z * 10.0 + t.basis.y * -.35, t.basis.y); rear.render_target_update_mode = SubViewport.UPDATE_ONCE
		if back.environment: for k: String in ["fog_enabled", "fog_density", "fog_light_color", "fog_light_energy", "fog_sky_affect", "ambient_light_sky_contribution", "ambient_light_energy", "ambient_light_color", "background_energy_multiplier"]: back.environment.set(k, car.weather.env.get(k))
	fill.light_energy = .03 + .45 * clampf(car.weather.sun.light_energy, 0, 1)
	if rim == null: return
	rim.rotation.z = -(car.steer + car.kick) * 15.0; var kmh := absf(car.speed) * 3.6; var day: float = clampf(car.weather.sun.light_energy * .5, 0, 1) * (1.0 - car.weather.under * .5); var rev: float = car.engine * 9.549 / (float(car.motor.red) * 1.12)
	if dials.size() == 1: dials[0].set_shader_parameter("value", rev * 7.8 / 9.0 * 1.12)
	else: dials[0].set_shader_parameter("value", rev * 5.6 / 7.0 * 1.12); dials[1].set_shader_parameter("value", kmh / 200.0)
	for d in dials: d.set_shader_parameter("day", day)
	digits.text = "%d" % int(kmh); gear_l.text = "R" if car.gear < 0 else "P" if car.parked else "N" if car.gear == 0 else str(car.gear)
	if navi: var p := car.global_position; var z := car.global_basis.z; navi.set_shader_parameter("at", Vector2(p.x, p.z)); navi.set_shader_parameter("ahead", Vector2(z.x, z.z).normalized()); navi.set_shader_parameter("day", day)
