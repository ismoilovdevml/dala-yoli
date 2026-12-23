extends Node
## OFFROAD_TEST=voice OUT=<dir> ONLY=a,b : records what the driver hears of the car (engine, tyres, wind) without the sounds of nature, and prints the level of every loop.
## The car stands frozen; revs, gas and speed are set by hand. Runs in real time, headless is enough.
var g: Node
func _ready() -> void: call_deferred("_run")
func _run() -> void:
	var c: Vehicle = g.car; c.auto_input = true; c.freeze = true; g.sound.music_on = false; g.weather.day_minutes = 1e9; g.weather.flow = false; g.weather.kind = 0; g.weather.jump()
	var heard := ["engine_low", "engine_mid", "engine_high", "idle", "squeal", "scrub", "gravel", "rush"]; AudioServer.add_bus(); AudioServer.set_bus_name(1, "Off"); AudioServer.set_bus_mute(1, true)
	for n: String in g.sound.loops: if not n in heard: g.sound.loops[n].bus = "Off"
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec)
	for k in OS.get_environment("ONLY").split(",", false):
		c.setup(k); var red: float = c.motor.red
		for v: Array in [["stand", 0.0, 750.0, 0.0], ["town50", 14.0, red * .38, .3], ["road100", 28.0, red * .42, .4], ["full", 22.0, red * .85, 1.0], ["brake", 20.0, red * .3, 0.0, 1.0, "asphalt"], ["slide", 16.0, red * .4, 0.0, 4.0, "asphalt"], ["gravel", 16.0, red * .3, 0.0, 1.0, "gravel"]]: # name, m/s, revs, gas; braking: how far the tyres slide (1: ABS), ground
			var t := 0.0; var on := false
			while t < 1.9:
				t += get_process_delta_time(); c.engine = v[2] / 9.549; c.throttle = v[3]; c.brake = 1.0 if v.size() > 4 else 0.0; c.speed = v[1]
				for w in c.wheels: w.contact = true; w.surf = v[5] if v.size() > 5 else "asphalt"; w.w = v[1] / w.r; w.slip = v[4] * (.6 + .1 * v[1]) if v.size() > 4 else 0.0; w.water = 0.0
				if t > .8 and not on: on = true; rec.set_recording_active(true)
				await get_tree().process_frame
			rec.set_recording_active(false); rec.get_recording().save_to_wav("%s/%s_%s.wav" % [OS.get_environment("OUT"), k, v[0]])
			print("KM %-12s %-8s %4.0f rpm  %s" % [k, v[0], c.engine * 9.549, " ".join(heard.map(func(n: String) -> String: return "%s %.0f" % [n.trim_prefix("engine_"), g.sound.loops[n].volume_db]))])
	get_tree().quit()
