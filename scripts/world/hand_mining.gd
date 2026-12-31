class_name HandMining
extends RefCounted
## Deposit layouts, yields, tool gates and respawn times are [PLACEHOLDER].
const PICKAXES: Array[String] = ["stone_pickaxe", "crystal_pickaxe", "ice_pickaxe"]
const NODES: Dictionary = {
	"mine_crawl": [
		{ "id": "stone_seam", "display_name": "Stone Seam", "kind": "ore", "cell": Vector2i(3, 1), "reward": "stone", "count": 2, "tool": "", "respawn_days": 1, "min_level": 1, "source": "mine_stone_seam" },
		{ "id": "ironstone_vein", "display_name": "Ironstone Vein", "kind": "ore", "cell": Vector2i(4, 1), "reward": "stone", "count": 3, "tool": "", "respawn_days": 1, "min_level": 6, "source": "mine_ironstone_vein" },
		{ "id": "quartz_seam", "display_name": "Quartz Seam", "kind": "crystal", "cell": Vector2i(5, 1), "reward": "crystal_ore", "count": 1, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 16, "source": "mine_quartz_seam" },
		{ "id": "banded_quartz", "display_name": "Banded Quartz", "kind": "crystal", "cell": Vector2i(6, 1), "reward": "crystal_ore", "count": 3, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 31, "source": "mine_banded_quartz" },
		{ "id": "citrine_pocket", "display_name": "Citrine Pocket", "kind": "crystal", "cell": Vector2i(6, 2), "reward": "crystal_ore", "count": 4, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 46, "source": "mine_citrine_pocket" },
		{ "id": "prismatic_vein", "display_name": "Prismatic Vein", "kind": "crystal", "cell": Vector2i(5, 3), "reward": "crystal_ore", "count": 6, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 61, "source": "mine_prismatic_vein" },
		{ "id": "deep_quartz", "display_name": "Deep Quartz", "kind": "crystal", "cell": Vector2i(4, 3), "reward": "crystal_ore", "count": 7, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 76, "source": "mine_deep_quartz" },
	],
	"lava_crawl": [
		{ "id": "basalt_nodule", "display_name": "Basalt Nodule", "kind": "ore", "cell": Vector2i(3, 1), "reward": "stone", "count": 4, "tool": "", "respawn_days": 1, "min_level": 11, "source": "mine_basalt_nodule" },
		{ "id": "smoky_quartz", "display_name": "Smoky Quartz", "kind": "crystal", "cell": Vector2i(4, 1), "reward": "crystal_ore", "count": 2, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 21, "source": "mine_smoky_quartz" },
		{ "id": "glassy_basalt", "display_name": "Glassy Basalt", "kind": "ore", "cell": Vector2i(5, 2), "reward": "stone", "count": 6, "tool": "stone_pickaxe", "respawn_days": 2, "min_level": 36, "source": "mine_glassy_basalt" },
		{ "id": "vug_crystals", "display_name": "Vug Crystals", "kind": "crystal", "cell": Vector2i(5, 3), "reward": "crystal_ore", "count": 5, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 51, "source": "mine_vug_crystals" },
		{ "id": "obsidian_cluster", "display_name": "Obsidian Cluster", "kind": "ore", "cell": Vector2i(6, 3), "reward": "stone", "count": 9, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 66, "source": "mine_obsidian_cluster" },
		{ "id": "fire_quartz", "display_name": "Fire Quartz", "kind": "crystal", "cell": Vector2i(7, 3), "reward": "crystal_ore", "count": 8, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 81, "source": "mine_fire_quartz" },
		{ "id": "deep_basalt", "display_name": "Deep Basalt", "kind": "ore", "cell": Vector2i(7, 4), "reward": "stone", "count": 12, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 91, "source": "mine_deep_basalt" },
	],
	"ice_crawl": [
		{ "id": "frost_crust", "display_name": "Frost Crust", "kind": "ice", "cell": Vector2i(3, 1), "reward": "ice_shard", "count": 2, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 26, "source": "mine_frost_crust" },
		{ "id": "blue_ice", "display_name": "Blue Ice", "kind": "ice", "cell": Vector2i(1, 2), "reward": "ice_shard", "count": 3, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 41, "source": "mine_blue_ice" },
		{ "id": "clear_ice", "display_name": "Clear Ice", "kind": "ice", "cell": Vector2i(1, 3), "reward": "ice_shard", "count": 4, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 56, "source": "mine_clear_ice" },
		{ "id": "frost_prisms", "display_name": "Frost Prisms", "kind": "ice", "cell": Vector2i(1, 4), "reward": "ice_shard", "count": 5, "tool": "ice_pickaxe", "respawn_days": 3, "min_level": 71, "source": "mine_frost_prisms" },
		{ "id": "glacial_lens", "display_name": "Glacial Lens", "kind": "ice", "cell": Vector2i(1, 5), "reward": "ice_shard", "count": 6, "tool": "ice_pickaxe", "respawn_days": 3, "min_level": 86, "source": "mine_glacial_lens" },
		{ "id": "glacial_crystal", "display_name": "Glacial Crystal", "kind": "ice", "cell": Vector2i(2, 5), "reward": "ice_shard", "count": 8, "tool": "ice_pickaxe", "respawn_days": 3, "min_level": 96, "source": "mine_glacial_crystal" },
	],
	"valles_crawl": [
		{ "id": "hematite_berries", "display_name": "Hematite Berries", "kind": "ore", "cell": Vector2i(4, 8), "reward": "stone", "count": 3, "tool": "", "respawn_days": 1, "min_level": 4, "source": "mine_hematite_berries" },
		{ "id": "jarosite", "display_name": "Jarosite", "kind": "crystal", "cell": Vector2i(13, 8), "reward": "crystal_ore", "count": 1, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 18, "source": "mine_jarosite" },
		{ "id": "chalcedony", "display_name": "Chalcedony", "kind": "crystal", "cell": Vector2i(12, 4), "reward": "crystal_ore", "count": 4, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 48, "source": "mine_chalcedony" },
		{ "id": "fire_opal", "display_name": "Fire Opal", "kind": "crystal", "cell": Vector2i(7, 1), "reward": "crystal_ore", "count": 7, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 73, "source": "mine_fire_opal" },
	],
	"aquifer_crawl": [
		{ "id": "travertine", "display_name": "Travertine", "kind": "ore", "cell": Vector2i(4, 1), "reward": "stone", "count": 3, "tool": "", "respawn_days": 1, "min_level": 8, "source": "mine_travertine" },
		{ "id": "calcite", "display_name": "Calcite", "kind": "crystal", "cell": Vector2i(11, 5), "reward": "crystal_ore", "count": 2, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 23, "source": "mine_calcite" },
		{ "id": "gypsum", "display_name": "Gypsum", "kind": "crystal", "cell": Vector2i(14, 1), "reward": "crystal_ore", "count": 4, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 43, "source": "mine_gypsum" },
		{ "id": "aragonite", "display_name": "Aragonite", "kind": "crystal", "cell": Vector2i(17, 1), "reward": "crystal_ore", "count": 6, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 63, "source": "mine_aragonite" },
	],
	"olympus_crawl": [
		{ "id": "pumice", "display_name": "Pumice", "kind": "ore", "cell": Vector2i(10, 4), "reward": "stone", "count": 4, "tool": "", "respawn_days": 1, "min_level": 13, "source": "mine_pumice" },
		{ "id": "sulfur", "display_name": "Sulfur", "kind": "crystal", "cell": Vector2i(5, 4), "reward": "crystal_ore", "count": 3, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 33, "source": "mine_sulfur" },
		{ "id": "green_olivine", "display_name": "Green Olivine", "kind": "crystal", "cell": Vector2i(3, 5), "reward": "crystal_ore", "count": 5, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 53, "source": "mine_green_olivine" },
		{ "id": "snowflake_obsidian", "display_name": "Snowflake Obsidian", "kind": "ore", "cell": Vector2i(8, 5), "reward": "stone", "count": 12, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 78, "source": "mine_snowflake_obsidian" },
	],
	"polar_crawl": [
		{ "id": "firn", "display_name": "Firn", "kind": "ice", "cell": Vector2i(7, 5), "reward": "ice_shard", "count": 2, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 28, "source": "mine_firn" },
		{ "id": "dust_ice", "display_name": "Dust Ice", "kind": "ice", "cell": Vector2i(12, 5), "reward": "ice_shard", "count": 4, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 58, "source": "mine_dust_ice" },
		{ "id": "layered_ice", "display_name": "Layered Ice", "kind": "ice", "cell": Vector2i(19, 11), "reward": "ice_shard", "count": 6, "tool": "ice_pickaxe", "respawn_days": 3, "min_level": 83, "source": "mine_layered_ice" },
		{ "id": "glacier_ice", "display_name": "Glacier Ice", "kind": "ice", "cell": Vector2i(10, 11), "reward": "ice_shard", "count": 8, "tool": "ice_pickaxe", "respawn_days": 3, "min_level": 93, "source": "mine_glacier_ice" },
	],
	"singing_cave": [
		{ "id": "drip_stone", "display_name": "Drip Stone", "kind": "ore", "cell": Vector2i(11, 10), "reward": "stone", "count": 2, "tool": "", "respawn_days": 1, "min_level": 2, "source": "mine_drip_stone" },
		{ "id": "humming_quartz", "display_name": "Humming Quartz", "kind": "crystal", "cell": Vector2i(3, 10), "reward": "crystal_ore", "count": 2, "tool": "stone_pickaxe", "respawn_days": 1, "min_level": 24, "source": "mine_humming_quartz" },
		{ "id": "bell_crystal", "display_name": "Bell Crystal", "kind": "crystal", "cell": Vector2i(15, 8), "reward": "crystal_ore", "count": 5, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 49, "source": "mine_bell_crystal" },
		{ "id": "echo_stone", "display_name": "Echo Stone", "kind": "ore", "cell": Vector2i(15, 2), "reward": "stone", "count": 12, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 69, "source": "mine_echo_stone" },
	],
	"lower_gallery": [
		{ "id": "ripple_stone", "display_name": "Ripple Stone", "kind": "ore", "cell": Vector2i(2, 10), "reward": "stone", "count": 4, "tool": "", "respawn_days": 1, "min_level": 9, "source": "mine_ripple_stone" },
		{ "id": "flute_quartz", "display_name": "Flute Quartz", "kind": "crystal", "cell": Vector2i(10, 3), "reward": "crystal_ore", "count": 5, "tool": "stone_pickaxe", "respawn_days": 2, "min_level": 34, "source": "mine_flute_quartz" },
		{ "id": "rose_crystal", "display_name": "Rose Crystal", "kind": "crystal", "cell": Vector2i(6, 11), "reward": "crystal_ore", "count": 6, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 59, "source": "mine_rose_crystal" },
		{ "id": "night_quartz", "display_name": "Night Quartz", "kind": "crystal", "cell": Vector2i(15, 3), "reward": "crystal_ore", "count": 8, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 84, "source": "mine_night_quartz" },
	],
	"deep_lockers": [
		{ "id": "shelf_stone", "display_name": "Shelf Stone", "kind": "ore", "cell": Vector2i(5, 6), "reward": "stone", "count": 4, "tool": "", "respawn_days": 1, "min_level": 12, "source": "mine_shelf_stone" },
		{ "id": "chute_quartz", "display_name": "Chute Quartz", "kind": "crystal", "cell": Vector2i(7, 7), "reward": "crystal_ore", "count": 5, "tool": "stone_pickaxe", "respawn_days": 2, "min_level": 37, "source": "mine_chute_quartz" },
		{ "id": "mirror_mica", "display_name": "Mirror Mica", "kind": "crystal", "cell": Vector2i(10, 9), "reward": "crystal_ore", "count": 5, "tool": "crystal_pickaxe", "respawn_days": 2, "min_level": 54, "source": "mine_mirror_mica" },
		{ "id": "bedrock_quartz", "display_name": "Bedrock Quartz", "kind": "crystal", "cell": Vector2i(12, 3), "reward": "crystal_ore", "count": 8, "tool": "crystal_pickaxe", "respawn_days": 3, "min_level": 79, "source": "mine_bedrock_quartz" },
	],
}


