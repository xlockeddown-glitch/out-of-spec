extends RefCounted
## The Maybe (slice 376).

const FarmScript := preload("res://scripts/autoload/GameState.gd")
const RoversScript := preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript := preload("res://scripts/autoload/CoopWalkers.gd")
const GUEST := "player_2"


func test_the_shed_and_pad() -> String:
	var foot: Rect2 = MaybeShed.landmark_footprints()["MaybeShed"]
	var radius := Vector2.ONE * MaybeShed.PARK_REACH_M
	if not foot.has_point(MaybeShed.ENTRANCE_AT) or not foot.encloses(Rect2(MaybeShed.PARK_AT - radius, radius * 2)):
		return "Keep the shed and its parking circle clear."
	if StationLayout.site_at(MaybeShed.ID) != MaybeShed.ENTRANCE_AT or BiomeData.biome_at(MaybeShed.ENTRANCE_AT) != &"lab_quarter":
		return "The Maybe must be in the Lab Quarter."
	for other: Rect2 in LabQuarterDressing.landmark_footprints().values():
		if foot.intersects(other):
			return "The shed overlaps a Lab Quarter pad."
	var entrance := MaybeShed.build_entrance()
	var pad := MaybeShed.build_pad()
	var problem := ""
	var park := pad.position
	var toward_pad := (Vector2(park.x, park.z) - MaybeShed.ENTRANCE_AT).normalized()
	var facing := -entrance.basis.z
	var body := entrance.find_children("*", "StaticBody3D", true, false)
	if body.size() != 1 or (body[0] as StaticBody3D).collision_layer != BigScatter.WORLD_LAYER:
		problem = "The shed needs a solid body."
	elif Vector2(park.x, park.z) != MaybeShed.PARK_AT or pad.collision_mask != 2 or pad.verb != "Visit The Maybe":
		problem = "The rover pad or its verb is wrong."
	elif not MaybeShed.parked_at_entrance(park, 0.0) or MaybeShed.parked_at_entrance(park, 2.0):
		problem = "Only a stopped rover may enter."
	elif MaybeShed.parked_at_entrance(park + Vector3.RIGHT * (MaybeShed.PARK_REACH_M + 1.0), 0.0):
		problem = "A distant rover can enter."
	elif not Vector2(facing.x, facing.z).is_equal_approx(toward_pad):
		problem = "The shed faces away from the pad."
	entrance.free()
	pad.free()
	return problem


func test_dig_stone_and_structures() -> String:
	var farm := FarmScript.new()
	farm.build_registry()
	var problem := ""
	for spot: Vector2 in [MaybeShed.ENTRANCE_AT, MaybeShed.PARK_AT]:
		var cell := Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		if not MaybeShed.on_footprint(cell) or farm.dig_problem(cell) != MaybeShed.DIG_REFUSAL:
			problem = "The shed ground can be dug."
		for answer: String in [farm.place_stone(at, StonePieces.PAD), farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if answer != MaybeShed.DIG_REFUSAL:
				problem = "Building under the shed or pad returned " + answer
	farm.free()
	if MaybeShed.on_footprint(Vector2i(MaybeShed.ENTRANCE_AT)):
		return "The footprint confused cells and meters."
	return problem


func test_guest_enters_at_spawn_from_the_parked_rover() -> String:
	var farm := FarmScript.new()
	farm.build_registry()
	var rovers := RoversScript.new()
	rovers.start(CoopSession, farm)
	var walkers := WalkersScript.new()
	walkers.start(CoopSession, farm, rovers)
	farm.walkers_node = walkers
	var area := WalkArea.get_area(MaybeShed.ID)
	var spawn := area.cell_to_world(area.spawn_cell)
	var now := Time.get_ticks_msec()
	var park := MaybeShed.PARK_AT
	var parked := [[park.x, 0.0, park.y, 0.0, 0.0, true], now]
	rovers._poses[farm.rover_for(farm.local_player_id)] = parked
	rovers._poses[farm.rover_for(GUEST)] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]
	var problem := ""
	if walkers._may_enter_area(GUEST, area, spawn):
		problem = "Another player's rover let a guest in."
	rovers._poses[farm.rover_for(GUEST)] = parked
	farm.player_places[GUEST] = ["colony_mine", 0]
	if walkers._may_enter_area(GUEST, area, spawn):
		problem = "A guest outside the farm walked in."
	farm.player_places[GUEST] = [ZonePresence.FARM, 0]
	if walkers._may_enter_area(GUEST, area, area.cell_to_world(area.hatch_cell)):
		problem = "The guest skipped spawn and appeared on the exit."
	if walkers._may_enter_area(GUEST, area, area.cell_to_world(MaybeRoom.CELLS.bench)):
		problem = "The guest appeared at the bench."
	walkers.area_walked(GUEST, [spawn.x, spawn.y, spawn.z, 0.0, 0.0, area.id], now)
	if not walkers.is_in_area(GUEST, area.id) or farm.maybe_open("air_mail", GUEST) != "":
		problem = "The guest at the pad couldn't enter and open a case."
	walkers.free()
	rovers.free()
	farm.free()
	return problem


