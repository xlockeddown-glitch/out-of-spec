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
	var order: Array[String] = ["air_mail", "second_nose", "hiccuping_heater", "seed_cannon", "the_noon_door", "the_great_turnip_duel"]
	var heater := room.find_child("Heater", true, false) as Node3D
	var cannon := room.find_child("SeedCannon", true, false) as Node3D
	var door := room.find_child("NoonDoor", true, false) as Node3D
	var weigher := room.find_child("DuelScale", true, false) as Node3D
	var dial := room.find_child("Dial", true, false) as Label3D
	var beans := room.find_child("CeilingBeans", true, false) as Node3D
	if heater == null or cannon == null or door == null or weigher == null or dial == null or beans == null \
			or room.sorry_cards.size() != order.size() or door.get_child_count() == 0 or weigher.get_child_count() == 0:
		return "The heater, cannon, door, scale, dial, beans or sorry cards are missing."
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
					["door", door], ["scale", weigher]]:
				var node: Node3D = pair[1]
				if node.visible and node.position.is_equal_approx(spot):
					at_spot += 1
					if pair[0] != here:
						return "%s: the %s is at the spot, not the %s." % [label, pair[0], here]
			if at_spot != 1:
				return "%s: %d machines at the spot." % [label, at_spot]
			var heater_seen := solved > 2 or (solved == 2 and open)
			# The cannon, door and scale have nowhere to wait, so they only show at the spot (slice 378).
			if heater.visible != heater_seen or cannon.visible != (here == "cannon") or door.visible != (here == "door") \
					or weigher.visible != (here == "scale"):
				return "%s: the heater, cannon, door or scale shows at the wrong time." % label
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
		if heater.visible or cannon.visible or door.visible or weigher.visible or room.sorry_cards.values().filter(func(c: Node3D) -> bool: return c.visible).size() != old.size():
			return "An old save %s shows the wrong room." % [old]
	GameState.maybe_state = MaybeCase.clean()
	GameState.maybe_changed.emit()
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