static func nodes_for(area_id: String) -> Array[Dictionary]:
	var nodes: Array[Dictionary] = []
	nodes.assign((NODES.get(area_id, []) as Array).duplicate(true))
	return nodes


static func available(state: WalkAreaState, node: Dictionary, day: int) -> bool:
	if not state.powered(node.get("breaker", "")):
		return false
	var id: String = node.id
	return not state.node_taken_days.has(id) or day >= int(state.node_taken_days[id]) + int(node.respawn_days)


## Plants only: every deposit is paid by start() and finish().
static func mine(farm: Node, area_id: String, node_id: String, player_id: String) -> String:
	var state: WalkAreaState = farm.walk_area_state(area_id)
	if state == null:
		return "There is no such area."
	var node := state.area.node_in(node_id)
	if node.get("kind", "green") != "green":
		return "Start a swing to mine this deposit."
	var why: String = _check(farm, state, node, player_id)
	if why == "":
		_take(farm, state, node, player_id)
	return why


static func _check(farm: Node, state: WalkAreaState, node: Dictionary, who: String, playing: bool = false) -> String:
	var area: WalkArea = state.area
	var reachable: Dictionary = state.reachable(area.spawn_cell)
	if node.is_empty() or not reachable.has(node.cell):
		return "The deposit is inaccessible."
	if playing:
		var walkers: Node = farm._walkers()
		if not walkers.is_in_area(who, area.id) or (Meetings.has_room(area.id) and (
				farm.place_of(who) != ZonePresence.FARM or not Meetings.room_open(farm, area.id))):
			return "You aren't in that area."
		var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
		if not reachable.has(area.world_to_cell(at)) or not state.reachable(area.world_to_cell(at)).has(node.cell):
			return "The path is blocked."
		var target := area.cell_to_world(node.cell)
		if at.distance_to(target) > WalkAreaScene.REACH_M + CoopWalkers.AREA_SLACK_M:
			return "Too far."
		if not clear_reach(area.rows, node.cell, (at - target) / WalkArea.CELL_M, state):
			return "The path is blocked."
	if not state.powered(node.get("breaker", "")):
		return ColonyRuin.logs_data()["planters_dark"]
	if not available(state, node, floori(GameClock.elapsed_days)):
		return "A friend got there first. This spot will fill up again." if playing else Shuttle.text("moon_find_taken")
	return problem(farm, node, who)


