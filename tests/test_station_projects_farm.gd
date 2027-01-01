extends RefCounted
## Slices 1185 and 1186: the station projects in the real farm, ice caves, belt hub and canyon: what is drawn,
## what a walker can cross, the prompts and the page.

const ME: String = "player_1"
const BRIDGE: String = StationProjects.FOOTBRIDGE
const LAMPS: String = StationProjects.LAMP_LINE
const KETTLE: String = StationProjects.KETTLE_ROOM
const PICNIC: String = StationProjects.PICNIC_SPOT
const BELT: String = "asteroid_belt"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _state(id: String, stage: int, brought: bool = false, today: Array = []) -> void:
	var now: Dictionary = StationProjects.fresh()
	if stage >= 3:
		now.done[id] = 2
		now.day = GameClock.get_day_index()
		now.today = {id: today}
	else:
		now.open = id
		now.stage = stage
		if brought:
			for need: Dictionary in StationProjects.needs(id, stage):
				now.brought[need.item] = int(need.n)
	GameState.station_projects = now
	GameState.gem_pouch_changed.emit()


## Runs `body` with a live scene, and puts the farm, clock and walkers back.
func _live(path: String, zone: String, body: Callable) -> String:
	var kept: Array = [GameState.gem_state.duplicate(true), GameClock.elapsed_days, GameClock.paused, GameState.rover_zone, GameState.rover_depth,
			GameState.local_player_id, CoopWalkers.out.duplicate(true), GameState.player_places.duplicate(true), GameState.stone, GameState.harvest_bin.duplicate(true),
			GameState.shuttle_trips.duplicate(true), GameState.trip_on_foot, CoopWalkers.in_zone.duplicate(true), CoopWalkers.my_room]
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 13.0)
	GameState.local_player_id = ME
	GameState.rover_zone = zone
	GameState.rover_depth = 0
	GameState.station_projects = {}
	GameState.project_hold = {}
	if zone != "":
		GameState.player_places[ME] = [zone, 0]
	if zone == BELT:
		GameState.rover_zone = ""
		GameState.shuttle_trips[ME] = {"moon": BELT, "ends_at": GameClock.elapsed_days + 2.0, "expedition": true}
	GameState.trip_on_foot = zone == "valles_marineris"
	var scene: Node = (load(path) as PackedScene).instantiate()
	_tree().root.add_child(scene)
	SaveGame.farm_open = false
	for i: int in 3:
		await _tree().physics_frame
	var said: Variant = await body.call(scene)
	scene.free()
	GameState.gem_state = kept[0]
	GameClock.elapsed_days = kept[1]
	GameClock.paused = kept[2]
	GameState.rover_zone = kept[3]
	GameState.rover_depth = kept[4]
	GameState.local_player_id = kept[5]
	CoopWalkers.out = kept[6]
	GameState.player_places = kept[7]
	GameState.stone = kept[8]
	GameState.harvest_bin.assign(kept[9])
	GameState.shuttle_trips = kept[10]
	GameState.trip_on_foot = kept[11]
	CoopWalkers.in_zone = kept[12]
	CoopWalkers.my_room = kept[13]
	GameState.project_hold = {}
	return said if said is String else "The test stopped early."


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(ME, Vector3(at.x, Footbridge.ground(at, GameState.dug), at.y))
	for i: int in 3:
		await _tree().physics_frame


func test_each_stage_looks_different_and_only_the_last_one_carries() -> String:
	return await _live("res://scenes/main_farm.tscn", "", func(farm: Node) -> String:
		var bridge: Footbridge = farm.find_child("Footbridge", true, false)
		var board: ProjectBoard = farm.find_child("ProjectBoard", true, false)
		if bridge == null or board == null:
			return "The farm needs the bridge and the board."
		var counts: Array[int] = []
		var looks: Dictionary = {}
		for stage: int in 4:
			if stage == 0:
				GameState.station_projects = {}
				GameState.gem_pouch_changed.emit()
			else:
				_state(BRIDGE, stage)
			await _tree().physics_frame
			var drawn: Array = bridge.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion() and node.mesh != null)
			counts.append(drawn.size())
			looks[drawn.reduce(func(sum: int, node: MeshInstance3D) -> int: return sum + node.mesh.get_faces().size(), 0)] = stage
			if Footbridge.carries(Footbridge.MIDDLE) != (stage == 3):
				return "Stage %d carries: %s." % [stage, Footbridge.carries(Footbridge.MIDDLE)]
		if looks.size() != 4:
			return "Two stages look the same: %s." % looks
		if counts.max() > 24:
			return "Too many meshes for one bridge: %s." % [counts]
		return "")


