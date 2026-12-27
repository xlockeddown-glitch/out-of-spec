extends RefCounted

const Farm := preload("res://scripts/autoload/GameState.gd")
const Rooms := preload("res://tests/test_cupboard_lockers_look.gd")
const Claim := preload("res://tests/test_claim_case.gd")
const UPPER: String = ColonyRuin.UPPER_ID
const HOST: String = GameState.HOST_PLAYER_ID
const Miner: GDScript = preload("res://tests/helpers/miner.gd")


func test_dark_planters_and_the_old_pickaxe_rule() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var state := farm.walk_area_state(UPPER)
		var before := farm.farm_to_dict()
		for row: Dictionary in state.area.nodes:
			if HandMining.available(state, row, 100) or farm.walk_mine_node(UPPER, row.id) != "The planters are dark. No power.":
				return "Growing without power, or the wrong refusal."
		if farm.farm_to_dict() != before:
			return "Picking in the dark changed the farm."
		farm.add_skill_xp(HOST, "hand_mining", farm.xp_for_level(99))
		return "" if Miner.mine(farm, "mine_crawl", "quartz_seam").contains("pickaxe") else "Free quartz.")


func test_four_first_picks_and_return_days() -> String:
	return Claim.new()._with_farm(_greens)


func _greens(farm: Farm, _walkers: Node) -> String:
	GameClock.elapsed_days = 0
	if preload("res://tests/test_colony_ruin.gd").new()._solve(farm) != "":
		return "No power."
	var area := WalkArea.get_area(UPPER)
	if area.nodes.size() != 4 or not farm.tools.is_empty():
		return "Expected four plants and empty hands."
	for i: int in 4:
		var row: Dictionary = area.nodes[i]
		var item: String = "hydro_greens" if i % 2 == 0 else "hydro_herb"
		var xp := farm.skill_xp("scavenging", HOST)
		var stock := farm.colony_item_count(item)
		if farm.walk_mine_node(UPPER, row.id, HOST) != "" or farm.walk_mine_node(UPPER, row.id, HOST) != Shuttle.text("moon_find_taken"):
			return "Expected one pick of " + row.id
		if farm.colony_item_count(item) != stock + 1 or farm.skill_xp("scavenging", HOST) != xp + 8 + i or farm.skill_xp("hand_mining", HOST) != 0:
			return "Wrong payment for " + row.id
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "":
		return "Day zero would not load."
	var retired := saved.duplicate(true)
	retired.walk_areas[UPPER].node_taken_days["rose"] = 0
	if farm.farm_from_dict(retired) != "" or farm.farm_from_dict(saved) != "":
		return "A plant that is gone refused the save."
	for bad: Dictionary in [{"mint": 1}, {"rose": 1}, {"thyme": "0"}]:
		var broken := saved.duplicate(true)
		broken.walk_areas[UPPER].node_taken_days = bad
		if farm.farm_from_dict(broken) == "":
			return "Accepted a damaged planter record."
	var mint := area.node_in("mint")
	var level: int = mint.min_level
	mint.min_level = 99
	GameClock.elapsed_days = 9
	var refusal := farm.walk_mine_node(UPPER, "mint")
	mint.min_level = level
	if refusal != "Requires Scavenging 99.":
		return "Wrong skill named: " + refusal
	for i: int in 4:
		var id: String = area.nodes[i].id
		GameClock.elapsed_days = 1 if i < 2 else 2
		if farm.walk_mine_node(UPPER, id) == "":
			return "Early " + id
		GameClock.elapsed_days += 1
		if farm.walk_mine_node(UPPER, id) != "":
			return "Late " + id
	saved.walk_areas[UPPER].erase("node_taken_days")
	if farm.farm_from_dict(saved) != "" or not farm.walk_area_state(UPPER).node_taken_days.is_empty():
		return "New growth missing from an old book."
	return ""


func test_sprouts_follow_the_clock() -> String:
	var held := SaveGame.snapshot()
	var why: String = await Rooms.new()._check(UPPER, _sprouts)
	SaveGame.restore(held)
	return why