static func _take(farm: Node, state: WalkAreaState, node: Dictionary, who: String, great: bool = false) -> int:
	state.node_taken_days[node.id] = floori(GameClock.elapsed_days)
	farm.save_walk_area(state.area.id, state)
	var got: int = award(farm, node, who, great)
	if node.kind == "crystal":
		Gems.find(farm, state.area.id, node.id, who)
	return got


static func start(farm: Node, area_id: String, node_id: String, mode: int, who: String) -> Dictionary:
	var state: WalkAreaState = farm.walk_area_state(area_id) if NODES.has(area_id) else null
	var node: Dictionary = state.area.node_in(node_id) if state != null else {}
	if node.is_empty() or node.kind == "green" or mode not in MinigameSettings.Mode.values():
		return {"ok": false, "reason": "There is no deposit here."}
	var why: String = _check(farm, state, node, who, true)
	if why != "":
		return {"ok": false, "reason": why}
	var day: int = floori(GameClock.elapsed_days)
	var style: String = MiningBar.choose(node, farm.skill_level("hand_mining", who),
			MiningBar.special(farm.world_seed, day, node), farm._miners.get_or_add(who, {}))
	farm._mining[who] = {"area": area_id, "id": node_id, "day": day, "style": style,
		"mode": mode, "started": Time.get_ticks_msec(), "at": state.area.cell_to_world(node.cell)}
	if style != "plain" and mode != MinigameSettings.Mode.OFF:
		farm._walkers().mining_pose(who, area_id, node_id, style, mode)
	return {"ok": true, "style": style}