## A real walker goes from one bank to the other over the finished bridge, and is stopped without it.
func test_a_walker_crosses_the_finished_bridge_and_not_the_river() -> String:
	return await _live("res://scenes/main_farm.tscn", "", func(farm: Node) -> String:
		for finished: bool in [false, true]:
			_state(BRIDGE, 3 if finished else 2)
			await _stand(Footbridge.world_of(7.2))
			var walker: Walker = farm._own_walker() as Walker
			if walker == null:
				return "Precondition: a walker on the farm."
			var way: Vector2 = (Footbridge.world_of(-1.0) - Footbridge.world_of(0.0)).normalized()
			var highest: float = -9.0
			for i: int in 400:
				walker.walk(Vector3(way.x, 0.0, way.y), 1.0 / 60.0)
				highest = maxf(highest, walker.global_position.y if absf(Footbridge.on_it(Vector2(walker.global_position.x, walker.global_position.z)).x) < 1.0 else -9.0)
				await _tree().physics_frame
				if Footbridge.on_it(Vector2(walker.global_position.x, walker.global_position.z)).x < -6.8:
					break
			var along: float = Footbridge.on_it(Vector2(walker.global_position.x, walker.global_position.z)).x
			if finished and (along > -6.8 or highest < Footbridge.surface_y(0.0) - 0.3):
				return "It should get across, on the deck: it is at %.2f and was %.2f high." % [along, highest]
			if not finished and along < 0.0:
				return "Without boards nobody gets over: %.2f." % along
		return "")


func test_the_board_and_the_place_say_what_the_key_does() -> String:
	return await _live("res://scenes/main_farm.tscn", "", func(farm: Node) -> String:
		await _stand(StationProjects.board_at() + Vector2(1.0, 1.0))
		if farm.verb_target().get("verb", "") != StationProjects.prompt(StationProjects.word("verb_board")):
			return "At the board: %s." % farm.verb_target()
		await _stand(StationProjects.site_at(BRIDGE))
		var want: Dictionary = {"ruin": "verb_ruin", "missing": "verb_look"}
		for state: String in ["ruin", "missing", "hold"]:
			if state == "ruin":
				GameState.station_projects = {}
			else:
				_state(BRIDGE, 1, state == "hold")
			if StationProjects.site_state(GameState, ME, BRIDGE) != state:
				return "Precondition: %s, got %s." % [state, StationProjects.site_state(GameState, ME, BRIDGE)]
			var verb: String = farm.verb_target().get("verb", "")
			var words: String = StationProjects.word(want[state]) if want.has(state) else StationProjects.word("verb_hold") % StationProjects.stages(BRIDGE)[1].hold
			if verb != StationProjects.prompt(words) or verb.left(1) != verb.left(1).to_upper():  # as "Read the job board"
				return "%s: %s." % [state, verb]
		var told: String = await StationProjects.press_site(GameState, BRIDGE)
		if GameState.project_hold.get("by", "") != ME or not StationProjects.stages(BRIDGE)[1].hold in told:
			return "The press lifts it and says so: %s" % told
		GameState.project_hold.at -= 60000
		CoopWalkers.tick(Time.get_ticks_msec())
		if StationProjects.built(GameState, BRIDGE) != 2:
			return "The prop finishes it."
		await _stand(StationProjects.site_at(BRIDGE, true))
		_state(BRIDGE, 3)
		if farm.verb_target().get("verb", "") != StationProjects.prompt(StationProjects.row(BRIDGE).daily.verb):
			return "On the bridge: %s." % farm.verb_target()
		return "")


