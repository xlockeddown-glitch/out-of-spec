extends RefCounted

const N := preload("res://scripts/world/number_nought.gd")
const P := preload("res://scripts/quest/patch_quests.gd")
const Cup := preload("res://tests/test_airing_cupboard.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const Offers := preload("res://tests/test_load_offers.gd")
var area: WalkArea = WalkArea.get_area(N.ID)

func test_guide_points_at_the_lid() -> String:
	var place: String = QuestGuide.place_of(P.ID, "open")
	return "" if QuestGuide.where_is(place).get("at") == P.HATCH_AT else "The hatch arrow misses the lid."

func test_doors_and_saves() -> String:
	var why: String = area.problem()
	var farm: Node = Offers.new()._farm()
	var copy: Node = Offers.new()._farm()
	for door: Dictionary in SideRooms.doors_of(N.ID):
		why += SideRooms.problem(door)
		var at: Vector3 = SideRooms.farm_spot(door.id, farm)
		var spot := Vector2(at.x, at.z)
		if not SideRooms.is_open_from(door, N.ID, farm) or spot.distance_to(P.HATCH_AT) < 1.5 or Terrain.is_near_water(Terrain.cell_at(spot)) or Structures.covers_cell(Terrain.cell_at(spot), farm.structures):
			why += "Bad landing " + door.id
	for stage: String in [""] + P.STAGES:
		farm.side_state[P.ID].stage = stage
		why += copy.farm_from_dict(Offers.new()._saved(farm))
		for f: Node in [farm, copy]:
			if SideRooms.is_open(SideRooms.door(N.DOOR), f) != (stage in ["open", "measured", "told", "settled"]) or SideRooms.is_open(SideRooms.door(N.ROPE), f):
				why += "Wrong way at " + stage
	farm.free()
	copy.free()
	return why

func test_every_prompt_and_budget() -> String:
	var old: String = WalkAreaScene.area_id
	var cup := Cup.new()
	var yard := Yard.new()
	var times: Array[int] = []
	for id: String in [SingingCave.ID, N.ID]:
		cup._visit(id).free()
		var start: int = Time.get_ticks_usec()
		for i: int in 5: cup._visit(id).free()
		times.append(roundi((Time.get_ticks_usec() - start) / 5.0))
	print("Singing Cave and cellar in microseconds ", times)
	var scene: WalkAreaScene = cup._visit(N.ID)
	scene.walker.set_physics_process(false)
	await yard._physics()
	var why: String = cup._cost(scene._root, 60000, 4)
	if times[1] > times[0] + 4000: why += " Slow opening."
	var shadows: int = 0
	for lamp: Light3D in scene._root.find_children("*", "Light3D", true, false):
		shadows += int(lamp.shadow_enabled)
	if shadows != 1: why += " Wrong shadows."
	var room: Node3D = scene._root.get_node("NumberNought/Scenery")
	var mark: Node3D = room.get_node("Mark")
	if not is_equal_approx(mark.position.distance_to(room.get_node("Tip").position), 8.10): why += " Bad tape."
	var flood: Dictionary = yard._flood(scene, yard._flat(area.cell_to_world(N.LADDER)), Yard.WALKER_M)
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if area.char_at(cell) == "." and not yard._gets_to(flood, area.cell_to_world(cell), 0.5): why += " Cut off %s" % cell
	var spots: Dictionary = N.CELLS.duplicate()
	spots.merge({"out": N.LADDER, "up": N.HOIST})
	for key: String in spots:
		scene.walker.position = area.cell_to_world(spots[key])
		for other: String in spots:
			if other != key and scene.walker.position.distance_to(area.cell_to_world(spots[other])) < 5: why += " Too near " + other
		var hint: String = P.line("see_" + key if N.CELLS.has(key) else key)
		if not str(scene.nearest_target().get("hint", "")).contains(hint): why += " Wrong prompt " + key
	for vertex: Vector3 in room.get_node("Solid").mesh.get_faces():
		if vertex.y > 0.08: continue
		var cell: Vector2i = area.world_to_cell(vertex)
		if area.char_at(cell) != "." and not (vertex.x >= 7 and vertex.x <= 11 and vertex.z >= 3 and vertex.z <= 7):
			why += " Foot off floor at %s" % vertex
			break
	scene.free()
	WalkAreaScene.area_id = old
	CoopWalkers.forget()
	return why

func _refusal(farm: Node, who: String, key: String) -> String:
	var w: Node = farm._walkers()
	var state: Callable = func() -> Array: return [farm.farm_to_dict(), GameClock.elapsed_days, w.out, w.in_area, w._side_passes]
	var before: Array = state.call().duplicate(true)
	var answer: Dictionary = farm.nought_enter(who)
	return "" if not answer.ok and answer.line == P.line(key) and before == state.call() else "Bad refusal " + who + " " + key

func test_entry_refusals() -> String:
	return preload("res://tests/test_barrel_case.gd").new()._with_farm(func(farm: Node, w: Node) -> String:
		var who: String = GameState.HOST_PLAYER_ID
		w.stand(who, ClaimPatch.ground(N.FRONT))
		var why: String = _refusal(farm, who, "shut")
		farm.side_state[P.ID].stage = "open"
		farm.robots["bot"] = {}
		for id: String in [farm.MANAGER_ID, "bot", "absent"]:
			w.stand(id, ClaimPatch.ground(N.FRONT))
			why += _refusal(farm, id, "player")
		farm.robots.erase("bot")
		w.stand(who, ClaimPatch.ground(P.HATCH_AT + Vector2(2.61, 0)))
		why += _refusal(farm, who, "far")
		w.out.erase(who)
		why += _refusal(farm, who, "foot")
		w.stand(who, ClaimPatch.ground(N.FRONT))
		w.riding[who] = farm.rover_for(who)
		why += _refusal(farm, who, "foot")
		w.riding.erase(who)
		farm.player_places[who] = [Shuttle.PHOBOS, 0]
		why += _refusal(farm, who, "foot")
		farm.player_places.erase(who)
		w.enter_area(who, BShift.ID)
		return why + _refusal(farm, who, "foot"))