static func finish(farm: Node, quality: int, who: String) -> Dictionary:
	var play: Dictionary = farm._mining.get(who, {})
	farm._mining.erase(who)
	var expired: Dictionary = {"ok": false, "reason": "That swing is over."}
	if play.is_empty() or not NODES.has(play.area) or play.day != floori(GameClock.elapsed_days) or quality < 0 or quality > 1000:
		return expired
	var plain: bool = play.style == "plain"
	if not plain and play.style not in MiningBar.STYLES:
		return expired
	if (plain and quality != 0) or (not plain and play.mode == MinigameSettings.Mode.OFF and quality != MiningBar.OFF_SCORE):
		return expired
	if not MiningBar.in_time(play.style, Time.get_ticks_msec() - play.started, play.mode):
		return expired
	var state: WalkAreaState = farm.walk_area_state(play.area)
	var node: Dictionary = state.area.node_in(play.id).duplicate()
	var why: String = _check(farm, state, node, who, true)
	if why != "":
		return {"ok": false, "reason": why}
	var special: bool = play.style == "special"
	if special and quality >= 700:
		node.count += ceili(node.count * 0.5)
	if special:
		var key: String = "mine_" + str(node.kind)
		var notes: Dictionary = farm.fish_paid.get_or_add(who, {})
		if not notes.has(key):
			notes[key] = true
			farm.fish_paid_changed.emit()
	var got: int = _take(farm, state, node, who, quality >= 850)
	farm._walkers().mining_pose(who, play.area, play.id, "split" if special else "hit")
	var extra: String = ""
	if special and quality < 700:
		extra = "A tricky crack. You still got every piece."
	elif not plain and randi_range(1, 12) == 1:
		extra = MiningBar.surprise(farm._miners[who])
	return {"ok": true, "count": got, "extra": extra}


