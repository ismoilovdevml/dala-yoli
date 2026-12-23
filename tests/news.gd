extends Node
## OFFROAD_TEST=news [OUT=<dir>] : the notice of a new release, key U and every state of the update page, with a stand-in release (nothing is downloaded).
var g: Node
var bad := 0
func _ready() -> void: process_mode = PROCESS_MODE_ALWAYS; call_deferred("_run")
func _ok(n: String, b: bool) -> void: bad += 0 if b else 1; print("KM %s %s" % ["ok  " if b else "FAIL", n])
func _tap(k: Key) -> void:
	for on in [true, false]: var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = on; Input.parse_input_event(e)
	for i in 6: await get_tree().process_frame
func _run() -> void:
	var h: Hud = g.hud; var u := Update.new(); Update.one = u; u.set_process(false); u.home = "/tmp"; u.version = "9.9.9"; u.size = 893000000; get_tree().root.add_child(u); u.changed.connect(h.menu.refresh); var out := OS.get_environment("OUT")
	for i in 20: await get_tree().process_frame
	_ok("no notice without a release", h.news.text == "")
	for s: Array in [[Update.FOUND, "found"], [Update.LOADING, "loading"], [Update.CHECKING, "checking"], [Update.READY, "ready"], [Update.FAILED, "failed"]]:
		u.share = .43; h.toast_t = 0.0; u._turn(s[0]); for i in 4: await get_tree().process_frame
		_ok("%s: notice '%s'" % [s[1], h.news.text], h.news.text != "")
		if out != "" and s[1] == "found": for i in 40: await get_tree().process_frame
		if out != "" and s[1] == "found": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(out + "/news_drive.jpg", .9)
		await _tap(KEY_U); _ok("%s: U opens the page: %s | %s" % [s[1], h.menu.up_text.text.replace("\n", " / "), h.menu.up_go.text], h.menu.visible and h.menu.page == "Yangilash" and get_tree().paused and h.menu.up_go.disabled == (s[0] in [Update.LOADING, Update.CHECKING]))
		if out != "": for i in 20: await get_tree().process_frame
		if out != "": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/news_%s.jpg" % [out, s[1]], .9)
		await _tap(KEY_ESCAPE); _ok("%s: Esc drives on" % s[1], not h.menu.visible and not get_tree().paused)
	print("KM bad %d" % bad); get_tree().quit()
