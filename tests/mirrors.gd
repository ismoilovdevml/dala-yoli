extends Node
## Which cars have a working glass in both outer mirrors, and where it hangs.
var g: Node
func _ready() -> void:
	for k: String in Vehicle.garage():
		g.car.setup(k); g.car.clear_glass(true); var c: Cockpit = g.car.cockpit; print("KM %-17s mirrors %d  %s" % [k, 1 + c.sides.size(), c.sides.map(func(s: Dictionary) -> String: return "%.2f x %.2f m, %.3f m2 at %s" % [s.size.x, s.size.y, s.area, s.at.snappedf(.01)])])
	get_tree().quit()