## Third seam at colony-mine depths 1 to 6. Index 0 is unused.
const MINE_SEAM_PATH: String = "res://data/mine_seams.json"
## Mine plans draw 440 to 462. These tags are free on that stream.
const MINE_SEAM_TAG: int = 480
static var _rare_ids: Array = JSON.parse_string(FileAccess.get_file_as_string(MINE_SEAM_PATH))


# Draw on the original floor so clearing the rubble never moves a seam.
static func tube_seams(world_seed: int, depth: int, day: int) -> Array[Dictionary]:
	return zone_seams(ZoneDepth.ZONE, world_seed, depth, day)


static func zone_seams(zone: String, world_seed: int, depth: int, day: int) -> Array[Dictionary]:
	if zone == MineDepth.ZONE:
		var layout_today: Dictionary = MineDepth.layout(world_seed, depth, day)
		if layout_today.is_empty():
			return []
		return _mine_seams(layout_today, ZoneDepth.stream(world_seed, zone, depth, day))
	if zone != ZoneDepth.ZONE:
		return []
	var seams: Array[Dictionary] = []
	var layout: Dictionary = ZoneDepth.layout(world_seed, ZoneDepth.ZONE, depth, day)
	if layout.is_empty():
		return seams
	var blocked: Dictionary = ZoneDepth.ring_cells(depth, 1)
	for item: Dictionary in layout.finds + ZoneHazards.vents_for(world_seed, ZoneDepth.ZONE, depth, day):
		blocked[item.cell] = true
	var options: Array[Vector2i] = []
	for cell: Vector2i in ZoneDepth.reachable(layout.grid, ZoneDepth.START_CELL):
		if cell.x in [10, 11, 12, 13] and not blocked.has(cell) and cell != layout.fall.get("beside"):
			options.append(cell)
	var base: int = ZoneDepth.stream(world_seed, ZoneDepth.ZONE, depth, day)
	for index: int in 3:
		if options.is_empty():
			break
		var cell: Vector2i = options.pop_at(ZoneDepth.draw(base, 810 + index, options.size()))
		var node: Dictionary = NODES.mine_crawl[0] if index < 2 else NODES.lava_crawl[1]
		seams.append({"kind": "seam", "cell": cell, "id": "d%d_seam%d" % [depth, index], "node": node})
	return seams


