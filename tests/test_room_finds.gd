extends RefCounted

const Yard: GDScript = preload("res://tests/test_maybe_yard.gd")
const MINES: Array[String] = [SingingCave.ID, LowerGallery.ID, DeepLockers.ID]


class Occupied extends WalkAreaState:
	var closed: Array[Vector2i] = []

	func passable(cell: Vector2i) -> bool:
		return not closed.has(cell) and super.passable(cell)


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
	var before := WalkAreaState.new(area).reachable(area.spawn_cell)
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
	if scene.cave_meeting != null:
		scene.cave_meeting.set_process(false)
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
			if not quest.is_empty() and quest.call != scene.nearest_target().get("call"):
				issue = "%s lost %s at %s." % [area.id, quest.hint, at]
	scene.state.node_taken_days = taken
	return issue


# Hash the complete daily draws, including positions and gifts, from 23203807.
const CRAWLS: Dictionary[int, int] = {0: 81531580, 7: 690550848, 99: 1067978350, 384: 1966301098, 424242: 2076927271}


func test_crawl_draw() -> String:
	for world_seed: int in CRAWLS:
		var days: Array[int] = []
		for day: int in 60:
			days.append(hash(Meetings.cave_for_day(world_seed, day)))
		if hash(days) != CRAWLS[world_seed]:
			return "Changed the crawl draw for %d." % world_seed
	return ""