func _sprouts(scene: WalkAreaScene) -> String:
	for click: Clickable in scene.deposit_clicks.values():
		if click.enabled or click.visible:
			return "Lit planter in a dark room."
	scene.state.breakers.append("greenhouse")
	GameState.save_walk_area(UPPER, scene.state)
	for row: Dictionary in scene.area.nodes:
		var click: Clickable = scene.deposit_clicks[row.id]
		scene.walker.position = scene.area.cell_to_world(row.cell)
		if not click.get_node("Plant").is_visible_in_tree() or scene.nearest_target().get("hint") != "[%s] Pick %s" % [Controls.prompt(&"interact"), row.display_name.to_lower()]:
			return "Missing " + row.id
		scene.state.node_taken_days[row.id] = floori(GameClock.elapsed_days)
	GameState.save_walk_area(UPPER, scene.state)
	for day: int in 4:
		if day > 0:
			GameClock.elapsed_days += 1
			GameClock.guest_time_shown.emit()
		for row: Dictionary in scene.area.nodes:
			var click: Clickable = scene.deposit_clicks[row.id]
			if click.enabled != (day >= row.respawn_days) or click.get_node("Plant").visible != click.enabled or click.get_node("Sprout").is_visible_in_tree() == click.enabled:
				return "Wrong growth on day %d for %s." % [day, row.id]
	return ""

const Room := preload("res://scripts/world/airing_cupboard.gd")
const Hill := preload("res://tests/test_hill_breathes.gd")


static func stand(walkers: Node, who: String, room: String, cell: Vector2i) -> void:
	var at := WalkArea.get_area(room).cell_to_world(cell)
	walkers.enter_area(who, room, [at.x, at.y, at.z, 0.0, 0.0])


func test_fifteen_socks_and_the_notebook() -> String:
	return Claim.new()._with_farm(_fifteen)


func _rows(farm: Farm) -> Array[Dictionary]:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, HOST):
		if section.title == "ODD SOCKS":
			return section.rows
	return []


func _fifteen(farm: Farm, walkers: Node) -> String:
	var why: String = preload("res://tests/test_vote_case.gd").new()._settled(farm, walkers, "stay")
	if why != "":
		return why
	Hill._put(farm, "open")
	if _rows(farm).size() != 8:
		return "Missing pairs."
	for row: Dictionary in _rows(farm):
		if row.found or row.name != Notebook.UNKNOWN or row.text != "The Airing Cupboard. One a day.":
			return "Spoiled " + row.id
	var money := farm.credits
	var stock := farm.walk_collectibles.duplicate()
	var xp := farm.skill_xp("scavenging", HOST)
	var sequence := Room.order(farm.world_seed)
	if sequence == Room.order(farm.world_seed + 1) or sequence.size() != 15 or sequence.back() != "striped":
		return "Bad shuffle."
	GameClock.elapsed_days += 1
	var seen: Dictionary = {}
	for i: int in 15:
		var place := Room.slot(farm)
		if place < 0:
			return "No sock on visit %d." % i
		stand(walkers, HOST, Room.ID, Room.SLOTS[place])
		var line := farm.pick_sock(place, HOST)
		var id: String = sequence[i]
		if id in seen or farm.odd_socks.found != sequence.slice(0, i + 1):
			return "Missed or repeated %s (%s)." % [id, line]
		seen[id] = true
		var pair := id.get_slice("_", 0)
		var row: Dictionary = _rows(farm)[Room.PAIRS.find(pair)]
		var first: bool = pair != "striped" and not (pair + "_a" in seen and pair + "_b" in seen)
		var expected: String = "One %s sock. Its other half is somewhere." % row.name.to_lower() if first else Room.line(pair)
		if not row.found or line != expected or row.text != ("One of two" if first else expected):
			return "Bad line or page for " + pair
		if Room.slot(farm) != -1 or farm.pick_sock(place, HOST) != Shuttle.text("moon_find_taken"):
			return "Second sock today."
		if farm.credits != money or farm.walk_collectibles != stock or farm.skill_xp("scavenging", HOST) != xp + 12 * (i + 1):
			return "Wrong sock pay."
		GameClock.elapsed_days += 1
	if Room.slot(farm) != -1:
		return "A sixteenth sock."
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or farm.odd_socks.found != sequence:
		return "Lost the washing."
	for row: Dictionary in _rows(farm):
		if row.text != Room.line(row.id):
			return "Missed pair in book."
	return ""


