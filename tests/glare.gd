extends Node
## OFFROAD_TEST=glare : the same backlit view with one effect switched off at a time.
var g: Node
func _ready() -> void:
	var s: Vector3 = g.world.poi("start"); g.hud.root.visible = false; g.fixed = true; g.car.auto_input = true; g.weather.hour = 16.4; g.weather.day_minutes = 1e9; g.weather.kind = 0; g.weather.jump(); g.cam.fov = 45
	g.car.place(s, .7)
	for i in 60: await get_tree().process_frame
	var t: Transform3D = g.car.global_transform; g.cam.look_at_from_position(t * Vector3(4.6, 1.5, 5.6), t * Vector3(2.5, .75, .1)); g.weather.set_process(false); var e: Environment = g.weather.env
	for n: String in ["all", "volfog", "fog", "glow", "ssao", "sun"]:
		var keep := [e.volumetric_fog_enabled, e.fog_enabled, e.glow_enabled, e.ssao_enabled, g.weather.sun.visible]
		match n:
			"volfog": e.volumetric_fog_enabled = false
			"fog": e.fog_enabled = false
			"glow": e.glow_enabled = false
			"ssao": e.ssao_enabled = false
			"sun": g.weather.sun.visible = false
		for i in 25: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/glare_%s.jpg" % [OS.get_environment("OUT"), n], .9)
		e.volumetric_fog_enabled = keep[0]; e.fog_enabled = keep[1]; e.glow_enabled = keep[2]; e.ssao_enabled = keep[3]; g.weather.sun.visible = keep[4]
	get_tree().quit()
