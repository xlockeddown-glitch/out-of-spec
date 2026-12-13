extends SceneTree
## Throwaway slice 321 tour (do not commit).
func _initialize() -> void:
	_run.call_deferred()
func _shot(out: String, name: String) -> void:
	for i in 40: await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720): img.resize(1280, 720)
	img.save_png("%s/%s.png" % [out, name]); print("SHOT ", name)
func _run() -> void:
	var out := "user://pt"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var gs: Node = root.get_node("GameState")
	gs.call("new_farm"); gs.call("set_world_seed", 11)
	var cells := {
		"lava_crawl": {"l1_spawn": Vector2i(2, 1), "l2_tube": Vector2i(8, 5), "l3_breaker_box": Vector2i(9, 3), "l4_dark_east": Vector2i(15, 5), "l5_stores": Vector2i(17, 6)},
		"aquifer_crawl": {"a1_spawn": Vector2i(2, 1), "a2_pools": Vector2i(3, 3), "a3_ledge": Vector2i(8, 3), "a4_flood": Vector2i(13, 3), "a5_pump_log": Vector2i(13, 4), "a6_stores": Vector2i(15, 7)}}
	for aid in cells:
		var WS: GDScript = load("res://scripts/world/walk_area_scene.gd")
		WS.set(&"area_id", aid)
		var sc: Node = (load("res://scenes/walk_area.tscn") as PackedScene).instantiate()
		root.add_child(sc)
		for i in 20: await process_frame
		var area: Object = sc.get("area")
		for nm in cells[aid]:
			sc.get("walker").global_position = area.call("cell_to_world", cells[aid][nm])
			await _shot(out, nm)
		root.remove_child(sc); sc.free()
		await process_frame
	quit(0)
