class_name Weather extends Node3D
## Sun, moon, sky, moving clouds, seasons, rain, snow and lightning.

const SEASONS := ["Bahor", "Yoz", "Kuz", "Qish"]
const KINDS := ["Ochiq", "Bulutli", "Yomg'ir", "Momaqaldiroq", "Tuman", "Kuchli shamol", "Tornado"]
var hour := 17.4
var day_minutes := 24.0      # real minutes per game day
var season := 1
var kind := 0
var rain := 0.0
var snow := 0.0              # lying snow, 0..1
var snowfall := 0.0
var wetness := 0.0
var cover := .42
var storm := 0.0
var fog := 0.0
var wind := 1.0
var drift := Vector2.ZERO
var world: World
var flow := false           # time passes on its own only if the player asks for it
var night := 0.0
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var flash := 0.0
var snow_glare := 0.0        # eyes stop down when surrounded by snow
var eye := Vector3.ZERO
var rain_fx: GPUParticles3D
var snow_fx: GPUParticles3D
var s_mix := Vector4(0, 1, 0, 0)
signal thunder(delay: float)
var twister := Node3D.new()
var twist := 0.0             # 0 no tornado, 1 full strength
var twist_mats: Array[ShaderMaterial] = []
var twist_dust: GPUParticles3D
var twist_goal := Vector3.ZERO
var ground := Callable()     # terrain height, set by the game
var leaf_fx: GPUParticles3D

func build() -> void:
	var im: Array[Image] = []; var b := FileAccess.get_file_as_bytes("res://assets/world/cloud.bin"); var n := 96
	for i in n: im.append(Image.create_from_data(n, n, false, Image.FORMAT_R8, b.slice(i * n * n, (i + 1) * n * n)))
	var t3 := ImageTexture3D.new(); t3.create(Image.FORMAT_R8, n, n, n, false, im)
	sky_mat.shader = load("res://shaders/sky.gdshader"); sky_mat.set_shader_parameter("noise", t3)
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_64 if OS.has_feature("web") else Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 8.0; env.set("tonemap_agx_contrast", 1.45)
	env.ssao_enabled = true; env.ssao_radius = 1.6; env.ssao_intensity = 2.4; env.ssao_power = 1.4; env.ssil_enabled = false
	env.sdfgi_enabled = false
	env.glow_enabled = true; env.glow_intensity = .35; env.glow_bloom = .02; env.glow_hdr_threshold = 1.3; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_aerial_perspective = .55; env.fog_sky_affect = 0.0; env.fog_sun_scatter = .08
	env.volumetric_fog_enabled = true; env.volumetric_fog_length = 180; env.volumetric_fog_density = .002; env.volumetric_fog_anisotropy = .6; env.volumetric_fog_sky_affect = 0.0; env.volumetric_fog_ambient_inject = .25
	env.adjustment_enabled = true; env.adjustment_contrast = 1.06; env.adjustment_saturation = 1.12
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 420; sun.directional_shadow_split_1 = .035; sun.directional_shadow_split_2 = .12; sun.directional_shadow_split_3 = .36; sun.directional_shadow_blend_splits = true; sun.directional_shadow_fade_start = .85
	sun.light_angular_distance = .5; sun.shadow_bias = .04; sun.shadow_normal_bias = 1.4; add_child(sun)
	moon.light_color = Color(.55, .68, 1.0); moon.shadow_enabled = false; moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY; add_child(moon)
	rain_fx = _fall(9000, Vector3(17, 9, 17), .62, Vector2(.016, .85), 26.0, Color(.72, .78, .85, .22), false); snow_fx = _fall(9000, Vector3(20, 9, 20), 7.0, Vector2(.028, .028), 2.0, Color(1, 1, 1, .9), true); _twister()
	leaf_fx = _fall(420, Vector3(26, 7, 26), 4.0, Vector2(.085, .05), 9.0, Color(.36, .27, .10, 1), true); var lm := leaf_fx.process_material as ParticleProcessMaterial; lm.direction = Vector3(1, -.08, .45); lm.spread = 16; lm.angle_min = -180; lm.angle_max = 180; lm.angular_velocity_min = -500; lm.angular_velocity_max = 500; ((leaf_fx.draw_pass_1 as QuadMesh).material as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

func _fall(n: int, box: Vector3, life: float, size: Vector2, v: float, c: Color, flakes: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = n; p.lifetime = life; p.preprocess = life; p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 80, 80)); p.local_coords = false; p.emitting = false; p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = box; m.direction = Vector3(.12, -1, .05); m.spread = 14.0 if flakes else 1.5; m.initial_velocity_min = v * .85; m.initial_velocity_max = v * 1.1; m.gravity = Vector3.ZERO
	if flakes: m.turbulence_enabled = true; m.turbulence_noise_strength = .5; m.turbulence_noise_scale = 3.0
	p.process_material = m; var q := QuadMesh.new(); q.size = size; var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if flakes else BaseMaterial3D.SHADING_MODE_UNSHADED; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = c; s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if flakes else BaseMaterial3D.BILLBOARD_FIXED_Y; s.disable_receive_shadows = true
	if flakes: # soft round flakes instead of squares
		var gr := Gradient.new(); gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)]); gr.offsets = PackedFloat32Array([.25, 1]); var gt := GradientTexture2D.new(); gt.gradient = gr; gt.width = 32; gt.height = 32; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(.5, .5); gt.fill_to = Vector2(.5, 0); s.albedo_texture = gt; s.proximity_fade_enabled = true; s.proximity_fade_distance = .3
	q.material = s; p.draw_pass_1 = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(p); return p

