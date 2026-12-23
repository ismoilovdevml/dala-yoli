extends Node
## Which cars have a working glass in both outer mirrors, and where it hangs.
var g: Node
func _ready() -> void:
	for k: String in Vehicle.garage():
		g.car.setup(k); g.car.clear_glass(true); var c: Cockpit = g.car.cockpit; print("KM %-17s mirrors %d  %s" % [k, c.plates, c.seen])
	get_tree().quit()