# Up to three seams in the passages. Nothing shored, cleared or made safe: the day's floor alone.
static func _mine_seams(layout: Dictionary, base: int) -> Array[Dictionary]:
	var depth: int = layout.depth
	var grid: PackedStringArray = layout.grid
	var paths: PackedStringArray = grid.duplicate()
	var banned: Dictionary = ZoneDepth.ring_cells(depth, 1)
	var blocked: Array[int] = MineDepth.blocked_rooms(base, depth)
	for index: int in layout.rooms.size():
		var mouth: Vector2i = layout.mouths[index]
		for cell: Vector2i in [mouth, mouth + MineDepth.across_of(layout, index)]:
			_ban_disk(banned, cell)
			if index in blocked:
				paths[cell.y] = paths[cell.y].erase(cell.x, 1).insert(cell.x, "#")
		for cell: Vector2i in ZoneDepth.floor_cells(grid, layout.rooms[index]):
			banned[cell] = true
	for item: Dictionary in layout.finds + layout.charges:
		_ban_disk(banned, item.cell)
	var plan: Dictionary = MinePlans.plan_of(layout)
	var decor: Array[Vector2i] = ZoneScatter.MINE_DEPTH_DECOR if plan.is_empty() else MinePlans.decor_cells(plan)
	for cell: Vector2i in decor:
		banned[cell] = true
	banned[Vector2i(14, 15)] = true  # landing sign on every plan

	var options: Array[Vector2i] = []
	for cell: Vector2i in ZoneDepth.reachable(paths, ZoneDepth.START_CELL):
		if banned.has(cell) or MineDepth.pocket_in_reach(layout, TunnelRock.at_in(grid, cell)):
			continue
		if _by_rock(grid, cell) and not _one_wide(grid, cell):
			options.append(cell)
	var seams: Array[Dictionary] = []
	for cell: Vector2i in _pick_seams(options, base, 0):
		var index: int = seams.size()
		var node: Dictionary = NODES.mine_crawl[0]
		if index == 2:
			for deposit: Dictionary in NODES.mine_crawl:
				if deposit.id == _rare_ids[depth]:
					node = deposit
					break
		seams.append({"kind": "seam", "cell": cell, "id": "d%d_seam%d" % [depth, index], "node": node})
	return seams


# On the old floor a middle pick can rule out both ends. Try another order before settling for fewer.
static func _pick_seams(options: Array[Vector2i], base: int, index: int, visits: Array[int] = []) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	while not options.is_empty():
		if not visits.is_empty():
			visits[index] += 1
		var cell: Vector2i = options.pop_at(ZoneDepth.draw(base, MINE_SEAM_TAG + index, options.size()))
		var chosen: Array[Vector2i] = [cell]
		if index < 2:
			var kept: Array[Vector2i] = []
			for other: Vector2i in options:
				if maxi(absi(other.x - cell.x), absi(other.y - cell.y)) > 1:
					kept.append(other)
			chosen.append_array(_pick_seams(kept, base, index + 1, visits))
		if chosen.size() > best.size():
			best = chosen
		if best.size() + index == 3:
			break
	return best


static func _ban_disk(ban: Dictionary, cell: Vector2i) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			ban[cell + Vector2i(dx, dy)] = true


## A short reach to a cell center, with the walker's offset in cells. Check the
## whole segment against solid squares, including both sides of a corner.
static func clear_reach(grid: PackedStringArray, target: Vector2i, offset: Vector3, state: WalkAreaState = null) -> bool:
	var end := Vector3(target.x, 0.0, target.y)
	return clear_segment(grid, end + offset, end, state)


## Positions in cell units, including the fractions between cell centers.
static func clear_segment(grid: PackedStringArray, from: Vector3, to: Vector3, state: WalkAreaState = null) -> bool:
	from.y = 0.0
	to.y = 0.0
	for z: int in range(ceili(minf(from.z, to.z) - 0.5), floori(maxf(from.z, to.z) + 0.5) + 1):
		for x: int in range(ceili(minf(from.x, to.x) - 0.5), floori(maxf(from.x, to.x) + 0.5) + 1):
			var cell := Vector2i(x, z)
			var blocked := not state.passable(cell) if state != null else _rock_at(grid, cell)
			var square := AABB(Vector3(x - 0.5, -0.5, z - 0.5), Vector3.ONE)
			if blocked and square.intersects_segment(from, to) != null:
				return false
	return true


