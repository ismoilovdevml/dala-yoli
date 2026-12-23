class_name Update extends Node
## Tells the player about a new release and installs it. The download runs while the game goes on; then the installer that came with this
## package (install.sh, install.ps1) waits for the game to close, swaps it and opens the new one. Only for games put there by that installer.
signal changed
enum {NONE, FOUND, LOADING, CHECKING, READY, FAILED}
const PAGE := "https://github.com/ismoilovdevml/dala-yoli/releases/latest"
const DIR := "user://update"
const EVERY := 1800.0        # seconds between two looks for a new release
static var one: Update       # lives beside the scene, so that a download survives a change of map

var base := PAGE + "/download"
var state := NONE
var version := ""            # of the new release
var size := 0                # of its download, bytes
var share := 0.0             # of the download or the check that is done, 0..1
var home := ""               # folder the game is installed in, "" when the player has to update by hand
var file := "dala-yoli-macos.zip" if OS.get_name() == "macOS" else "dala-yoli-windows.zip"
var net := HTTPRequest.new() # small files
var big: HTTPRequest
var wait := 4.0
var asking := false
var told := ""               # the version the player has already been told about

static func current() -> String: return ProjectSettings.get_setting("application/config/version", "0")

static func start(tree: SceneTree) -> void:
	if one or not OS.has_feature("template") or not OS.get_name() in ["macOS", "Windows"]: return
	one = Update.new(); one.home = place(OS.get_executable_path()); if OS.has_environment("DALA_BASE"): one.base = OS.get_environment("DALA_BASE")
	tree.root.add_child.call_deferred(one)

## The folder that holds the installed game, when it can be swapped there.
static func place(exe: String) -> String:
	var dir := exe.get_base_dir()
	if OS.get_name() == "macOS": var app := dir.get_base_dir().get_base_dir(); dir = app.get_base_dir() if app.get_file() == "Dala Yoli.app" and not app.contains("/AppTranslocation/") else ""
	elif not FileAccess.file_exists(dir.path_join("uninstall.ps1")): dir = ""
	if dir == "": return ""
	var probe := dir.path_join(".dala-yoli-probe"); var f := FileAccess.open(probe, FileAccess.WRITE); if f == null: return ""
	f.close(); DirAccess.remove_absolute(probe); return dir

## True when version a is later than b; "1.10.0" is later than "1.9.2".
static func later(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split("."); var y := b.trim_prefix("v").split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0; var q := int(y[i]) if i < y.size() else 0
		if p != q: return p > q
	return false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; net.timeout = 20.0; add_child(net); _clean()

func _clean() -> void:
	if DirAccess.dir_exists_absolute(DIR): for n in DirAccess.get_files_at(DIR): if n != "log.txt": DirAccess.remove_absolute(DIR.path_join(n))

func _turn(s: int) -> void: state = s; changed.emit()

func _fetch(url: String) -> PackedByteArray:
	if net.request(url) != OK: return PackedByteArray()
	var r: Array = await net.request_completed; return r[3] if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200 else PackedByteArray()

func _process(dt: float) -> void:
	if state == LOADING and big: var all := big.get_body_size(); share = float(big.get_downloaded_bytes()) / all if all > 0 else 0.0; return
	wait -= dt; if wait > 0 or asking or state != NONE: return
	wait = EVERY; await look()

## Asks once; without a connection nothing is said, the next look comes later.
func look() -> void:
	asking = true; var b := await _fetch(base + "/version.json"); asking = false
	var d: Variant = JSON.parse_string(b.get_string_from_utf8()) if b.size() > 0 else null
	if d is Dictionary and d.get("version") is String and later(d.version, current()): version = d.version; size = int(d.get(file, 0)); _turn(FOUND)

func load_it() -> void:
	if home == "": OS.shell_open(PAGE); return
	if state != FOUND and state != FAILED: return
	share = 0.0; _turn(LOADING); DirAccess.make_dir_recursive_absolute(DIR); _clean()
	var sums := await _fetch(base + "/SHA256SUMS"); var want := ""
	for l in sums.get_string_from_utf8().split("\n", false): var c := l.split(" ", false); if c.size() == 2 and c[1] == file: want = c[0]
	if want == "": _turn(FAILED); return
	var s := FileAccess.open(DIR + "/SHA256SUMS", FileAccess.WRITE); if s == null: _turn(FAILED); return
	s.store_buffer(sums); s.close()
	big = HTTPRequest.new(); big.use_threads = true; big.download_chunk_size = 1 << 20; big.download_file = DIR.path_join(file); add_child(big); var ok := big.request(base + "/" + file) == OK
	if ok: var r: Array = await big.request_completed; ok = r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200
	big.queue_free(); big = null; if not ok: _clean(); _turn(FAILED); return
	share = 0.0; _turn(CHECKING); var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); var f := FileAccess.open(DIR.path_join(file), FileAccess.READ)
	while f and f.get_position() < f.get_length(): h.update(f.get_buffer(1 << 21)); share = float(f.get_position()) / f.get_length(); await get_tree().process_frame # a little per frame, the player is driving
	if f == null or h.finish().hex_encode() != want: _clean(); _turn(FAILED); return
	f.close(); _turn(READY)

## Hands over to the installer. True: it waits for this game to close, so the game should save and quit now.
func install() -> bool:
	if state != READY: return false
	var win := OS.get_name() == "Windows"; var n := "install.ps1" if win else "install.sh"; var f := FileAccess.open(DIR.path_join(n), FileAccess.WRITE); if f == null: _turn(FAILED); return false
	f.store_string(FileAccess.get_file_as_string("res://" + n)); f.close()
	for q: Array in [["DALA_FROM", ProjectSettings.globalize_path(DIR)], ["DALA_DIR", home], ["DALA_WAIT", str(OS.get_process_id())], ["DALA_RUN", ProjectSettings.globalize_path(DIR.path_join(n))], ["DALA_LOG", ProjectSettings.globalize_path(DIR + "/log.txt")]]: OS.set_environment(q[0], q[1])
	var id := OS.create_process("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-Command", "& $env:DALA_RUN *> $env:DALA_LOG"]) if win else OS.create_process("/bin/sh", ["-c", "exec sh \"$DALA_RUN\" > \"$DALA_LOG\" 2>&1"])
	if id <= 0: _turn(FAILED); return false
	Lang.keep("updating", version); return true

## After a start: the version that was to be installed but is not there, "" when all went well.
static func missed() -> String:
	var v: Variant = Lang.kept.get("updating", ""); if not v is String or v == "": return ""
	Lang.keep("updating", ""); return v if later(v, current()) else ""
