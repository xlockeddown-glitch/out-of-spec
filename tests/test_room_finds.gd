extends RefCounted

const Yard: GDScript = preload("res://tests/test_maybe_yard.gd")
const MINES: Array[String] = [SingingCave.ID, LowerGallery.ID, DeepLockers.ID]


class Occupied extends WalkAreaState:
	var closed: Array[Vector2i] = []

	func passable(cell: Vector2i) -> bool:
		return cell not in closed and area.char_at(cell) != WalkArea.LEDGE and super.passable(cell)


func _reserved(area: WalkArea) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [area.spawn_cell, area.hatch_cell]
	for target: Array in area.targets():
		cells.append(target[2])
	for door: Dictionary in SideRooms.doors_of(area.id, true):
		var end := SideRooms.end_in(door, area.id)
		cells.append(end.cell)
		cells.append(end.land)
	match area.id:
		LowerGallery.ID:
			for nook: int in range(2, 10):
				cells.append_array(LowerGallery.route(nook))
		SingingCave.ID:
			cells.append_array(SingingCave.NOOKS)
		WinterGarden.ID:
			cells.append(area.world_to_cell(Vector3(8.7, 0, 4.15)))
		NumberNought.ID:
			for x: int in range(5, 10):
				cells.append(Vector2i(x, 2))
		WhiteWalk.ID:
			cells.append_array(WhiteWalk.ROUTE)
	return cells


func _sites(area: WalkArea, animal: Vector2i = Vector2i.ZERO) -> String:
	var before := Occupied.new(area).reachable(area.spawn_cell)
	var blocked := Occupied.new(area)
	var used := _reserved(area)
	var sites: Array[Vector2i] = []
	for row: Dictionary in area.nodes:
		sites.append(row.cell)
	if animal != Vector2i.ZERO:
		sites.append(animal)
	for cell: Vector2i in sites:
		if not before.erase(cell) or area.char_at(cell) != WalkArea.FLOOR:
			return "%s cannot reach %s." % [area.id, cell]
		if area.id != WhiteWalk.ID and not WalkAreaState.DIRS.any(func(side: Vector2i) -> bool: return area.is_solid(cell + side)):
			return "%s has no rock beside %s." % [area.id, cell]
		for spot: Vector2i in used:
			if cell.distance_squared_to(spot) <= 2:
				return "%s find at %s crowds %s." % [area.id, cell, spot]
		used.append(cell)
		blocked.closed.append(cell)
		if blocked.reachable(area.spawn_cell) != before:
			return "%s loses a path at %s." % [area.id, cell]
	return ""


func test_quest_clearance() -> String:
	for id: String in MINES:
		var issue := _sites(WalkArea.get_area(id))
		if issue != "":
			return issue
	return ""


func test_quest_prompts() -> String:
	var yard: Yard = Yard.new()
	var saved := GameState.side_state
	GameState.side_state = SideCase.clean()
	GameState.side_state[DeepLockers.QUEST].stage = "told"
	GameState.side_state[GalleryQuests.ID].stage = "agreed"
	var issue: String = await yard._held(func() -> String:
		for id: String in MINES:
			var scene: WalkAreaScene = yard._scene(id)
			await yard._physics()
			var why := _prompts(scene)
			scene.free()
			if why != "":
				return why
		return "")
	GameState.side_state = saved
	return issue


# Compare with the same room mined out, including between cell centers where two prompts overlap.
func _prompts(scene: WalkAreaScene) -> String:
	var area := scene.area
	var taken := scene.state.node_taken_days
	var gone: Dictionary = {}
	for row: Dictionary in area.nodes:
		gone[row.id] = floori(GameClock.elapsed_days)
	var issue := ""
	for y: int in range(2, area.height() * 4 - 2):
		for x: int in range(2, area.width() * 4 - 2):
			var at := area.cell_to_world(Vector2i.ZERO) + Vector3(x, 0, y) * WalkArea.CELL_M / 4
			if area.char_at(area.world_to_cell(at)) != WalkArea.FLOOR:
				continue
			scene.walker.position = at
			scene.state.node_taken_days = gone
			var quest := scene.nearest_target()
			scene.state.node_taken_days = {}
			if not quest.is_empty() and quest != scene.cave_meeting.target() and quest.call != scene.nearest_target().get("call"):
				issue = "%s lost %s at %s." % [area.id, quest.hint, at]
	scene.state.node_taken_days = taken
	return issue


