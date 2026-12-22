extends Node
## OFFROAD_TEST=waves : wave height (crest minus trough over 40 s) in each wind, out at sea and in the surf. Headless.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: World = g.world; w.set_process(false); var s := w.poi("surf"); var sea := []; var surf := []; var far := 0.0
	for i in 1000:
		var x := s.x + i * 2.0; var off := -w.shore_at(x, s.z).x
		if off > far: far = off; sea = [x, s.z]
		if off > 38 and surf.is_empty(): surf = [x, s.z]
	for a in range(-2000, 2000, 50):
		for b in range(-2000, 2000, 50):
			var q := w.shore_at(a, b); if q.y > .8 and -q.x > far: far = -q.x; sea = [float(a), float(b)]
	print("KM open sea point %.0f m off shore" % far)
	for v: float in [.35, .8, 1.3, 1.8, 3.2, 3.5]:
		w.wind = v; var o := []
		for p: Array in [sea, surf]:
			var lo := 1e9; var hi := -1e9
			for k in 21:
				for t in 160: w.clock = t * .25; var h := w.wave(p[0] + k * 6.0 - 60.0 if p == sea else p[0], p[1] + k * 6.0).x; lo = minf(lo, h); hi = maxf(hi, h)
			o.append(hi - lo)
		print("KM wind %.2f: open sea %.1f m, surf %.1f m" % [v, o[0], o[1]])
	get_tree().quit()