func test_room_and_return_to_the_rover() -> String:
	var old_state := GameState.maybe_state
	var old_ending := GameState.maybe_ending
	var old_area := WalkAreaScene.area_id
	var old_cell := WalkAreaScene.arrive_cell
	var old_pose := ZoneDepth.arrive_at
	var old_pending := ZoneDepth.arrive_pending
	var old_from := ZoneDepth.arrive_from
	var old_guest := FarmCommands.guest
	FarmCommands.guest = false
	GameState.maybe_state = MaybeCase.clean()
	var pose := Transform3D(Basis(Vector3.UP, 0.4), Vector3(MaybeShed.PARK_AT.x, 0, MaybeShed.PARK_AT.y))
	WalkAreaScene.begin(MaybeShed.ID, pose)
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var outside := MaybeShed.build_entrance()
	var problem := _visit(scene, outside)
	outside.free()
	scene.free()
	if problem == "" and FarmCommands.execute(GameState.local_player_id, &"maybe_hear", ["bram"]) != MaybeCase.WALK_IN:
		problem = "A case command worked after leaving the room."
	if problem == "" and (ZoneDepth.arrive_at != pose or ColonyRuin.take_arrival() or not MaybeShed.take_arrival() or MaybeShed.take_arrival()):
		problem = "Only the shed should take the parked pose, once."
	GameState.maybe_state = old_state
	GameState.maybe_ending = old_ending
	WalkAreaScene.area_id = old_area
	WalkAreaScene.arrive_cell = old_cell
	ZoneDepth.arrive_at = old_pose
	ZoneDepth.arrive_pending = old_pending
	ZoneDepth.arrive_from = old_from
	FarmCommands.guest = old_guest
	return problem


func _visit(scene: WalkAreaScene, outside: Node3D) -> String:
	var area := scene.area
	var who := GameState.local_player_id
	if area.id != MaybeCase.AREA or not CoopWalkers.is_in_area(who, area.id) or scene.walker.position != area.cell_to_world(area.spawn_cell):
		return "The player isn't inside at spawn on the first frame."
	if FarmCommands.execute(who, &"maybe_open", ["air_mail"]) != "" or FarmCommands.execute(who, &"maybe_hear", ["lin"]) != "":
		return "Case commands failed inside."
	if area.problem() != "" or not area.allows_pets() or scene.readout_text() != "" or scene._torch.visible:
		return "The room must be lit, safe and pet friendly."
	scene.tick_hazards(WalkAreaState.AIR_LIMIT_S + 1.0)
	if scene.state.air_used_s != 0.0:
		return "The workshop spent suit air."
	var seen := scene.state.reachable(area.spawn_cell)
	for station: String in ["tibby", "board", "bench", "machine", "tube", "wall"]:
		var cell: Vector2i = MaybeRoom.CELLS[station]
		if not seen.has(cell):
			return "Can't walk to " + station
		scene.walker.position = area.cell_to_world(cell)
		var target := scene.nearest_target()
		if target.is_empty() or target["call"] != scene._interactions["maybe:" + station][0]:
			return "Interact misses " + station
		var use: Callable = target["call"]
		if use.get_bound_arguments() != [scene, station]:
			return "Interact opens the wrong station for " + station
	var room := scene.find_child("MaybeRoom", true, false) as MaybeRoom
	if room._tibby.npc_id != "tibby" or room._tibby.mood() != NpcTalk.mood_of("tibby"):
		return "Tibby isn't showing her mood."
	var inside := room.get_node("DoorSign") as Label3D
	var sign_out := outside.get_node("DoorSign") as Label3D
	if inside.text != "MAYBE" or not room._parcels.visible or room._parcels.get_child_count() != 4 or room._tray[0].visible:
		return "Air Mail starts with four parcels overhead."
	GameState.maybe_state.sign = "oops"
	GameState.maybe_changed.emit()
	if inside.text != "OOPS" or sign_out.text != inside.text or sign_out.modulate != inside.modulate:
		return "The door signs didn't change together."
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_state.solved.append("air_mail")
	GameState.maybe_state.sign = "yes"
	GameState.maybe_changed.emit()
	if sign_out.text != "YES" or inside.text != "YES" or room._parcels.visible or not room._tray[0].visible or room._robot.visible:
		return "The parcel should be in its tray."
	if GameState.maybe_open("second_nose") != "" or not room._extra_nose.visible or not room._robot.visible:
		return "The mural needs a second nose and the robot."
	GameState.maybe_state.solved.append("second_nose")
	GameState.maybe_state.open = ""
	GameState.maybe_state.sign = "yes"
	GameState.maybe_state.case = {}
	GameState.maybe_changed.emit()
	if room._extra_nose.visible or not room._robot.visible:
		return "The robot should stay and the extra nose go."
	var why := _heater_cannon_and_wall(scene, room)
	if why == "":
		why = _ending_things(room)
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_ending = ""
	GameState.maybe_changed.emit()
	if why != "":
		return why
	var exits: Array[String] = []
	scene.change_scene = func(path: String) -> void: exits.append(path)
	scene.walker.position = area.cell_to_world(area.hatch_cell)
	scene.use_nearest()
	return "" if exits == [SceneSwitcher.FARM_SCENE] else "The door didn't lead to the farm."