# Hash the complete daily draws, including positions and gifts, from 23203807.
const CRAWLS: Dictionary[int, int] = {0: 81531580, 7: 690550848, 99: 1067978350, 384: 1966301098, 424242: 2076927271}


func test_crawl_draw() -> String:
	for world_seed: int in CRAWLS:
		var days: Array[int] = []
		for day: int in 60:
			Meetings.rooms_for_day(world_seed, day)
			days.append(hash(Meetings.cave_for_day(world_seed, day)))
		if hash(days) != CRAWLS[world_seed]:
			return "Changed the crawl draw for %d." % world_seed
	return ""


const ROOMS: Dictionary[String, String] = {
	"song_rabbit": SingingCave.ID, "gallery_goat": LowerGallery.ID, "garden_hen": WinterGarden.ID,
	"locker_hen": DeepLockers.ID, "barrel_goat": NumberNought.ID, "snow_rabbits": WhiteWalk.ID,
}


func test_alternating_rooms() -> String:
	var seen: Dictionary = {}
	var starts: Array = []
	for world_seed: int in CRAWLS:
		var last: Array[String] = []
		for day: int in 60:
			var today := Meetings.rooms_for_day(world_seed, day)
			if today.size() != 3 or today != Meetings.rooms_for_day(world_seed, day):
				return "Expected three repeatable room visits."
			var ids: Array[String] = []
			for m: Dictionary in today:
				if m.id in last or m.id in ids or m.id != m.kind or ROOMS.get(m.id) != m.area or m.gift != "":
					return "Wrong room or rotation for %s." % m
				ids.append(m.id)
				var area := WalkArea.get_area(m.area)
				if m.at != area.cell_to_world(m.cell) or m.cell not in Meetings.ROOMS[m.id].cells:
					return "Off its mark in " + m.area
				if m.cell not in seen.get_or_add(m.id, []):
					seen[m.id].append(m.cell)
			ids.sort()
			if day == 0 and ids not in starts:
				starts.append(ids)
			last = ids
	if starts.size() < 2 or Meetings.ROOMS.size() != 6:
		return "Expected six rooms split by seed."
	for kind: String in ROOMS:
		var sites: Array = Meetings.ROOMS[kind].cells
		var area := WalkArea.get_area(ROOMS[kind])
		if sites.size() not in [2, 3] or seen.get(kind, []).size() != sites.size() or Meetings._open_cells(area, sites) != sites:
			return "Missing or occupied resting place for " + kind
		for cell: Vector2i in sites:
			var issue := _sites(area, cell)
			if issue != "":
				return issue
			if area.id == WhiteWalk.ID and not (cell.x in [2, 17] or cell.y == 17):
				return "Rabbits off the marked way."
	return ""


const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_room_checks_and_old_book() -> String:
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.walkers_node = CoopWalkers.get_script().new()
	var held := GameClock.elapsed_days
	var why := _checks(farm)
	GameClock.elapsed_days = held
	farm.walkers_node.free()
	farm.free()
	return why


