extends RefCounted

const G := preload("res://scripts/world/lower_gallery.gd")
const Finds := preload("res://tests/test_room_finds.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const POOL: String = "gallery_pool"
const CELL := Vector2i(13, 9)


func test_clear_floor_and_routes_even_around_the_pool() -> String:
	var hall: WalkArea = WalkArea.get_area(G.ID)
	if hall.fishing_spots != [{"id": POOL, "cell": CELL}] or Fishing.spot_for_area(G.ID) != POOL:
		return "Expected one Listening pool."
	var keep_clear: Array[Vector2i] = [G.UP, G.OUT, G.RADIO]
	keep_clear.append_array(G.CELLS.values())
	keep_clear.append_array(Meetings.ROOMS.gallery_goat.cells)
	for other: Vector2i in keep_clear:
		if CELL.distance_to(other) < 2.0:
			return "Too close to %s." % other
	for node: Dictionary in hall.nodes:
		if CELL.distance_to(node.cell) * WalkArea.CELL_M <= 2 * WalkArea.REACH_M:
			return "Overlaps " + node.id
	# Check all floor even if walkers go around the water and the pits.
	var dry := Finds.Occupied.new(hall)
	var seen: Dictionary = dry.reachable(hall.spawn_cell)
	if not seen.erase(CELL):
		return "Cannot reach the water."
	dry.closed.append(CELL)
	if dry.reachable(hall.spawn_cell) != seen:
		return "The pool cuts off a route."
	for y: int in hall.height():
		for x: int in hall.width():
			var cell := Vector2i(x, y)
			if CELL.distance_to(cell) < 2 and hall.char_at(cell) != WalkArea.FLOOR:
				return "The pool needs clear floor on every side."
			if cell != CELL and hall.char_at(cell) == WalkArea.FLOOR and not seen.has(cell):
				return "Unreachable floor at %s." % cell
	return ""


func test_gallery_cast_prompt_and_camera() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		var hall: WalkAreaScene = yard._scene(G.ID, CELL)
		await yard._physics()
		var problem: String = _check_prompt(hall)
		hall.free()
		return problem)


func _check_prompt(hall: WalkAreaScene) -> String:
	var at: Vector3 = hall.area.cell_to_world(CELL)
	var ray := PhysicsRayQueryParameters3D.create(at + hall.camera.global_basis.z * 40, at, 8)
	ray.collide_with_areas = true
	var target: Array = hall._interactions["fish:" + POOL]
	if hall.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != target[1]:
		return "The camera cannot pick the water."
	for offset: float in [-0.01, 0.01]:
		hall.walker.position = at + Vector3.LEFT * (WalkArea.REACH_M + offset)
		if (hall.nearest_target().get("call") == target[0]) != (offset < 0):
			return "Wrong prompt at the edge of reach."
	# Stand closer to the water while the goat is still in reach.
	var view := hall.cave_meeting
	view.meeting = {"id": "gallery_goat", "kind": "gallery_goat"}
	view.position = hall.area.cell_to_world(Meetings.ROOMS.gallery_goat.cells[0])
	view.set_process(true)
	hall.walker.position = at.lerp(view.position, 0.45)
	if view.target().is_empty() or hall.nearest_target() != view.target():
		return "Fishing took the goat's prompt."
	return ""


const Deep := preload("res://tests/test_deep_water.gd")
const Catches := preload("res://tests/test_pucker_fishing.gd")
const State := preload("res://scripts/autoload/GameState.gd")
const ME: String = GameState.HOST_PLAYER_ID
const PRIZE: String = "fish_deep_complete"
const FISH: Array[String] = ["hush_minnow", "lamp_darter", "humming_loach"]


func test_gallery_fish_bite_only_here() -> String:
	if Fishing.gate_reason(POOL, 7).is_empty() or Fishing.gate_reason(POOL, 8) != "":
		return "The Listening pool opens at level 8."
	var levels: Array[int] = [8, 18, 26]
	var kinds: Array[String] = ["common", "uncommon", "rare"]
	for i: int in FISH.size():
		var row: Dictionary = Fishing.species(FISH[i])
		if row.spots != [POOL] or row.page != "deep" or row.rarity != kinds[i]:
			return "Wrong water, page or rarity for " + FISH[i]
		if Fishing.eligible(POOL, levels[i] - 1) != FISH.slice(0, i) or Fishing.eligible(POOL, levels[i]) != FISH.slice(0, i + 1):
			return "Wrong first bite for " + FISH[i]
	for spot: StringName in Fishing.spot_ids():
		var bites: Array[String] = Fishing.eligible(spot, 99)
		for id: String in FISH:
			if (id in bites) != (spot == POOL):
				return "%s at %s." % [id, spot]
	return "" if Fishing.eligible(POOL, 99) == FISH else "Unexpected bite in the gallery."


func test_best_hour_against_both_open_neighbours() -> String:
	var deep := Deep.new()
	for level: int in range(8, 100):
		var pay: int = deep._hour(POOL, level)
		var aquifer: int = deep._hour("aquifer_pool", level)
		var seep: int = deep._hour("seep_pool", level)
		var expected: int = 101 if level < 18 else (254 if level < 26 else 605)
		if level in [8, 15, 18, 26]:
			print("Fishing %d, gallery %d CR, aquifer %d CR, seep %d CR" % [level, pay, aquifer, seep])
		if pay != expected or pay > aquifer or (level >= 15 and pay > seep):
			return "Wrong best hour at level %d, %d CR against %d and %d CR." % [level, pay, aquifer, seep]
	return ""