## Slice 377: one machine at the spot, the heater dial, cannon beans, and the Wall of Sorry.
func _heater_cannon_and_wall(scene: WalkAreaScene, room: MaybeRoom) -> String:
	var spot := scene.area.cell_to_world(MaybeRoom.CELLS.machine)
	var order: Array[String] = ["air_mail", "second_nose", "hiccuping_heater", "seed_cannon", "the_noon_door", "the_great_turnip_duel", "everyone_agrees"]
	var choir := room.find_child("ThermometerChoir", true, false) as Node3D
	var heater := room.find_child("Heater", true, false) as Node3D
	var cannon := room.find_child("SeedCannon", true, false) as Node3D
	var door := room.find_child("NoonDoor", true, false) as Node3D
	var weigher := room.find_child("DuelScale", true, false) as Node3D
	var dial := room.find_child("Dial", true, false) as Label3D
	var beans := room.find_child("CeilingBeans", true, false) as Node3D
	if choir == null or heater == null or cannon == null or door == null or weigher == null or dial == null or beans == null \
			or room.sorry_cards.size() != order.size() or door.get_child_count() == 0 or weigher.get_child_count() == 0:
		return "The heater, cannon, door, scale, dial, beans or sorry cards are missing."
	var why := ""
	for solved: int in order.size() + 1:
		for open: bool in [false, true]:
			if open and solved == order.size():
				continue
			GameState.maybe_state = MaybeCase.clean()
			GameState.maybe_state.solved.assign(order.slice(0, solved))
			GameState.maybe_state.open = order[solved] if open else ""
			GameState.maybe_changed.emit()
			var label := "%d solved%s" % [solved, ", next open" if open else ""]
			var pinned := 0
			for id: String in room.sorry_cards:
				if room.sorry_cards[id].visible != (id in GameState.maybe_state.solved):
					return "%s: card %s is wrong." % [label, id]
				pinned += int(room.sorry_cards[id].visible)
			if pinned != solved:
				return "%s: %d cards pinned." % [label, pinned]
			var here := MaybeRoom.machine_at_spot(GameState.maybe_state)
			var at_spot := 0
			for pair: Array in [["chute", room._chute], ["robot", room._robot], ["heater", heater], ["cannon", cannon],
					["door", door], ["scale", weigher], ["choir", choir]]:
				var node: Node3D = pair[1]
				if node.visible and node.position.is_equal_approx(spot):
					at_spot += 1
					if pair[0] != here:
						return "%s: the %s is at the spot, not the %s." % [label, pair[0], here]
			if at_spot != 1:
				return "%s: %d machines at the spot." % [label, at_spot]
			var heater_seen := solved > 2 or (solved == 2 and open)
			# Once seen, each machine stays: at the spot, or waiting in its own place (slice 402).
			if heater.visible != heater_seen or cannon.visible != (solved > 3 or (solved == 3 and open)) \
					or door.visible != (solved > 4 or (solved == 4 and open)) or weigher.visible != (solved > 5 or (solved == 5 and open)) \
					or choir.visible != (here == "choir"):
				return "%s: the heater, cannon, door, scale or choir shows at the wrong time." % label
			for pair: Array in [["chute", room._chute], ["robot", room._robot], ["heater", heater], ["cannon", cannon], ["door", door], ["scale", weigher]]:
				if pair[1].visible and pair[0] != here and pair[1].position != MaybeRoom.ASIDE[pair[0]]:
					return "%s: the %s isn't waiting in its place." % [label, pair[0]]
			why = _crowding(scene, room)
			if why != "":
				return "%s: %s" % [label, why]
			if room._face.visible != room._robot.visible:
				return "%s: the face belongs to the robot." % label
			if beans.visible != (GameState.maybe_state.open == "seed_cannon"):
				return "%s: beans in the ceiling at the wrong time." % label
			if dial.text != ("21.4" if solved > 2 else "21"):
				return "%s: the dial reads %s." % [label, dial.text]
	for old: Array[String] in [["air_mail"] as Array[String], ["air_mail", "second_nose"] as Array[String]]:
		GameState.maybe_state = MaybeCase.clean()
		GameState.maybe_state.solved.assign(old)
		GameState.maybe_changed.emit()
		if heater.visible or cannon.visible or door.visible or weigher.visible or choir.visible or room.sorry_cards.values().filter(func(c: Node3D) -> bool: return c.visible).size() != old.size():
			return "An old save %s shows the wrong room." % [old]
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_changed.emit()
	return ""