func test_old_and_broken_books() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var saved := farm.farm_to_dict()
		var id: String = Room.order(farm.world_seed)[0]
		for broken: Variant in [[], {}, {"found": "bad", "day": 0}, {"found": ["missing"], "day": 1},
				{"found": [id, id], "day": 2}, {"found": ["striped"], "day": 0},
				{"found": [id], "day": GameClock.get_day_index()}, {"found": [id], "day": false}]:
			saved.odd_socks = broken
			if farm.farm_from_dict(saved) == "" or not farm.odd_socks.found.is_empty():
				return "Bad book accepted."
		saved.erase("odd_socks")
		farm.odd_socks = {"found": [id], "day": 0}
		if farm.farm_from_dict(saved) != "" or farm.odd_socks != {"found": [], "day": -1}:
			return "An old save inherited socks."
		return "")


func test_the_book_has_to_add_up() -> String:
	var world: int = 714
	var all := Room.order(world)
	for size: int in [0, 1, 3, 15]:
		if not Room.valid({"found": all.slice(0, size), "day": 20 if size > 0 else -1}, world, 20):
			return "Refused a good book of %d." % size
	for bad: Array in [[[all[1]], 20], [[all[1], all[0]], 20], [all + [all[0]], 20], [[7], 20], [[all[0], null], 20],
			[all.slice(0, 3), 1], [all.slice(0, 1), 21], [all.slice(0, 1), -1], [[], 0]]:
		if Room.valid({"found": bad[0], "day": bad[1]}, world, 20):
			return "Accepted %s." % [bad]
	return ""


func test_a_new_farm_has_its_own_empty_book() -> String:
	return Claim.new()._with_farm(func(farm: Farm, _walkers: Node) -> String:
		var none := {"found": [], "day": -1}
		farm.odd_socks = {"found": Room.order(farm.world_seed).slice(0, 2), "day": 1}
		farm.new_farm()
		if farm.odd_socks != none:
			return "The new farm kept the old socks."
		var other: Farm = Farm.new()
		other.new_farm()
		farm.odd_socks.found.append("dots_a")
		var clean: bool = other.odd_socks == none
		other.free()
		return "" if clean else "Two farms share one book.")


func test_clicks_the_last_sock_and_leaving() -> String:
	var saved := SaveGame.snapshot()
	var held: Array = [FarmCommands.guest, FarmCommands.remote]
	var yard := preload("res://tests/test_maybe_yard.gd").new()
	var why: String = await yard._held(func() -> String:
		var scene: WalkAreaScene = yard._scene(Room.ID)
		var issue: String = await _clicks(scene, yard._tree())
		if scene.is_inside_tree():
			yard._tree().root.remove_child(scene)
		scene.free()
		return issue)
	FarmCommands.guest = held[0]
	FarmCommands.remote = held[1]
	SaveGame.restore(saved)
	return why


func _clicks(scene: WalkAreaScene, tree: SceneTree) -> String:
	var asked: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		asked.append([action, args])
		for i: int in 3:
			await tree.process_frame
		return "Picked."
	GameClock.elapsed_days = 30
	GameState.odd_socks = {"found": Room.order(GameState.world_seed).slice(0, 14), "day": 29}
	GameState.socks_changed.emit()
	var old: Clickable = scene._interactions["cupboard:sock"][1]
	var sock := scene._sock_click
	var slot := Room.slot(GameState)
	var foot := scene.area.cell_to_world(Room.SLOTS[slot])
	if not old.enabled or not sock.enabled or sock.position.distance_to(foot) > 0.6:
		return "The last sock is not out beside the old one."
	scene.walker.position = foot + Vector3(9, 0, 0)
	sock.clicked.emit()
	if not asked.is_empty():
		return "Clicked from across the room."
	scene.walker.position = foot
	sock.clicked.emit()
	if asked != [[&"pick_sock", [slot]]]:
		return "The click asked for %s." % [asked]
	GameState.odd_socks = {"found": Room.order(GameState.world_seed), "day": 30}
	GameState.socks_changed.emit()
	if old.enabled or old.collision_layer != 0 or sock.enabled or sock.collision_layer != 0:
		return "An empty spot still answers."
	# The answer to that pick comes after the player has left.
	tree.root.remove_child(scene)
	var mark := Vector3(7, 1, 4)
	sock.position = mark
	GameState.socks_changed.emit()
	GameState.farm_loaded.emit()
	if sock.position != mark:
		return "A room left behind still redraws."
	for i: int in 6:
		await tree.process_frame
	return "" if sock.position == mark and not scene._busy else "The late answer redrew the room."


