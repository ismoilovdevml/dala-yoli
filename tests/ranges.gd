extends Node
## Whatever is hidden by distance is measured from the middle of its box: a mesh spread over the map would vanish while the player stands next to it. Checks the reach of every such node.
func _ready() -> void:
	var bad := 0; var n := 0
	for i in 60: await get_tree().process_frame
	var next := {} # where a coarser copy takes over
	for o: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false): if o.visibility_range_begin > 0: next[[o.global_position, o.visibility_range_begin]] = true
	for o: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if o.visibility_range_end <= 0 or o.global_position != Vector3.ZERO and next.has([o.global_position, o.visibility_range_end]): continue
		n += 1; var a := o.custom_aabb if o.custom_aabb.size != Vector3.ZERO else o.get_aabb(); var half := (a.size * o.global_basis.get_scale().abs()).length() * .5
		if half > o.visibility_range_end * .55: bad += 1; print("KM BAD %s: half its size %.0f m, seen to %.0f m" % [o.get_path(), half, o.visibility_range_end])
	print("KM %s: %d nodes with a range, bad %d" % [World.place, n, bad]); get_tree().quit()