## Slice 402: the machines on show stand on the floor, apart from each other, the stations, the rug, the plant and the ways between.
func _crowding(scene: WalkAreaScene, room: MaybeRoom) -> String:
	var area := scene.area
	# Seen from above, x and z.
	var taken: Dictionary[String, Rect2] = {
		"plant": Rect2(5.55, 0.95, 1.0, 1.4),  # Its pot and the leaves around it.
		"rug": Rect2(-1.95, -1.15, 3.9, 3.9),
	}
	for station: String in ["tibby", "board", "bench", "tube", "wall"]:
		var at := area.cell_to_world(MaybeRoom.CELLS[station])
		taken[station] = Rect2(at.x - 1.0, at.z - 0.6, 2.0, 1.2)
	for cell: Vector2i in [area.spawn_cell, area.hatch_cell]:
		var at := area.cell_to_world(cell)
		taken["way in %s" % cell] = Rect2(at.x - 1.0, at.z - 1.0, 2.0, 2.0)
	var blocked: Dictionary = {}
	for machine: Node3D in [room._chute, room._robot, room._heater, room._cannon, room._noon_door, room._duel_scale, room._choir]:
		if not machine.visible:
			continue
		var foot := _foot(machine)
		var on_floor := foot.grow(-0.01)
		if not Rect2(-7, -4, 14, 8).encloses(on_floor) and not Rect2(-5, -6, 10, 12).encloses(on_floor):
			return "%s stands in a wall at %s." % [machine.name, foot]
		for name: String in taken:
			# The robot has stood against the plant and the chute since slice 377.
			if taken[name].intersects(on_floor) and not (machine == room._robot and name == "plant"):
				return "%s stands in the %s." % [machine.name, name]
		taken[machine.name] = foot
		if machine.position != area.cell_to_world(MaybeRoom.CELLS.machine):
			for corner: Vector2 in [on_floor.position, on_floor.end, Vector2(on_floor.position.x, on_floor.end.y), Vector2(on_floor.end.x, on_floor.position.y), on_floor.get_center()]:
				blocked[area.world_to_cell(Vector3(corner.x, 0, corner.y))] = true
	# Walking round the waiting machines, never through them, still reaches every station.
	var seen: Dictionary = {area.spawn_cell: true}
	var todo: Array[Vector2i] = [area.spawn_cell]
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(at + step) and not blocked.has(at + step) and scene.state.passable(at + step):
				seen[at + step] = true
				todo.append(at + step)
	for station: String in MaybeRoom.CELLS:
		if not seen.has(MaybeRoom.CELLS[station]):
			return "The waiting machines block the way to the %s." % station
	return ""


func _foot(machine: Node3D) -> Rect2:
	var foot := Rect2()
	for mesh: MeshInstance3D in machine.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		foot = flat if foot.size == Vector2.ZERO else foot.merge(flat)
	return foot


