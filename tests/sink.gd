extends Node
## OFFROAD_TEST=sink : puts the car down all along the edge of the map and in its corners; it must stand on the ground there.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; var w: World = g.world; c.auto_input = true; c.setup("hilux"); var bad := 0; var n := 0
	for e: float in [-2030.0, 2030.0]: for t in range(-2030, 2031, 140): for q: Vector2 in [Vector2(t, e), Vector2(e, t)]:
		var y := w.height(q.x, q.y); if y < -8.0: continue # deep sea: the game brings the car back from there
		w.collide(Vector3(q.x, y, q.y)); c.place(Vector3(q.x, y, q.y), 0); await get_tree().physics_frame; var r := PhysicsRayQueryParameters3D.create(Vector3(q.x, 900, q.y), Vector3(q.x, -90, q.y), 1); r.exclude = [c.get_rid()]; var hit := c.get_world_3d().direct_space_state.intersect_ray(r); n += 1
		if hit.is_empty() or hit.position.y < y - .3: bad += 1; print("KM FAIL no ground at ", q, " ", hit.get("position", "nothing"), " height ", y)
	print("KM %s ground under %d of %d places on the edge" % ["ok  " if bad == 0 else "FAIL", n - bad, n]); get_tree().quit()