func _checks(farm: Farm) -> String:
	var old := farm.farm_to_dict().duplicate(true)
	old.erase("animals_met")
	if farm.farm_from_dict(old) != "" or not farm.animals_met.is_empty():
		return "Could not open a book without meetings."
	for ids: Array in [["song_rabbit", "song_rabbit"], ["missing_goat"]]:
		if Meetings.record_problem({"day": 0, "players": {HOST: ids}}) == "":
			return "Accepted a repeated or forged meeting."
	var closer := "Walk a little closer."
	var moved := "It has moved on."
	var xp := 0
	for day: int in [1, 2]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		for m: Dictionary in Meetings.rooms_for_day(farm.world_seed, day):
			var at: Vector3 = m.at
			var pose := [at.x, at.y, at.z, 0.0, 0.0]
			farm.walkers_node.in_area[HOST] = {"area": m.area, "pose": pose}
			if farm.meet_animal(m.id, day) != closer:
				return "Entered a shut room at " + m.id
			match m.area:
				SingingCave.ID: farm.quest_state[EchoCase.QUEST_ID] = {}
				LowerGallery.ID: farm.side_state[GalleryQuests.ID].stage = "found"
				DeepLockers.ID: farm.side_state[DeepLockers.QUEST].stage = "told"
				WinterGarden.ID: farm.side_state[WatchesQuest.ID].stage = "timed"
				NumberNought.ID: farm.side_state[PatchQuests.ID].stage = "open"
				WhiteWalk.ID: farm.hut_state.done = 1
			if farm.meet_animal("fake", day) != moved or farm.meet_animal(m.id, day + 1) != moved:
				return "Accepted a forged or stale visit."
			farm.player_places[HOST] = [ZonePresence.DOME, 0]
			if farm.meet_animal(m.id, day) != closer:
				return "Met from the dome."
			farm.player_places.clear()
			farm.walkers_node.in_area[HOST].area = "other"
			if farm.meet_animal(m.id, day) != closer:
				return "Met from another room."
			farm.walkers_node.in_area[HOST].area = m.area
			pose[0] += WalkArea.REACH_M + 0.1
			if farm.meet_animal(m.id, day) != closer:
				return "Met from too far away."
			pose[0] = at.x
			var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + m.id)
			if farm.meet_animal(m.id, day) != words.lines[day - 1]:
				return "Missed the greeting in " + m.area
			xp += int(DataManager.get_record(&"skills", "meet_" + m.id, "xp_sources").xp)
			if farm.meet_animal(m.id, day) != "You've already stopped here today." or farm.skill_xp("taming", HOST) != xp:
				return "Wrong repeat or XP for " + m.id
	return ""


func test_animal_prompts_and_camera() -> String:
	var yard: Yard = Yard.new()
	var held := GameClock.elapsed_days
	var problem: String = await yard._held(func() -> String:
		for id: String in ROOMS.values():
			var scene := yard._scene(id)
			await yard._physics()
			var why := _animals(scene)
			scene.free()
			if why != "":
				return why
		return "")
	GameClock.elapsed_days = held
	return problem


func _animals(scene: WalkAreaScene) -> String:
	var view := scene.cave_meeting
	var cells: Array[Vector2i] = []
	for node: Dictionary in scene.area.nodes:
		cells.append(node.cell)
	cells.append_array(Meetings.ROOMS[ROOMS.find_key(scene.area.id)].cells)
	for lamp: OmniLight3D in scene._root.find_children("*", "OmniLight3D", true, false):
		for cell: Vector2i in cells:
			if scene.area.world_to_cell(lamp.global_position).distance_squared_to(cell) <= 2:
				return "Too close to a lamp at %s in %s." % [cell, scene.area.id]
	# The low rims and the snow have invisible walls. Aim through the actual scenery.
	var faces := PackedVector3Array()
	for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree() and part.mesh != null:
			faces.append_array(part.global_transform * part.mesh.get_faces())
	var scenery := TriangleMesh.new()
	scenery.create_from_faces(faces)
	var seen: Array[Vector2i] = []
	for day: int in range(1, 61):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		view.layout()
		var m := view.meeting
		if m.is_empty() or m.cell in seen:
			continue
		seen.append(m.cell)
		scene.walker.position = m.at + Vector3.LEFT * 0.9
		scene.camera.global_position = scene.camera._desired_position()
		var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + m.kind)
		if not scene.camera.is_position_in_frustum(m.at) or not str(scene.nearest_target().get("hint", "")).ends_with(words.name + "  " + words.verb):
			return "Lost the animal or prompt at %s in %s." % [m.cell, m.area]
		var head: Vector3 = m.at + Vector3.UP * 0.4
		if not scenery.intersect_segment(head + scene.camera.global_basis.z * 20, head).is_empty():
			return "Hidden animal at %s in %s." % [m.cell, m.area]
		if scene.area.id == WhiteWalk.ID:
			var supper: Dictionary = GameState.side_state[SupperQuest.ID]
			var stage: String = supper.stage
			supper.stage = "first"
			scene.walker.position = m.at + Vector3.LEFT * 5
			view._process(0.1)
			var hidden := not view.visible
			scene.walker.position = m.at
			view._process(0.1)
			var hint: String = scene.nearest_target().hint
			supper.stage = stage
			if not hidden or not hint.contains(SupperQuest.line("look")):
				return "Rabbits gave away the path or took the lantern prompt."
		if seen.size() == Meetings.ROOMS[m.kind].cells.size():
			return ""
	return "Never saw every animal site in " + scene.area.id