func _twister() -> void:
	add_child(twister); twister.visible = false
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var H := 460.0; var R := 56; var S := 40
	for j in R + 1: for i in S: var a := TAU * i / S; v.append(Vector3(cos(a), float(j) / R * H, sin(a))); uv.append(Vector2(0, float(j) / R))
	for j in R: for i in S: var k := (i + 1) % S; ix.append_array([j * S + i, j * S + k, j * S + S + k, j * S + i, j * S + S + k, j * S + S + i])
	var ar := []; ar.resize(Mesh.ARRAY_MAX); ar[Mesh.ARRAY_VERTEX] = v; ar[Mesh.ARRAY_TEX_UV] = uv; ar[Mesh.ARRAY_NORMAL] = v.duplicate(); ar[Mesh.ARRAY_INDEX] = ix
	for l in 2:
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar); var o := MeshInstance3D.new(); o.mesh = m; o.custom_aabb = AABB(Vector3(-230, -5, -230), Vector3(460, 500, 460)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := ShaderMaterial.new(); q.shader = load("res://shaders/twister.gdshader"); q.set_shader_parameter("spin", 2.6 - l * .7); q.set_shader_parameter("shell", float(l)); q.render_priority = l; o.material_override = q; twister.add_child(o); twist_mats.append(q)
	var p := GPUParticles3D.new(); p.amount = 420; p.lifetime = 3.6; p.visibility_aabb = AABB(Vector3(-140, -10, -140), Vector3(280, 160, 280)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.local_coords = true
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING; pm.emission_ring_axis = Vector3.UP; pm.emission_ring_radius = 34; pm.emission_ring_inner_radius = 8; pm.emission_ring_height = 3; pm.direction = Vector3.UP; pm.spread = 40; pm.initial_velocity_min = 6; pm.initial_velocity_max = 22; pm.gravity = Vector3(0, -2, 0); pm.orbit_velocity_min = .25; pm.orbit_velocity_max = .5; pm.scale_min = .6; pm.scale_max = 1.8; pm.angle_min = -180; pm.angle_max = 180
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0, .2, 1]); gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, .5), Color(1, 1, 1, 0)]); var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt; pm.color = Color(.34, .28, .21)
	var q := QuadMesh.new(); q.size = Vector2(17, 17); var sm := StandardMaterial3D.new(); sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.vertex_color_use_as_albedo = true; sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.roughness = 1; var rg := Gradient.new(); rg.colors = PackedColorArray([Color(1, 1, 1, .8), Color(1, 1, 1, 0)]); var rt := GradientTexture2D.new(); rt.gradient = rg; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(.5, .5); rt.fill_to = Vector2(1, .5); sm.albedo_texture = rt; q.material = sm
	p.process_material = pm; p.draw_pass_1 = q; twister.add_child(p); twist_dust = p

## The tornado wanders between 230 and 900 m from the player: close enough to feel, never chasing.
func _twist(dt: float) -> void:
	twist = move_toward(twist, 1.0 if kind == 6 else 0.0, dt * .22); twister.visible = twist > .02; twist_dust.emitting = twist > .3
	if not twister.visible: return
	var at := twister.global_position; var flat := Vector3(eye.x, 0, eye.z); var here := Vector3(at.x, 0, at.z)
	if at == Vector3.ZERO or here.distance_to(flat) > 1300.0: var a := randf() * TAU; here = flat + Vector3(cos(a), 0, sin(a)) * 620.0; twist_goal = here
	if here.distance_to(twist_goal) < 20.0 or twist_goal.distance_to(flat) < 230.0: var a := randf() * TAU; twist_goal = flat + Vector3(cos(a), 0, sin(a)) * randf_range(260, 800)
	here = here.move_toward(twist_goal, dt * 13.0); here.y = maxf(ground.call(here.x, here.z), 0.0) - 1.0 if ground.is_valid() else 0.0; twister.global_position = here; clock += dt
	for m in twist_mats: m.set_shader_parameter("now", clock); m.set_shader_parameter("grow", twist)
