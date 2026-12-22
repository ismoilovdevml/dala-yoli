extends Node
## OFFROAD_TEST=auto : lets time and weather run by themselves for four game days and lists what happened (works headless).
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var w: Weather = g.weather; w.set_process(false); w.flow = true; w.hour = 5.0; w.season = 1; w.next_t = 45; var seen := {}; var last := -1; var t := 0.0; var line := []; var nights := 0; var was := 0.0; var worst := 0.0; var pc := w.cover; var bows := 0.0
	while w.days < 4:
		w._process(.25); t += .25; worst = maxf(worst, absf(w.cover - pc)); pc = w.cover; bows += .25 * float(w.bow > .3); seen[w.kind] = seen.get(w.kind, 0.0) + .25; if w.night > .5 and was <= .5: nights += 1
		was = w.night; if w.kind != last: last = w.kind; line.append("%s %02d:%02d %s" % [Weather.SEASONS[w.season].left(3), int(w.hour), int(fmod(w.hour, 1) * 60), Weather.KINDS[w.kind]])
	print("KM %.0f real minutes for 4 days, %d nights, season now %s, rainbow %.0f s, fastest cloud change %.3f per frame" % [t / 60, nights, Weather.SEASONS[w.season], bows, worst]); print("KM ", " | ".join(line)); print("KM seconds of each ", seen); get_tree().quit()