## Slice 379: one old thermometer that follows the signed form, the frame, the lesson card, the towel and the kettle.
func _ending_things(room: MaybeRoom) -> String:
	var olds := room.find_children("OldThermometer", "", true, false)
	var frame := room.find_child("FramedThermometer", true, false) as Node3D
	var card := room.find_child("LessonCard", true, false) as Node3D
	var towel := room.find_child("TeaTowel", true, false) as Node3D
	var kettle := room.find_child("Kettle", true, false) as Node3D
	var choir := room.find_child("ThermometerChoir", true, false) as Node3D
	if olds.size() != 1 or frame == null or card == null or towel == null or kettle == null or choir == null \
			or not card.get_node_or_null("Plaque") is Label3D:
		return "The old thermometer, frame, lesson card, towel or kettle is missing or doubled."
	var old := olds[0] as Node3D
	# Before the choir is seen there is nothing to hold: no old thermometer, no towel, no kettle.
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_ending = ""
	GameState.maybe_changed.emit()
	if choir.visible or old.visible or frame.visible or card.visible or towel.visible or kettle.visible:
		return "The ending things show before the last case."
	# The last case open: the thermometer sits on the choir's cushion, the form not yet open.
	GameState.maybe_state.open = "everyone_agrees"
	GameState.maybe_changed.emit()
	if not choir.visible or not old.visible or towel.visible or kettle.visible or frame.visible or card.visible \
			or not old.transform.is_equal_approx(choir.transform * MaybeRoom.ON_CUSHION):
		return "The old thermometer should sit on the choir's cushion while the last case is open."
	var all: Array[String] = []
	for story: Dictionary in MaybeCase.episodes():
		all.append(story.id)
	var bench_top := MaybeRoom.KETTLE_AT
	var meter := Vector3(0.35, 0.9, 0.3)
	for ending: String in ["", "wall", "lesson"]:
		GameState.maybe_state = MaybeCase.clean()
		GameState.maybe_state.solved.assign(all)
		GameState.maybe_ending = ending
		GameState.maybe_changed.emit()
		var label := "Ending '%s'" % ending
		if not old.visible or frame.visible != (ending == "wall") or card.visible != (ending == "lesson") \
				or towel.visible != (ending == "") or kettle.visible != (ending != ""):
			return "%s: the frame, card, towel or kettle shows at the wrong time." % label
		var want := choir.transform * MaybeRoom.ON_CUSHION
		if ending == "wall":
			want = frame.transform * MaybeRoom.IN_FRAME
		elif ending == "lesson":
			want = MaybeRoom.ON_SHELF
		if not old.transform.is_equal_approx(want):
			return "%s: the old thermometer is in the wrong place." % label
		if ending == "lesson":
			var teapot := Vector3(-3.68, 1.14, -5.65)
			if absf(old.position.y - 0.86) > 0.05 or old.position.x > teapot.x - 0.5 or absf(old.position.z - teapot.z) > 0.5:
				return "The lesson thermometer isn't on the lowest shelf beside the teapot."
			if absf(card.position.y - MaybeRoom.ON_SHELF.origin.y) > 0.2 or (card.get_node("Plaque") as Label3D).text != MaybeCase._find(MaybeCase.ending().choices, "lesson").plaque:
				return "The lesson card has the wrong plaque or sits off the shelf."
		for thing: Node3D in [towel, kettle]:
			var p := thing.position
			if not is_equal_approx(p.x, bench_top.x) or not is_equal_approx(p.z, bench_top.z) or absf(p.y - 0.925) > 0.03:
				return "The %s isn't on the bench top at the free spot." % thing.name
			if Vector2(p.x - meter.x, p.z - meter.z).length() < 0.6:
				return "The %s crowds the meter." % thing.name
			for side: int in [-1, 1]:
				if Vector2(p.x - side * 0.43, p.z + 0.38).length() < 0.6:
					return "The %s crowds a dial." % thing.name
	# An old save: solved all, no ending key at all, behaves as unsigned.
	GameState.maybe_ending = ""
	GameState.maybe_changed.emit()
	if not towel.visible or kettle.visible:
		return "An unsigned form should leave the towel on."
	return ""


