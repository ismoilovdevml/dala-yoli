extends Node
## OFFROAD_TEST=climb [CAR=lc70] : climbs one grass slope in 4L and prints forces twice a second (headless, --fixed-fps 120).
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; var c: Vehicle = g.car; c.auto_input = true; c.setup(OS.get_environment("CAR") if OS.has_environment("CAR") else "lc70"); g.weather.kind = 0; g.weather.jump(); var r := RandomNumberGenerator.new(); r.seed = 3
	while true:
		var x := r.randf_range(-1300, 900); var z := r.randf_range(-1200, 1200); var nn := w.normal(x, z); var m := w.surface(x, z); var a := rad_to_deg(acos(nn.y))
		if a < 18 or a > 24 or m.b > .1 or w.water(x, z) > -900 or w.height(x, z) > 230: continue
		var p0 := Vector3(x, 0, z); w.collide(p0); c.place(p0, atan2(-nn.x, -nn.z)); c.drive(0, 1, 0, 1); for i in 180: await get_tree().physics_frame
		c.set("low_range", true); print("KM slope %.0f at %.0f,%.0f" % [a, x, z])
		for i in 480:
			c.drive(.9, 0, 0, 0); await get_tree().physics_frame
			if i % 60 == 0: print("KM t%.1f v %.2f gear %d rpm %d boost %.2f thr %.2f brake %.2f up %.1f hits %d | " % [i / 120.0, c.speed, c.gear, c.engine * 9.549, c.boost, c.throttle, c.brake, c.global_position.y, c.get_contact_count()], c.wheels.map(func(q: Vehicle.Wheel) -> String: return "%s w%.1f N%d fx%d dig%.2f s%.2f" % [q.surf, q.w * q.r, q.load, q.fx, q.dig, q.s] if q.contact else "air"))
		break
	get_tree().quit()