func test_nine_old_fish_keep_the_prize_but_leave_three_hints() -> String:
	var prior: State = Catches.new()._farm()
	var loaded: State = Catches.new()._farm()
	var problems: Array[String] = []
	for spot: String in ["seep_pool", "drill_well", "vent_pool"]:
		for id: String in Deep.KINDS[spot]:
			Fishing.reel(prior, ME, {"ok": true, "spot": spot, "species": id}, 700)
	for paid: bool in [false, true]:
		if paid:
			prior.fish_paid.get_or_add(ME, {})[PRIZE] = true
			prior.add_skill_xp(ME, Fishing.SKILL, 60, PRIZE)
		var save: Dictionary = bytes_to_var(var_to_bytes(prior.farm_to_dict()))
		var why: String = loaded.farm_from_dict(save)
		var sections: Array[Dictionary] = Notebook.sections(Notebook.DEEP, loaded, ME)
		if why != "" or Notebook.tally(sections) != [9, 12]:
			problems.append("Could not reopen the nine-fish page. " + why)
			continue
		for row: Dictionary in sections[0].rows:
			if row.id in FISH and (row.found or row.name != "???" or row.text != "Listening pool"):
				problems.append("Spoiled " + row.id)
		for id: String in FISH + ["lamp_darter"]:
			if not Fishing.reel(loaded, ME, {"ok": true, "spot": POOL, "species": id}, 700).ok:
				problems.append("Could not reel in " + id)
			var complete: bool = paid or not Fishing.log_entry(loaded, ME, FISH.back()).is_empty()
			if loaded.action_xp(PRIZE, ME) != (60 if complete else 0) or loaded.fish_paid.get(ME, {}).has(PRIZE) != complete:
				problems.append("Early, lost or repeated prize at " + id)
		if Notebook.tally(Notebook.sections(Notebook.DEEP, loaded, ME)) != [12, 12]:
			problems.append("The three new cards did not finish the page.")
	prior.free()
	loaded.free()
	return "\n".join(problems)


const Q := preload("res://scripts/quest/gallery_quests.gd")
const LINES: Array[String] = [
	"Did it hum? Mine hummed.",
	"You have to be very quiet. I was quiet for a WHOLE minute.",
	"I named that one. You can't tell which. It's a secret.",
]


func test_pim_only_after_a_catch_once_per_day() -> String:
	var yard := Yard.new()
	return await Deep.Book.new()._on_a_new_farm(func() -> String:
		GameState.side_state[Q.ID].stage = "found"
		GameState.second_state = {SomewhereCase.KEY: {"choice": "stay"}}
		GameState.player_skill_xp[ME] = {Fishing.SKILL: GameState.xp_for_level(8)}
		var problem: String = await yard._held(_talk.bind(yard))
		GameState.new_farm()
		if LowerGalleryRoom._told_day != -1:
			return "Pim remembered the other farm."
		return problem)


func _talk(yard: Yard) -> String:
	var hall: WalkAreaScene = yard._scene(G.ID, CELL)
	var room: LowerGalleryRoom = hall._root.get_node("LowerGalleryRoom")
	var problems: Array[String] = []
	var heard: Array[String] = []
	for day: int in [1, 2, 3]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		var nook: String = str(Q.daily_nook(GameState, day))
		FarmCommands.answered.emit(&"fish_reel", [0], {"ok": false, "spot": POOL})
		FarmCommands.answered.emit(&"fish_reel", [750], {"ok": true, "spot": "seep_pool"})
		room.use(nook)
		if hall._hint.text != Q.line("stay"):
			problems.append("Pim heard a fish without a gallery catch today.")
		for attempt: int in 2:
			if attempt == 1 and day == 2:
				hall.free()
				hall = yard._scene(G.ID, CELL)
				room = hall._root.get_node("LowerGalleryRoom")
			CoopWalkers.area_moved(G.ID, hall.area.cell_to_world(CELL), 0.0, 0.0)
			GameState._fish_last_bite.erase(ME)
			var bite: Variant = await FarmCommands.request(&"fish_bite", [POOL])
			if not bite is Dictionary or not bite.get("ok", false):
				problems.append("No gallery bite for Pim. %s" % [bite])
				continue
			GameState._fish_bites[ME].t -= Fishing.MIN_REEL_MSEC
			var got: Variant = await FarmCommands.request(&"fish_reel", [750])
			if not got is Dictionary or not got.get("ok", false):
				problems.append("Lost the fish for Pim.")
			room.use(str(int(nook) % 9 + 1))
			if hall._hint.text != Q.line("empty"):
				problems.append("Pim spoke from the wrong nook.")
			room.use(nook)
			if attempt == 0:
				if hall._hint.text not in LINES:
					problems.append("No fish talk after a catch.")
				elif hall._hint.text not in heard:
					heard.append(hall._hint.text)
				room.use(nook)
			if hall._hint.text != Q.line("stay"):
				problems.append("Pim repeated the line or lost the usual talk.")
	if heard.size() != 3:
		problems.append("Pim missed a line.")
	hall.free()
	return "\n".join(problems)