## Slice 379: the frame fits the honey panel and clears the seven cards, leaning like them.
## Slice 1237: on foot at the door E goes in, and the way out leads back to the same spot on foot.
func test_the_door_takes_a_walker() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved: Dictionary = world._saved()
	var was_on_foot: bool = FootDoor.on_foot
	var farm: Node = await world._open_farm()
	var me: String = GameState.local_player_id
	var problem: String = ""
	for id: String in [MaybeShed.ID, ColonyRuin.ID]:
		var step: Vector3 = FootDoor.spot_of(id, GameState.dug)
		CoopWalkers.stand(me, step + Vector3(9, 0, 0))
		if not farm._walk_in_target().is_empty():
			problem = "The door of %s answers from far away." % id
		CoopWalkers.stand(me, step)
		if farm._walk_in_target().get("walk_in") != id or farm.verb_target().get("walk_in") != id:
			problem = "E at the door of %s does %s." % [id, farm.verb_target()]
		var parked: Transform3D = Transform3D(Basis.IDENTITY, Vector3(5, 1, 30))
		ZoneDepth.arrive_at = parked
		for on_foot: bool in [true, false]:
			CoopWalkers.out.erase(me)
			FootDoor.on_foot = on_foot
			farm._leave_by_door(id)
			if farm._rover.global_position.distance_to(parked.origin) > 0.01:
				problem = "The rover moved while somebody was inside %s." % id
			if CoopWalkers.is_out_on_farm(me) != on_foot:
				problem = "%s does not put a player back the way they came." % id
			elif on_foot and CoopWalkers.spot(CoopWalkers.out[me]).distance_to(step) > 0.1:
				problem = "A walker comes out of %s somewhere else than at its door." % id
	CoopWalkers.out.erase(me)
	FootDoor.on_foot = was_on_foot
	world._end_farm(farm)
	world._put_back(saved)
	return problem


func test_the_frame_fits_the_panel() -> String:
	var half_panel := MaybeRoom.WALL_PANEL * 0.5
	var half := MaybeRoom.FRAME * 0.5
	var lean_sin := sin(MaybeRoom.CARD_TILT)
	var lean_cos := cos(MaybeRoom.CARD_TILT)
	var reach := Vector2(half.y * lean_cos + half.z * lean_sin, half.z * lean_cos + half.y * lean_sin)
	var at := MaybeRoom.frame_at()
	var offset := at - MaybeRoom.WALL_PANEL_AT
	if absf(offset.y) + reach.x > half_panel.y + 0.001 or absf(offset.z) + reach.y > half_panel.z + 0.001:
		return "The frame hangs off the panel at %s." % at
	if at.x + half.x <= MaybeRoom.WALL_PANEL_AT.x + half_panel.x:
		return "The frame doesn't stand proud of the panel."
	var card_half := MaybeRoom.SORRY_CARD * 0.5
	var card_reach := Vector2(card_half.y * lean_cos + card_half.z * lean_sin, card_half.z * lean_cos + card_half.y * lean_sin)
	for i: int in MaybeCase.episodes().size():
		var slot := MaybeRoom.wall_slot(i)
		if absf(slot.y - at.y) < reach.x + card_reach.x and absf(slot.z - at.z) < reach.y + card_reach.y:
			return "The frame overlaps card %d." % i
	return ""


## Slice 378: all nine cards, leaning by CARD_TILT, still fit on the honey panel, apart and inside it; extra cards stack on the last slot.
func test_wall_slots_fit_the_panel() -> String:
	var half_panel := MaybeRoom.WALL_PANEL * 0.5
	var half_card := MaybeRoom.SORRY_CARD * 0.5
	var lean_sin := sin(MaybeRoom.CARD_TILT)
	var lean_cos := cos(MaybeRoom.CARD_TILT)
	var reach := Vector2(half_card.y * lean_cos + half_card.z * lean_sin, half_card.z * lean_cos + half_card.y * lean_sin)
	var slots: Array[Vector3] = []
	for i: int in MaybeRoom.WALL_SLOTS:
		var at := MaybeRoom.wall_slot(i)
		var offset := at - MaybeRoom.WALL_PANEL_AT
		if absf(offset.y) + reach.x > half_panel.y + 0.001 or absf(offset.z) + reach.y > half_panel.z + 0.001:
			return "Card %d hangs off the panel at %s." % [i, at]
		if at.x <= MaybeRoom.WALL_PANEL_AT.x + half_panel.x:
			return "Card %d is behind the panel's face." % i
		for other: Vector3 in slots:
			if absf(other.y - at.y) < reach.x * 2.0 and absf(other.z - at.z) < reach.y * 2.0:
				return "Card %d overlaps another at %s." % [i, at]
		slots.append(at)
	if MaybeRoom.wall_slot(MaybeRoom.WALL_SLOTS + 3) != MaybeRoom.wall_slot(MaybeRoom.WALL_SLOTS - 1) \
			or MaybeRoom.wall_slot(-1) != MaybeRoom.wall_slot(0):
		return "Cards past the last slot should share it."
	return ""
