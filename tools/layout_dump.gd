extends SceneTree
## Dumps the surface layout (terrain heights, biomes, roads, pads, named sites)
## to JSON for tools/layout_map.py, which draws the layout map.
## Run: godot --headless --path . --script res://tools/layout_dump.gd -- out=<file.json>

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 3: await process_frame
	var out := "user://layout_dump.json"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.trim_prefix("out=")
	var T: GDScript = load("res://scripts/world/terrain.gd")
	var B: GDScript = load("res://scripts/world/biome_data.gd")
	var GS: Dictionary = (load("res://scripts/autoload/GameState.gd") as GDScript).get_script_constant_map()
	var half: int = int(T.get("HALF_M"))
	var heights: Array = []
	for z in range(-half, half + 1, 2):
		var row: Array = []
		for x in range(-half, half + 1, 2):
			row.append(snappedf(float(T.call("height", Vector2(x, z), {} as Dictionary[Vector2i, int], true)), 0.01))
		heights.append(row)
	var biomes: Array = []
	for id in B.call("ids"):
		var b: Dictionary = B.call("biome", id)
		biomes.append({"id": String(id), "name": String(B.call("display_name", id)), "centre": _v(B.call("centre", id)),
			"reach": float(B.call("reach", id)), "marker": _v(B.call("marker", id)), "tint": String(b.get("tint", "#888888"))})
	var roads: Array = []
	for line in B.call("road_lines"):
		roads.append((line as Array).map(func(p): return _v(p)))
	var sites: Dictionary = {}
	for k in GS.keys():
		var v: Variant = GS[k]
		if (String(k).ends_with("_PAD") or String(k) in ["TUNNEL_EXIT", "ROVER_START_ORIGIN"]) and v is Vector3:
			sites[String(k)] = [v.x, v.z]
	if has_station_layout():
		var SL: GDScript = load("res://scripts/world/station_layout.gd")
		sites["_layout"] = SL.call("to_dict")
	var extra := {"COLONY_RUIN": ["res://scripts/world/colony_ruin.gd", "ENTRANCE_AT"],
		"THE_MAYBE": ["res://scripts/world/maybe_shed.gd", "ENTRANCE_AT"],
		"MARMALADE_PATCH": ["res://scripts/world/claim_patch.gd", "CENTER"],
		"GROUNDFALL_CAMP": ["res://scripts/quest/groundfall_case.gd", "CENTER"],
		"B_SHIFT_HATCH": ["res://scripts/quest/sticks_case.gd", "CENTER"],
		"QUIET_HOUSE": ["res://scripts/quest/quiet_case.gd", "CENTER"],
		"BURROW_END": ["res://scripts/quest/burrow_case.gd", "CENTER"],
		"CUPBOARD_CRACK": ["res://scripts/world/cupboard_crack.gd", "CENTER"],
		"UMBRA_CAMP": ["res://scripts/world/umbra_camp.gd", "CENTER"],
		"CIRCUS_TANK": ["res://scripts/world/circus_front.gd", "CENTER"],
		"LANDING_SLAB": ["res://scripts/world/landing_dressing.gd", "SLAB_AT"],
		"SHUTTLE_TERMINAL": ["res://scripts/world/shuttle.gd", "TERMINAL_AT"],
		"NOTICE_BOARD": ["res://scripts/world/notice_board.gd", "FARM_POSITION"]}
	for name in extra:
		var m: Dictionary = (load(extra[name][0]) as GDScript).get_script_constant_map()
		for key in m.keys():
			if String(key) == extra[name][1]:
				var p: Variant = m[key]
				if p is Vector2: sites[name] = [p.x, p.y]
				elif p is Vector3: sites[name] = [p.x, p.z]
				break
	var spots: Array = []
	for s in B.get("SCENE_SPOTS"):
		spots.append([s.x, s.y, s.z, s.w])
	var hills: Array = []
	for h in T.get("HILLS"):
		hills.append([h.x, h.y, h.z, h.w])
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("layout_dump: cannot write %s (error %d)" % [out, FileAccess.get_open_error()])
		quit(1)
		return
	f.store_string(JSON.stringify({"half": half, "step": 2, "heights": heights, "biomes": biomes, "roads": roads,
		"sites": sites, "spots": spots, "hills": hills}))
	f.close()
	print("LAYOUT_DUMP ", out)
	quit(0)

func has_station_layout() -> bool:
	return ResourceLoader.exists("res://scripts/world/station_layout.gd")

func _v(p: Variant) -> Array:
	if p is Vector3: return [p.x, p.z]
	if p == null: return []
	return [p.x, p.y]
