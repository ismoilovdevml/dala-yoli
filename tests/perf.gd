extends Node
## OFFROAD_TEST=perf : GPU cost of each feature. Each one is switched off alone, measured, and restored.
## Frames with a GPU time of 0 are skipped: the window was hidden and nothing was drawn.
var g: Node
var vp: RID
func _t() -> float:
	for i in 6: await get_tree().process_frame
	var a: Array[float] = []; var guard := 0
	while a.size() < 8 and guard < 400:
		await get_tree().process_frame; guard += 1; var x := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		if x > .1: a.append(x)
	a.sort(); return a[a.size() / 2] if a.size() > 0 else -1.0
func _off(n: String, off: Callable, on: Callable) -> void:
	off.call(); var x := await _t(); var pr := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6; on.call(); print("KM without %-14s %5.1f ms  %.2fM prims" % [n, x, pr])
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; vp = get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var s: Vector3 = g.world.poi("start"); var p := s + Vector3(-7, 2.4, -8); g.weather.hour = 16.6; g.weather.day_minutes = 1e9; g.weather.kind = 0; g.weather.jump(); g.cam.fov = 58; g.cam.look_at_from_position(p, s + Vector3(4, 1, 4)); g.world.stream(p, 1 << 30)
	for i in 30: await get_tree().process_frame
	var e: Environment = g.weather.env; var v := get_viewport(); var sun: DirectionalLight3D = g.weather.sun; print("KM base %.1f ms  scale %.2f mode %d" % [await _t(), v.scaling_3d_scale, v.scaling_3d_mode])
	await _off("volfog", func() -> void: e.volumetric_fog_enabled = false, func() -> void: e.volumetric_fog_enabled = true)
	await _off("ssao", func() -> void: e.ssao_enabled = false, func() -> void: e.ssao_enabled = true)
	await _off("glow", func() -> void: e.glow_enabled = false, func() -> void: e.glow_enabled = true)
	await _off("sun shadow", func() -> void: sun.shadow_enabled = false, func() -> void: sun.shadow_enabled = true)
	var sky := e.sky; await _off("sky", func() -> void: e.sky = null; e.background_mode = Environment.BG_COLOR, func() -> void: e.sky = sky; e.background_mode = Environment.BG_SKY)
	var md := v.scaling_3d_mode; await _off("metalfx", func() -> void: v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR, func() -> void: v.scaling_3d_mode = md)
	var sc := v.scaling_3d_scale; await _off("half pixels", func() -> void: v.scaling_3d_scale = sc * .7, func() -> void: v.scaling_3d_scale = sc)
	if OS.has_environment("TRY"): # candidate savings
		var ma := v.mesh_lod_threshold
		for x in [2.0, 4.0, 8.0]: await _off("(lod thr %.0f)" % x, func() -> void: v.mesh_lod_threshold = x, func() -> void: v.mesh_lod_threshold = ma)
		await _off("(2 splits)", func() -> void: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, func() -> void: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
		await _off("(no blend)", func() -> void: sun.directional_shadow_blend_splits = false, func() -> void: sun.directional_shadow_blend_splits = true)
		await _off("(no car)", func() -> void: g.car.visible = false, func() -> void: g.car.visible = true)
		await _off("(no probe)", func() -> void: g.probe.visible = false, func() -> void: g.probe.visible = true)
		await _off("(sky once)", func() -> void: sky.process_mode = Sky.PROCESS_MODE_QUALITY, func() -> void: sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL)
		await _off("(glow+ssao+fog)", func() -> void: e.glow_enabled = false; e.ssao_enabled = false; e.volumetric_fog_enabled = false, func() -> void: e.glow_enabled = true; e.ssao_enabled = true; e.volumetric_fog_enabled = true)
		await _off("(msaa2 spatial)", func() -> void: v.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL; v.msaa_3d = Viewport.MSAA_2X, func() -> void: v.scaling_3d_mode = md; v.msaa_3d = Viewport.MSAA_DISABLED)
		await _off("(quarter pixels)", func() -> void: v.scaling_3d_scale = .34, func() -> void: v.scaling_3d_scale = sc)
		get_tree().quit(); return
	if OS.has_environment("FLOOR"): # what is left when nearly everything is off, and what each upscaler costs on top
		var all := func(on: bool) -> void:
			for n in [g.world, g.fx, g.life, g.car]: n.visible = on
		await _off("whole world", func() -> void: all.call(false), func() -> void: all.call(true))
		await _off("world+mfx", func() -> void: all.call(false); v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR, func() -> void: all.call(true); v.scaling_3d_mode = md)
		await _off("world+mfx+env", func() -> void: all.call(false); v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; e.volumetric_fog_enabled = false; e.ssao_enabled = false; e.glow_enabled = false; e.sky = null; e.background_mode = Environment.BG_COLOR, func() -> void: all.call(true); v.scaling_3d_mode = md; e.volumetric_fog_enabled = true; e.ssao_enabled = true; e.glow_enabled = true; e.sky = sky; e.background_mode = Environment.BG_SKY)
		for m in [[Viewport.SCALING_3D_MODE_METALFX_SPATIAL, false], [Viewport.SCALING_3D_MODE_METALFX_SPATIAL, true], [Viewport.SCALING_3D_MODE_FSR2, false], [Viewport.SCALING_3D_MODE_BILINEAR, true]]: await _off("-> mode %d taa %s" % m, func() -> void: v.scaling_3d_mode = m[0]; v.use_taa = m[1], func() -> void: v.use_taa = false; v.scaling_3d_mode = md)
		var fol: Array = g.world.get_children().filter(func(c: Node) -> bool: return c is MultiMeshInstance3D and c.material_override == null)
		await _off("tree shadows", func() -> void: for c in fol: c.cast_shadow = 0, func() -> void: for c in fol: c.cast_shadow = 1)
		get_tree().quit(); return
	var by := {}
	for c in g.world.get_children():
		if not c is GeometryInstance3D: continue
		var k := "terrain/other"; var m: Material = c.material_override
		if m == null and c is MultiMeshInstance3D: m = c.multimesh.mesh.surface_get_material(c.multimesh.mesh.get_surface_count() - 1)
		if m is ShaderMaterial: k = m.shader.resource_path.get_file().get_basename() + (":" + str(c.multimesh.mesh.get_surface_count()) + ":" + str(int(c.multimesh.mesh.get_aabb().size.y * 2)) if k != "x" and c is MultiMeshInstance3D else "")
		if not by.has(k): by[k] = []
		by[k].append(c)
	for k: String in by:
		var l: Array = by[k]; await _off(k, func() -> void: for c in l: c.visible = false, func() -> void: for c in l: c.visible = true)
	for n in [g.fx, g.life, g.car]: await _off(n.get_script().get_global_name(), func() -> void: n.visible = false, func() -> void: n.visible = true)
	print("KM base again %.1f ms" % await _t()); get_tree().quit()