var clock := 0.0
## Push of the storm on a body at p, m/s2: tangential and inwards near the funnel, plus the gale everywhere.
func push(p: Vector3) -> Vector3:
	var o := Vector3.ZERO
	if wind > 2.2: o = Vector3(.8, 0, .35) * (wind - 2.2) * (.35 + .35 * sin(Time.get_ticks_msec() * .0011) * sin(Time.get_ticks_msec() * .00047))
	if twist > .1: var d := p - twister.global_position; d.y = 0; var r := d.length(); var k := twist * smoothstep(210.0, 35.0, r); o += (d.cross(Vector3.UP).normalized() * 5.5 - d.normalized() * 3.0) * k + Vector3.UP * 3.5 * k * k
	return o

func sun_dir(h: float) -> Vector3: # rises over the bay in the east, sets behind the snow range
	var a := (h - 6.0) / 12.0 * PI; var tilt := [.72, .95, .62, .42][season] as float
	return Vector3(cos(a), sin(a) * tilt, .55 * absf(sin(a)) + .12).normalized()

func jump() -> void: # settle everything at once (menu choices, tests)
	for i in 400: _settle(.25)

func _settle(dt: float) -> void:
	var t := 1.0 - exp(-dt * .5); var want := Vector4.ZERO; want[season] = 1.0; s_mix = s_mix.lerp(want, t); var wet: float = [0.0, 0.0, .75, 1.0, 0.0, 0.0, .12][kind]; var cold := season == 3
	rain = lerpf(rain, 0.0 if cold else wet, t); snowfall = lerpf(snowfall, wet if cold else 0.0, t); cover = lerpf(cover, [.40, .68, .86, .98, .62, .66, .97][kind], t); storm = lerpf(storm, [0.0, .12, .6, 1.0, .1, .16, .80][kind], t); fog = lerpf(fog, [0.0, .06, .35, .45, 1.0, .03, .10][kind], t); wind = lerpf(wind, [.8, 1.3, 1.8, 3.2, .35, 3.5, 3.4][kind], t)
	wetness = move_toward(wetness, rain, dt * (.05 if rain > wetness else .012)); snow = move_toward(snow, 1.0 if cold else 0.0, dt * (.03 if cold else .05))

