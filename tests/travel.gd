extends Node
## Moves between the maps twice and checks that each comes up whole. With OUT: pictures of the menu and the map.
static var trip := 0
var g: Node
func _shot(n: String) -> void:
	for i in 30: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT") + "/%s.png" % n)
func _ready() -> void:
	for i in 40: await get_tree().physics_frame
	var c: Vehicle = g.car; var out := OS.has_environment("OUT"); var under: float = c.global_position.y - g.world.height(c.global_position.x, c.global_position.z)
	print("KM %d %s: %d places, %d stops planned, next %s, car %s %.1f m over the ground, actions %d, asphalt %s, dirt %s, memory %d MB" % [trip, World.place, Hud.NAMES.size(), g.nav.tour.size(), g.nav.next_stop(), c.kind, under, InputMap.get_actions().size(), g.world.paved.size(), Vehicle.SURF.dirt[4], OS.get_static_memory_usage() / 1048576])
	if out: g.hud.toggle_menu(); await _shot("menu_" + World.place); g.hud.toggle_menu(); g.hud.toggle_map(); await _shot("map_" + World.place); g.hud.toggle_map()
	trip += 1; if trip > 4: get_tree().quit(); return
	g.move_to(["world", "tropics", "america", "isles", "world"][trip])
