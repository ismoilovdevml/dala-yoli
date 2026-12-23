extends Node
## OFFROAD_TEST=resume PLACE=.. : saves on a bridge or in a tunnel (near end, middle, far end) and on land, loads, and checks where the car stands. Uses its own file.
var g: Node
var bad := 0
func _ready() -> void: call_deferred("_run")

## Saves here, drives off to the start, puts the saved file back (the game saves by itself meanwhile) and loads it.
func _again() -> void:
	g.save(); var kept := FileAccess.get_file_as_string(g.SAVE); g.go("start")
	for j in 30: await get_tree().physics_frame
	var f := FileAccess.open(g.SAVE, FileAccess.WRITE); f.store_string(kept); f.close(); g._load()
	for j in 240: g.car.drive(0, 1, 0, 1); await get_tree().physics_frame

func _run() -> void:
	g.SAVE = "user://test_save_%s.json" % World.place; g.car.auto_input = true; var c: Vehicle = g.car
	for w: Passage in g.world.ways:
		for s: float in [6.0, 15.0, w.length * .5, w.length - 90.0]:
			g.world.collide(w.at(s)); var d := w.dir(s); c.place(w.at(s), atan2(d.x, d.z)); await _again()
			var q := w.where(c.global_position); var ok: bool = q != Vector3.INF and absf(q.z) < 1.0 and absf(c.global_position.y - w.top(q.x)) < .6 and c.global_basis.y.y > .9 and c.drown < .05 and absf(q.x - minf(s, w.length - 120.0)) < 3.0
			bad += 0 if ok else 1; print("KM %s %s %s saved at %.0f, stands at %s of %.0f, upright %.2f, drown %.2f" % ["ok  " if ok else "FAIL", World.place, w.kind, s, q.snappedf(.1), w.length, c.global_basis.y.y, c.drown])
	var a: Vector3 = g.world.poi(g.nav.tour[-1]); g.go(g.nav.tour[-1])
	for j in 60: await get_tree().physics_frame
	a = c.global_position; await _again(); var far := a.distance_to(c.global_position); bad += 0 if far < 2.0 else 1
	print("KM %s %s, on land: %.1f m from where it was saved; bad %d" % ["ok  " if far < 2.0 else "FAIL", World.place, far, bad]); DirAccess.remove_absolute(g.SAVE); get_tree().quit()