## A guest presses while the host, whose hold isn't on the guest's screen yet, has the other end: the stage is up
## when the answer comes.
func test_nobody_is_told_to_hold_a_part_that_is_up() -> String:
	return await _live("res://scenes/main_farm.tscn", "", func(_farm: Node) -> String:
		_state(BRIDGE, 1, true)
		await _stand(StationProjects.site_at(BRIDGE))
		var kept: Array = [FarmCommands.guest, FarmCommands.remote]
		FarmCommands.guest = true
		FarmCommands.remote = func(_command: StringName, _args: Array) -> String:
			_state(BRIDGE, 2)
			return ""
		var told: String = await StationProjects.press_site(GameState, BRIDGE)
		FarmCommands.guest = kept[0]
		FarmCommands.remote = kept[1]
		if StationProjects.built(GameState, BRIDGE) != 2:
			return "Precondition: the host finished it."
		return "" if told == "" else "It is up: %s" % told)


## Ore and silk come and go while the page is open: dug by a friend, or traded.
func test_the_open_page_follows_ore_and_silk() -> String:
	return await _live("res://scenes/main_farm.tscn", "", func(farm: Node) -> String:
		var kept: Array = [GameState.crystal_ore, GameState.optical_silk_spools]
		GameState.crystal_ore = 0
		GameState.optical_silk_spools = 0
		_state(BRIDGE, 1)
		await _stand(StationProjects.board_at() + Vector2(1.0, 1.0))
		ProjectBoardUI.open_for(farm)
		for i: int in 3:
			await _tree().process_frame
		var page: ProjectBoardUI = _tree().get_first_node_in_group(ProjectBoardUI.GROUP)
		var said: String = "" if page != null else "It opens at the board."
		for thing: Array in [["crystal_ore", "crystal_ore", GameState.ore_changed], ["silk", "optical_silk_spools", GameState.silk_changed]]:
			for n: int in [3, 0]:
				if said != "":
					break
				GameState.set(thing[1], n)
				(thing[2] as Signal).emit(n)
				for i: int in 3:
					await _tree().process_frame
				var bring: Button = page.button_for("bring_" + thing[0])
				var can: bool = bring != null and not bring.disabled
				if can != (n > 0):
					said = "With %d %s on the farm the key works: %s." % [n, thing[0], can]
		GameState.crystal_ore = kept[0]
		GameState.optical_silk_spools = kept[1]
		return said)


func test_the_page_starts_and_brings_by_key_and_fits() -> String:
	var root: Window = _tree().root
	var size: Array = [root.size, root.content_scale_size]
	var zoom: PhoneZoom = null
	if root.find_children("*", "CanvasLayer", true, false).all(func(it: Node) -> bool: return not it is PhoneZoom):
		zoom = PhoneZoom.new()
		root.add_child(zoom)
	var said: String = await _live("res://scenes/main_farm.tscn", "", func(farm: Node) -> String:
		GameState.stone = 7
		await _stand(StationProjects.board_at() + Vector2(1.0, 1.0))
		for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			root.size = dim
			root.content_scale_size = GameSettings.units_for(dim)
			GameState.station_projects = {}
			GameState.stone = 7
			for i: int in 3:
				await _tree().process_frame
			if not ProjectBoardUI.open_for(farm):
				return "It opens at the board."
			for i: int in 3:
				await _tree().process_frame
			var page: ProjectBoardUI = _tree().get_first_node_in_group(ProjectBoardUI.GROUP)
			if page.button_for("start_" + LAMPS) != null and not page.button_for("start_" + LAMPS).disabled and not GameState.zones_unlocked.has("ice_caves"):
				return "The caves are closed: that one waits."
			for id: String in StationProjects.ids():
				if page.find_children("*", "Label", true, false).all(func(label: Label) -> bool: return label.text != StationProjects.row(id).name):
					return "%s isn't on the list." % id
			page.button_for("start_" + BRIDGE).pressed.emit()
			for i: int in 4:
				await _tree().process_frame
			if StationProjects.open_id(GameState) != BRIDGE:
				return "The key starts it."
			var bring: Button = page.button_for("bring_stone")
			if bring == null or bring.disabled:
				return "There is stone to bring."
			bring.pressed.emit()
			bring.pressed.emit()
			for i: int in 4:
				await _tree().process_frame
			if GameState.stone != 0 or StationProjects.brought(GameState, "stone") != 7:
				return "Seven stones go, once: %s." % GameState.station_projects
			_state(BRIDGE, 1)
			page._refresh()
			for i: int in 4:
				await _tree().process_frame
			await _tree().create_timer(PhoneZoom.LOOK_EVERY * 3.0, true, false, true).timeout
			for button: Button in page._stops:
				var box: Rect2 = root.get_final_transform() * button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)
				if box.position.x < -0.5 or box.end.x > dim.x + 0.5:
					return "%s at %s: a button is off the side of the page: %s." % [button.text, dim, box]
				if dim.y >= 720 and (box.position.y < -0.5 or box.end.y > dim.y + 0.5):  # a phone scrolls up and down
					return "%s at %s: a button is off the page: %s." % [button.text, dim, box]
				if box.size.y < 47.5:
					return "%s at %s is only %.1f px high." % [button.text, dim, box.size.y]
			CoopWalkers.stand(ME, Vector3.ZERO)
			for i: int in 3:
				await _tree().process_frame
			if _tree().get_first_node_in_group(ProjectBoardUI.GROUP) != null:
				return "Away from the board it closes."
			await _stand(StationProjects.board_at() + Vector2(1.0, 1.0))
		return "")
	root.size = size[0]
	root.content_scale_size = size[1]
	if zoom != null:
		zoom.free()
	return said