func test_one_half_stays_off_the_line() -> String:
	var saved := SaveGame.snapshot()
	var why: String = await Rooms.new()._check(Room.ID, _washing)
	SaveGame.restore(saved)
	return why


func _washing(scene: WalkAreaScene) -> String:
	var cloth := scene.find_child("Sock", true, false) as MeshInstance3D
	var original: Mesh = AiringCupboardProps._made["Sock"]
	var sequence := Room.order(GameState.world_seed)
	GameClock.elapsed_days = 21
	for i: int in range(1, 16):
		GameState.odd_socks = {"found": sequence.slice(0, i), "day": 21}
		GameState.socks_changed.emit()
		if i == 1 and cloth.mesh != original:
			return "Hung a single sock."
		if cloth.mesh.get_surface_count() != 1 or not cloth.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
			return "Washing must share one colored surface."
		var tops: Array = Array(cloth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		for j: int in 8:
			var rail: Vector2 = AiringCupboardProps.RAIL[j]
			var at := Vector3(-15.82, 2.87, -5.8 + rail.x * 1.25).lerp(Vector3(-3.61 + rail.x * 1.08, 2.73, -8.83), rail.y / 12)
			at.y -= sin(PI * rail.y / 12) * 0.64
			var id: String = Room.PAIRS[j]
			var paired: bool = i == 15 if id == "striped" else id + "_a" in GameState.odd_socks.found and id + "_b" in GameState.odd_socks.found
			if tops.any(func(p: Vector3) -> bool: return p.distance_to(at) < 0.4) != paired:
				return "Wrong place on the line for " + id
		if scene._interactions["cupboard:sock"][1].enabled != (i < 15):
			return "The original sock moved too soon or stayed behind."
	return Rooms.new()._cost(scene)


func test_every_slot_reachable_and_old_prompts_win() -> String:
	var saved := SaveGame.snapshot()
	var yard := preload("res://tests/test_maybe_yard.gd").new()
	var why: String = await yard._held(func() -> String:
		var upper: WalkAreaScene = yard._scene(UPPER)
		upper.state.breakers.append("greenhouse")
		GameState.save_walk_area(UPPER, upper.state)
		await yard._tree().physics_frame
		await yard._tree().physics_frame
		var issue := _priority(upper) + _aim(upper)
		upper.free()
		var room: WalkAreaScene = yard._scene(Room.ID)
		await yard._tree().physics_frame
		var spots: String = await _slots(room)
		issue += spots
		room.free()
		return issue)
	SaveGame.restore(saved)
	return why


func _aim(scene: WalkAreaScene) -> String:
	var camera := scene.camera
	for row: Dictionary in scene.area.nodes + scene.area.logs:
		var at := scene.area.cell_to_world(row.cell)
		scene.walker.position = at + Vector3.LEFT * WalkArea.CELL_M
		camera.global_position = camera._desired_position()
		var pixel := camera.unproject_position(at + Vector3.UP * 0.65)
		var eye := camera.project_ray_origin(pixel)
		var ray := PhysicsRayQueryParameters3D.create(eye, eye + camera.project_ray_normal(pixel) * camera.far)
		ray.collide_with_areas = true
		var key: String = ("deposit:" if row.has("reward") else "log:") + row.id
		var hit: Object = scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
		if hit != scene._interactions[key][1]:
			return "Blocked %s by %s." % [key, hit]
	return ""


func _slots(scene: WalkAreaScene) -> String:
	var used: Array[Vector2i] = preload("res://tests/test_room_finds.gd").new()._reserved(scene.area)
	var reached := scene.state.reachable(Room.SPAWN)
	var cloth := scene.find_child("Sock", true, false) as MeshInstance3D
	var seen: Dictionary = {}
	var first: String = Room.order(GameState.world_seed)[0]
	for day: int in 100:
		GameClock.elapsed_days += 1
		GameClock.guest_time_shown.emit()
		var slot := Room.slot(GameState)
		if slot in seen:
			continue
		var cell: Vector2i = Room.SLOTS[slot]
		if cell in used or not reached.has(cell):
			return "Occupied or cut off %s." % cell
		used.append(cell)
		seen[slot] = true
		var foot := scene.area.cell_to_world(cell)
		scene.walker.position = foot
		if not str(scene.nearest_target().get("hint", "")).contains(Room.line("pickup")):
			return "No prompt at %s." % cell
		var points: Array = Array(cloth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		if not points.any(func(p: Vector3) -> bool: return p.distance_to(foot) < 0.5):
			return "The clock left the sock behind."
		await scene.get_tree().physics_frame
		await scene.get_tree().physics_frame
		var why := _sock_clicks(scene) + _priority(scene)
		if why != "":
			return why
		if seen.size() == 6:
			break
	if seen.size() != 6 or Room.SLOTS.size() != 6 or Room.order(GameState.world_seed)[0] != first:
		return "Missing slot or changed sock."
	GameState.odd_socks = {"found": [first], "day": floori(GameClock.elapsed_days)}
	GameState.socks_changed.emit()
	if Room.slot(GameState) >= 0:
		return "Still out."
	GameClock.elapsed_days += 1
	GameClock.guest_time_shown.emit()
	return "" if Room.slot(GameState) >= 0 and cloth.mesh != AiringCupboardProps._made["Sock"] else "Missing tomorrow's sock."


# The mouse finds the sock, and still finds everything it found before.
func _sock_clicks(scene: WalkAreaScene) -> String:
	var sock := scene._sock_click
	var camera := scene.camera
	camera.global_position = camera._desired_position()
	if _under(scene, sock.position) != sock:
		return "The sock at %s is under %s." % [sock.position, _under(scene, sock.position)]
	for key: String in scene._interactions:
		var click: Variant = scene._interactions[key][1]
		if not click is Clickable:
			continue
		for up: float in [-0.5, 0.0, 0.5, 0.9]:
			var at: Vector3 = click.position + Vector3.UP * up
			if _under(scene, at) == sock and _under(scene, at, [sock.get_rid()]) == click:
				return "The sock covers %s." % key
	return ""


func _under(scene: WalkAreaScene, at: Vector3, but: Array[RID] = []) -> Object:
	var pixel := scene.camera.unproject_position(at)
	var eye := scene.camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + scene.camera.project_ray_normal(pixel) * scene.camera.far)
	ray.collide_with_areas = true
	ray.exclude = but
	return scene.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")


# Compare the usable action with and without each new find, out to the edge of reach.
func _priority(scene: WalkAreaScene) -> String:
	var area := scene.area
	var day := floori(GameClock.elapsed_days)
	var gone: Dictionary = {}
	for row: Dictionary in area.nodes:
		gone[row.id] = day
	for x: int in area.width() * 4:
		for y: int in area.height() * 4:
			var at := area.cell_to_world(Vector2i.ZERO) + Vector3(x, 0, y) * 0.5
			if area.is_solid(area.world_to_cell(at)):
				continue
			scene.walker.position = at
			scene.state.node_taken_days = gone
			GameState.odd_socks.day = day
			var old := scene.nearest_target()
			scene.state.node_taken_days = {}
			GameState.odd_socks.day = -1
			if not old.is_empty() and scene.nearest_target().get("call") != old.call:
				return "Lost %s at %s." % [old.hint, at]
	return ""
