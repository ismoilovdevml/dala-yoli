extends Node
## OFFROAD_TEST=seasons : 90 real minutes of the automatic mode: when seasons change, and that neither the sun nor the colours jump.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: Weather = g.weather; w.set_process(false); w.season = 1; w.hour = 9.0; w.kind = 0; w.jump(); w.flow = true
	var t := 0.0; var last := 0.0; var came := []; var gaps := []; var kinds := {}; var sun := 0.0; var mix := 0.0; var hot := 0; var sd := w.sun_dir(w.hour); var sm := w.s_mix; var full := {}
	w.season_came.connect(func(i: int) -> void: came.append(i))
	while t < 90 * 60:
		var n := came.size(); w._process(.05); t += .05; var d := w.sun_dir(w.hour); sun = maxf(sun, rad_to_deg(d.angle_to(sd))); sd = d; mix = maxf(mix, (w.s_mix - sm).length()); sm = w.s_mix; kinds[w.kind] = true
		if w.season != 3 and w.kind == 7: hot += 1
		if w.s_mix[w.season] > .95: full[w.season] = true
		if came.size() > n: gaps.append(snappedf((t - last) / 60, .1)); last = t; print("KM %5.1f min  %s  shown: %s" % [t / 60, w.label(), g.hud.toast_l.text])
	var order := true
	for i in came.size(): order = order and came[i] == (2 + i) % 4
	print("KM %s all four seasons in order, minutes between changes %s" % ["ok  " if order and came.size() >= 8 else "FAIL", gaps])
	print("KM %s every season reaches its full look: %s" % ["ok  " if full.size() == 4 else "FAIL", full.keys()])
	print("KM %s sun moves at most %.2f degrees, colours %.4f per 1/20 s" % ["ok  " if sun < .3 and mix < .01 else "FAIL", sun, mix])
	print("KM %s blizzard outside winter for %.1f s, weather kinds seen %s" % ["ok  " if hot * .05 < 1 else "FAIL", hot * .05, kinds.keys()])
	var s := w.season; w.flow = false; for i in 40000: w._process(.05)
	print("KM %s with the automatic mode off the season stays" % ["ok  " if w.season == s else "FAIL"]); get_tree().quit()
