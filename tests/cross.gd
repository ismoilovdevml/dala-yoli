extends Node
## Drives out over the bridge and the tunnel of every map with a simple driver, in the ring world - isles - tropics - america - world, and back over the first bridge.
static var leg := 0
static var bad := 0
const PLAN := [["world", "bridge"], ["isles", "tunnel"], ["tropics", "bridge"], ["america", "tunnel"], ["world", "bridge"], ["isles", "bridge"], ["world", "tunnel"], ["america", "bridge"], ["tropics", "tunnel"], ["isles", "bridge"]]
var g: Node
var w: Passage
var t := 0.0
var out := false   # leaving over w; before that the car still has to come ashore
var low := 1e9
var worst := 0.0
var surf := {}
var wet := 0.0
var top := 0.0
var air := 0.0     # longest time without a wheel on the road, s
var fly := 0.0
func _ready() -> void:
	if leg == 0 and OS.has_environment("LEG"): leg = int(OS.get_environment("LEG"))
	g.car.auto_input = true; var first := g.world.way_at(g.car.global_position) == null
	if World.place != PLAN[leg][0]: print("KM bad: on %s, expected %s" % [World.place, PLAN[leg][0]]); get_tree().quit(); return
	if not first: w = g.world.way_at(g.car.global_position); print("KM   arrived on %s: %s, s %.0f of %.0f, %.1f m over its deck, %.0f km/h, y %.1f" % [World.place, w.kind, w.where(g.car.global_position).x, w.length, w.where(g.car.global_position).y, g.car.linear_velocity.length() * 3.6, g.car.global_position.y])
	else: _go()
func _go() -> void:
	w = g.world.ways.filter(func(o: Passage) -> bool: return o.kind == PLAN[leg][1])[0]; out = true; var d := w.dir(0); g.world.collide(w.at(0)); g.car.place(w.at(4), atan2(d.x, d.z)); t = 0
func _physics_process(dt: float) -> void:
	if w == null or g.crossing: return
	t += dt; var c: Vehicle = g.car; var q := w.where(c.global_position); var s := q.x if q != Vector3.INF else -1.0; var ahead := 9.0 + c.speed * .5
	fly = 0.0 if c.wheels.any(func(x: Vehicle.Wheel) -> bool: return x.contact) or t < 2.0 else fly + dt; air = maxf(air, fly)
	if air > .3 or t > 2.0 and c.global_basis.y.y < .8: bad += 1; print("KM bad: thrown off the road of the %s of %s at s %.0f, in the air %.1f s, upright %.2f" % [w.kind, World.place, s, air, c.global_basis.y.y]); get_tree().quit(); set_physics_process(false); return
	if not out and (s < 8.0 and t > 3.0): print("KM   ashore after %.0f s, y %.1f, ground %.1f, upright %.2f" % [t, c.global_position.y, g.world.height(c.global_position.x, c.global_position.z), c.global_basis.y.y]); _go(); return
	if s < 0 and t > 3.0: bad += 1; print("KM bad: left the %s of %s at %s, y %.1f, t %.0f" % [w.kind, World.place, c.global_position, c.global_position.y, t]); get_tree().quit(); return
	var to := w.at(s + ahead) if out else w.at(maxf(s - ahead, 0)); if not out and s < ahead: to = w.at(0) - w.dir(0) * (ahead - s)
	var l := c.global_transform.affine_inverse() * to; c.drive(clampf((21.0 - c.speed) * .4, 0, 1), clampf((c.speed - 25.0) * .3, 0, 1), clampf(atan2(l.x, l.z) * 2.2, -1, 1), 0)
	if s > 30: low = minf(low, q.y); worst = maxf(worst, absf(q.z)); wet = maxf(wet, c.drown); top = maxf(top, c.shake); for i in 4: surf[c.wheels[i].surf] = surf.get(c.wheels[i].surf, 0) + 1
	if out and s > w.length - 76.0:
		print("KM %d %s %s -> %s: %.0f m in %.0f s, side %.1f m, lowest %.2f, drown %.2f, shake %.1f, y %.1f, lit %.1f, surf %s" % [leg, World.place, w.kind, w.to, w.length, t, worst, low, wet, top, c.global_position.y, g.weather.under, surf]); leg += 1
		if leg >= PLAN.size() or leg >= int(OS.get_environment("TO") if OS.has_environment("TO") else "99"): print("KM done, bad %d" % bad); get_tree().quit(); set_physics_process(false); return
		set_physics_process(false)
	if t > 90: bad += 1; print("KM bad: too slow at s %.0f, speed %.1f, %s" % [s, c.speed, c.global_position]); get_tree().quit()