static func _rock_at(grid: PackedStringArray, cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length():
		return true
	return grid[cell.y][cell.x] != "."


static func _by_rock(grid: PackedStringArray, cell: Vector2i) -> bool:
	return _rock_at(grid, cell + Vector2i.LEFT) or _rock_at(grid, cell + Vector2i.RIGHT) \
			or _rock_at(grid, cell + Vector2i.UP) or _rock_at(grid, cell + Vector2i.DOWN)


static func _one_wide(grid: PackedStringArray, cell: Vector2i) -> bool:
	return (_rock_at(grid, cell + Vector2i.UP) and _rock_at(grid, cell + Vector2i.DOWN)) \
			or (_rock_at(grid, cell + Vector2i.LEFT) and _rock_at(grid, cell + Vector2i.RIGHT))


static func problem(farm: Node, node: Dictionary, player_id: String) -> String:
	var skill: String = node.get("skill", "hand_mining")
	if farm.skill_level(skill, player_id) < int(node.min_level):
		return "Requires %s %d." % [DataManager.get_record(&"skills", skill, "skills").get("display_name", skill), int(node.min_level)]
	var tool: String = node.tool
	if tool != "" and not has_pickaxe(farm.tools, tool):
		return "Requires a %s." % FabRules.material_name(tool)
	return ""


## Keeps the `ore` gem's chance piece on its own seeded stream.
const ORE_GEM_SEED: int = 0x0986


## Final piece count for one hand-mined deposit, including any carried `ore` gem bonus
## clamped to available stock room so the displayed count and stock addition always match.
static func yield_count(farm: Node, node: Dictionary, player_id: String, day: int = -1, spot: String = "") -> int:
	var base: int = int(node.count)
	if str(node.get("kind", "")) == "green":
		return base
	var reward: String = str(node.get("reward", ""))
	if reward != "stone" and reward != "crystal_ore":
		return base
	var share: float = Smithing.share(farm, player_id, "ore")
	if share <= 0.0:
		return base
	var exact: float = float(base) * share
	var bonus: int = floori(exact)
	var frac: float = exact - float(bonus)
	if frac > 0.0:
		var use_day: int = day if day >= 0 else GameClock.get_day_index()
		var h: int = ZoneDepth.fold(ZoneDepth.fold(ORE_GEM_SEED, int(farm.world_seed)), use_day)
		h = ZoneDepth.mix(ZoneDepth.mix(h, (spot if spot != "" else str(node.id)).hash()), player_id.hash())
		var roll: float = float(h % 10000) / 10000.0
		if roll < frac:
			bonus += 1
	var total: int = base + bonus
	while bonus > 0 and TradeRules.room_problem(farm, reward, total) != "":
		bonus -= 1
		total = base + bonus
	return total


## Suit wear for one player, scaled by both skill path and any carried `suit_wear` gem.
static func suit_wear(farm: Node, player_id: String, base_wear: float) -> float:
	var factor: float = SkillPaths.factor(farm, "suit_wear", player_id) * (1.0 - Smithing.share(farm, player_id, "suit_wear"))
	return base_wear * maxf(factor, 0.0)


## Pays one deposit and returns the pieces it gave. `spot` names the deposit where `node.id` is only its type (a seam).
static func award(farm: Node, node: Dictionary, player_id: String, great: bool = false, day: int = -1, spot: String = "") -> int:
	var who: String = farm._player(player_id)
	var count: int = yield_count(farm, node, who, day, spot)
	match node.reward:
		"stone", "crystal_ore":
			TradeRules._add(farm, node.reward, count, farm._player(player_id))
			TradeRules._announce(farm, node.reward)
		_:
			farm.walk_collectibles[node.reward] = int(farm.walk_collectibles.get(node.reward, 0)) + count
	farm._award_xp(node.source, player_id, 1.1 if great else 1.0)
	if node.kind == "green":
		farm.cooking_changed.emit()
		return count
	# Wear emits workshop_changed once the seam, the stock and the XP are already written.
	MechRules.wear(farm, "suit", suit_wear(farm, who, MechRules.SUIT_WEAR_PER_NODE))
	farm.workshop_changed.emit()
	return count


static func has_pickaxe(tools: Dictionary, required: String) -> bool:
	var tier: int = PICKAXES.find(required)
	if tier < 0:
		return false
	for index: int in range(tier, PICKAXES.size()):
		if int(tools.get(PICKAXES[index], 0)) > 0:
			return true
	return false