func _process(dt: float) -> void:
	if flow: hour = fposmod(hour + dt * 24.0 / (day_minutes * 60.0), 24.0)
	_settle(dt); drift += Vector2(.8, .35) * wind * 26.0 * dt
	var sd := sun_dir(hour); var md := (Vector3(-sd.x, absf(sd.y) * .7 + .25, .5)).normalized(); night = smoothstep(.04, -.14, sd.y); var up := clampf(sd.y, 0, 1)
	sky_mat.set_shader_parameter("sun_dir", sd); sky_mat.set_shader_parameter("moon_dir", md); sky_mat.set_shader_parameter("cover", cover); sky_mat.set_shader_parameter("storm", storm); sky_mat.set_shader_parameter("drift", drift); _light(sd)
	sun.look_at_from_position(Vector3.ZERO, -sd, Vector3.UP if absf(sd.y) < .98 else Vector3.RIGHT); moon.look_at_from_position(Vector3.ZERO, -md)
	var warm := smoothstep(.0, .42, sd.y); var c := Color(1.0, .36, .12).lerp(Color(1.0, .72, .42), smoothstep(.0, .14, sd.y)).lerp(Color(1.0, .95, .88), warm); sun.light_color = c
	var veil := lerpf(1.0, .10, smoothstep(.45, .95, cover)); sun.light_energy = smoothstep(-.035, .10, sd.y) * lerpf(2.6, 3.7, warm) * veil + flash * 3.0; sun.visible = sun.light_energy > .002; sun.light_volumetric_fog_energy = lerpf(.3, 1.3, clampf(fog * 1.5 + (1.0 - warm) * .5, 0, 1))
	moon.light_energy = night * .85 * lerpf(1.0, .45, cover); moon.visible = moon.light_energy > .002
	# eyes adapt: brighter exposure at night, a little lower at noon
	env.tonemap_exposure = lerpf(lerpf(.86, .60, smoothstep(.0, .5, sd.y)), 2.6, night) * lerpf(1.0, 1.18, storm) * lerpf(1.0, .62, snow_glare * (1.0 - night) * smoothstep(.85, .4, cover)); env.ambient_light_energy = 1.0; env.ambient_light_sky_contribution = 1.0
	var haze := lerpf(.000050, .000085, 1.0 - warm); env.fog_sky_affect = fog * .93; env.volumetric_fog_sky_affect = fog; env.fog_density = haze + fog * fog * .010 + rain * .0007 + snowfall * .0022
	var day := Color(.58, .68, .80); var dusk := Color(.78, .52, .42); var fc := dusk.lerp(day, smoothstep(.02, .35, sd.y)).lerp(Color(.50, .54, .58), storm * .8).lerp(Color(.80, .84, .88), fog * smoothstep(.0, .3, sd.y) * .85); env.fog_aerial_perspective = .55 * (1.0 - fog); env.fog_light_color = fc; env.fog_light_energy = lerpf(.85, .012, night) * lerpf(1.0, 1.45, clampf(maxf(snowfall, rain) + fog * .5, 0, 1)) * lerpf(.55, 1.0, smoothstep(-.02, .3, sd.y)); var mist := smoothstep(4.6, 5.8, hour) * smoothstep(9.2, 7.2, hour) * lerpf(1.0, .15, clampf(wind - 1.0, 0, 1)); env.fog_height = eye.y - 5.0; env.fog_height_density = mist * .0022 + fog * .01 # morning mist lies in the valleys
	env.volumetric_fog_density = .0004 + fog * .014 + rain * .003 + (1.0 - warm) * (1.0 - night) * .0007; env.volumetric_fog_albedo = Color(.9, .93, 1)
	snow_glare = lerpf(snow_glare, maxf(snow, smoothstep(World.SNOW_LINE - 25.0, World.SNOW_LINE + 40.0, eye.y)), 1.0 - exp(-dt * 1.2)); flash = maxf(flash - dt * 5.0, 0)
	if storm > .85 and randf() < dt * .09: flash = 1.0 + randf(); thunder.emit(randf_range(.4, 3.0))
	if world: world.wind = wind
	_twist(dt); var lf := World.ss(1.9, 3.4, wind) * (1.0 - snow) * (.35 if season == 1 else 1.0)
	for f in [[rain_fx, rain], [snow_fx, snowfall], [leaf_fx, lf]]: f[0].emitting = f[1] > .03; f[0].amount_ratio = clampf(f[1], .02, 1); f[0].global_position = eye + Vector3(0, 7.5, 0)
	var tw := twister.global_position; RenderingServer.global_shader_parameter_set("twister_at", Vector4(tw.x, tw.z, twist if twister.visible else 0.0, 0))
	for g in [["wind", wind], ["snow_cover", snow], ["rain_wet", wetness], ["spring", s_mix.x], ["autumn", s_mix.z], ["winter", s_mix.w]]: RenderingServer.global_shader_parameter_set(g[0], g[1])

## CPU copy of the shader's sunlight transmittance, for values that are the same for every sky pixel.
func _through(h0: float, y: float, sd: Vector3) -> Vector3:
	var o := Vector2(0, 6360e3 + h0 + y); var b := o.y * sd.y; var c := o.y * o.y - 6420e3 * 6420e3; var t := (-b + sqrt(b * b - c)) / 6.0; var r := 0.0; var m := 0.0; var side := sqrt(maxf(1.0 - sd.y * sd.y, 0))
	for i in 6:
		var k := (i + .5) * t; var h := Vector2(side * k, o.y + sd.y * k).length() - 6360e3
		if h < -20000.0: return Vector3.ZERO
		h = maxf(h, 0); r += exp(-h / 8000.0) * t; m += exp(-h / 1200.0) * t
	return Vector3(exp(-(5.8e-6 * r + 8.8e-6 * m) - .65e-6 * r * 1.05), exp(-(13.5e-6 * r + 8.8e-6 * m) - 1.88e-6 * r * 1.05), exp(-(33.1e-6 * r + 8.8e-6 * m) - .085e-6 * r * 1.05))

func _light(sd: Vector3) -> void:
	sky_mat.set_shader_parameter("cloud_light", _through(2600, 0, sd) * 20.0 * smoothstep(-.09, .02, sd.y) + Vector3(.02, .028, .045) * smoothstep(0.0, -.12, sd.y))
	var z := Vector3(.10, .22, .52) * smoothstep(-.14, .55, sd.y) * 1.6 + Vector3(.0050, .0085, .0170) * night; sky_mat.set_shader_parameter("zenith", z)

func label() -> String: return "%02d:%02d  ·  %s  ·  %s" % [int(hour), int(fmod(hour, 1.0) * 60), SEASONS[season], "Qor" if season == 3 and kind in [2, 3] else KINDS[kind]]