func _settle() -> void:
	for i: int in 3:
		await _tree().physics_frame
		await _tree().process_frame


## How many triangles are drawn below `place` now.
func _faces(place: Node) -> int:
	var sum: int = 0
	for node: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
		if not node.is_queued_for_deletion() and node.mesh != null:
			sum += node.mesh.get_faces().size()
	return sum


func test_the_kettle_room_works_by_its_key_at_the_belt_hub() -> String:
	return await _live(SceneSwitcher.BELT_SCENE, BELT, func(hub: BeltHub) -> String:
		var looks: Dictionary = {}
		var want: Array[String] = [StationProjects.word("verb_ruin"), StationProjects.word("verb_look"), StationProjects.word("verb_look"), StationProjects.row(KETTLE).daily.verb]
		hub.walker.position = KettleRoom.MIDDLE + Vector3(1.6, 0.05, 1.9)
		for stage: int in 4:
			if stage == 0:
				GameState.station_projects = {}
				GameState.gem_pouch_changed.emit()
			else:
				_state(KETTLE, stage)
			await _settle()
			looks[_faces(hub.kettle_room)] = stage
			if not hub.kettle_click.enabled or hub.kettle_click.verb != StationProjects.prompt(want[stage]):
				return "Stage %d: %s, '%s', %s, %s, %s." % [stage, hub.kettle_click.enabled, hub.kettle_click.verb, CoopWalkers.my_room, hub.walker.position, GameState.shuttle_trips]
		if looks.size() != 4:
			return "Two stages look the same: %s." % looks
		if hub.kettle_click.position.y < 3.0:
			return "The prompt would cover the gauge."
		_state(KETTLE, 2, true)
		await _settle()
		hub.kettle_click.clicked.emit()
		await _tree().physics_frame
		if GameState.project_hold.get("by", "") != ME or hub.kettle_room._held.is_empty():
			return "The key pushes the bellows: %s." % GameState.project_hold
		var first: float = GameState.project_hold.work[0]
		hub.kettle_click.clicked.emit()
		await _tree().physics_frame
		if GameState.project_hold.work[0] <= first:
			return "A second push makes it hotter."
		hub.walker.position = KettleRoom.MIDDLE + Vector3(-9.0, 0.05, 0.0)
		await _settle()
		CoopWalkers.tick(Time.get_ticks_msec())
		return "" if not hub.kettle_click.enabled and GameState.project_hold.is_empty() else "Away from it there is no key, and nobody pumps: %s." % GameState.project_hold)


func test_the_picnic_spot_works_by_its_key_in_the_canyon() -> String:
	return await _live("res://scenes/valles_marineris.tscn", "valles_marineris", func(canyon: Node) -> String:
		var spot: PicnicSpot = canyon.find_child("PicnicSpot", true, false)
		if spot == null:
			return "The canyon needs its picnic spot."
		var middle: Vector2 = VallesDepth.picnic_at()
		var stand := func(at: Vector2) -> void:
			CoopWalkers.out.erase(ME)
			CoopWalkers.in_zone[ME] = {"zone": "valles_marineris", "depth": 0, "pose": [at.x, 0.0, at.y, 0.0, 0.0]}
		stand.call(middle)
		var looks: Dictionary = {}
		var want: Array[String] = [StationProjects.word("verb_ruin"), StationProjects.word("verb_look"), StationProjects.word("verb_look"), StationProjects.row(PICNIC).daily.verb]
		for stage: int in 4:
			if stage == 0:
				GameState.station_projects = {}
				GameState.gem_pouch_changed.emit()
			else:
				_state(PICNIC, stage)
			await _tree().process_frame
			looks[_faces(spot)] = stage
			var near: Dictionary = canyon._valles_near()
			if near.get("kind", "") != "project" or canyon._hub_verb(near) != StationProjects.prompt(want[stage]):
				return "Stage %d: %s." % [stage, near]
		if looks.size() != 4:
			return "Two stages look the same: %s." % looks
		_state(PICNIC, 1, true)
		for peg: Vector2 in StationProjects.peg_spots():
			stand.call(middle + peg)
			for knock: int in int(StationProjects.number("pegs", "knocks")):
				var near: Dictionary = canyon._valles_near()
				if near.get("id", "") != "peg":
					return "At a peg: %s." % near
				canyon._use_picnic()
				await _tree().process_frame
		return "" if StationProjects.built(GameState, PICNIC) == 2 else "Twelve knocks put the awning up: %s." % GameState.project_hold)


func test_both_places_keep_clear_of_what_is_there() -> String:
	return await _live("res://scenes/valles_marineris.tscn", "valles_marineris", func(_canyon: Node) -> String:
		var held: int = GameState.world_seed
		var said: String = ""
		for seed: int in [1, 357, 424242, 77]:
			GameState.set_world_seed(seed)
			var plan: Dictionary = VallesDepth.plan()
			var at: Vector2 = VallesDepth.picnic_at()
			for other: String in ["hatch", "sign"]:
				var there: Vector3 = TunnelRock.at_in(VallesDepth.hub_grid(), plan[other])
				if at.distance_to(Vector2(there.x, there.z)) < PicnicSpot.CLEAR_M + 2.0:
					said = "World %d: the %s is %.1f m from the picnic spot." % [seed, other, at.distance_to(Vector2(there.x, there.z))]
		GameState.set_world_seed(held)
		return said)


func test_the_lamps_hang_light_and_go_out() -> String:
	return await _live("res://scenes/ice_caves.tscn", "ice_caves", func(caves: Node) -> String:
		var line: LampLine = caves.find_child("LampLine", true, false)
		if line == null:
			return "The caves need the lamp line."
		_state(LAMPS, 0)
		var at: Vector2 = StationProjects.site_at(LAMPS)
		CoopWalkers.out.erase(ME)
		CoopWalkers.in_zone[ME] = {"zone": "ice_caves", "depth": 0, "pose": [at.x, 0.0, at.y, 0.0, 0.0]}
		var near: Dictionary = caves._ice_near()
		if near.get("kind", "") != "project" or caves._hub_verb(near) != "See what is missing":
			return "At the wall: %s, %s." % [near, caves._hub_verb(near)]
		_state(LAMPS, 3)
		if line._lamps.size() != LampLineLook.POSTS.size() or line.find_child("Pool", true, false) != null:
			return "Finished, and dark until somebody lights them."
		_state(LAMPS, 3, false, [ME])
		for i: int in LampLineLook.POSTS.size() + 2:
			line._process(1.0)
		if line.find_children("Pool", "", true, false).size() != LampLineLook.POSTS.size():
			return "All of them burn."
		GameClock.elapsed_days += 1.0
		line._on_day(0)
		CoopWalkers.in_zone.erase(ME)
		return "" if line.find_children("Pool", "", true, false).filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).is_empty() else "The next day they are out.")
