extends RefCounted
## Slice 601: side doors alone: the table, there and back, the farm, a save, and every older area.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const Rooms: GDScript = preload("res://tests/helpers/side_door_rooms.gd")

var _swaps: Array[String] = []
var _landed: Vector2i


func _with_rooms(check: Callable) -> String:
	var held: Array = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from,
		WalkAreaScene.area_id, WalkAreaScene.arrive_cell]
	Rooms.add()
	_swaps.clear()
	var problem: String = check.call()
	Rooms.remove()
	CoopWalkers.forget()
	ZoneDepth.arrive_at = held[0]
	ZoneDepth.arrive_pending = held[1]
	ZoneDepth.arrive_from = held[2]
	WalkAreaScene.area_id = held[3]
	WalkAreaScene.arrive_cell = held[4]
	return problem


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## The room the last door led to (WalkAreaScene.area_id), with the walker put at `cell`.
func _scene(cell: Vector2i) -> WalkAreaScene:
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	scene.change_scene = func(path: String) -> void: _swaps.append(path)
	_root().add_child(scene)
	_landed = scene.area.world_to_cell(scene.walker.position)
	scene.walker.position = scene.area.cell_to_world(cell)
	return scene


## Uses the door at `cell` of the open room twice over. Says "" when it led to `room` at `land`.
func _through(cell: Vector2i, room: String, land: Vector2i) -> String:
	var from: String = WalkAreaScene.area_id
	var landed: Vector2i = WalkAreaScene.arrive_cell
	var scene: WalkAreaScene = _scene(cell)
	var problem: String = ""
	if landed != Vector2i(-1, -1) and _landed != landed:
		problem = "Landed at %s in %s, not %s." % [_landed, from, landed]
	_swaps.clear()
	scene.use_nearest()
	scene.use_nearest()
	scene.free()
	if problem == "" and (_swaps != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != room or WalkAreaScene.arrive_cell != land):
		return "%s to %s: went to %s at %s, swaps %s" % [from, room, WalkAreaScene.area_id, WalkAreaScene.arrive_cell, _swaps]
	return problem


func test_the_table_names_what_is_wrong_with_a_row() -> String:
	return _with_rooms(func() -> String:
		var a: Dictionary = Rooms.end(Rooms.ROOM_A, Vector2i(5, 1), Vector2i(4, 1), "In")
		var b: Dictionary = Rooms.end(Rooms.ROOM_B, Vector2i(1, 1), Vector2i(2, 1), "Out")
		var rows: Array = [
			["", "x", a, b],  # a second door between the same rooms
			["uses that id twice", Rooms.A_B, a, b],
			["unknown area", "x", Rooms.end("missing", Vector2i.ONE, Vector2i.ONE, "In"), b],
			["cell in a wall", "x", Rooms.end(Rooms.ROOM_A, Vector2i.ZERO, Vector2i.ONE, "In"), b],
			["off the floor", "x", Rooms.end(Rooms.ROOM_A, Vector2i.ONE, Vector2i(1, 0), "In"), b],
			["out of reach", "x", Rooms.end(Rooms.ROOM_A, Vector2i(1, 2), Vector2i(5, 2), "In"), b],
			["both ends", "x", a, Rooms.end(Rooms.ROOM_A, Vector2i.ONE, Vector2i.ONE, "Out")],
			["elevator room", "x", Rooms.end(ElevatorRooms.LOBBY_ID, Vector2i.ONE, Vector2i.ONE, "In"), b],
			["needs a text", "x", Rooms.end(Rooms.ROOM_A, Vector2i(5, 1), Vector2i(4, 1), ""), b],
			["needs a text", "x", Rooms.end(Rooms.ROOM_A, Vector2i(5, 1), Vector2i(4, 1), "W".repeat(33)), b],
			["outer room first", "x", a, Rooms.end(BShift.ID, Vector2i(5, 1), Vector2i(5, 1), "Out")],
			["farm spot", "x", a, { "area": "", "text": "Out" }],
		]
		for row: Array in rows:
			var why: String = SideRooms.problem({ "id": row[1], "ends": [row[2], row[3]] })
			if (row[0] == "") != (why == "") or (row[0] != "" and not why.contains(row[0])):
				return "Wanted '%s', got '%s'." % [row[0], why]
		return "")


func test_through_the_rooms_and_back_and_out_to_the_farm() -> String:
	return _with_rooms(func() -> String:
		WalkAreaScene.begin(BShift.ID, Transform3D.IDENTITY)
		for step: Array in [[Vector2i(5, 2), Rooms.ROOM_A, Vector2i(1, 2)], [Vector2i(1, 2), BShift.ID, Vector2i(5, 2)],
				[Vector2i(5, 2), Rooms.ROOM_A, Vector2i(1, 2)], [Vector2i(5, 2), Rooms.ROOM_B, Vector2i(2, 2)],
				[Vector2i(1, 2), Rooms.ROOM_A, Vector2i(4, 2)], [Vector2i(5, 2), Rooms.ROOM_B, Vector2i(2, 2)]]:
			var problem: String = _through(step[0], step[1], step[2])
			if problem != "":
				return problem
		var scene: WalkAreaScene = _scene(Vector2i(5, 2))
		_swaps.clear()
		scene.use_nearest()
		scene.use_nearest()
		scene.free()
		if _swaps != [SceneSwitcher.FARM_SCENE]:
			return "The farm door swapped to %s." % [_swaps]
		# B Shift's own arrival is still waiting, and must not win.
		var got: Dictionary = SideRooms.take_arrival()
		if got.get("spot") != Rooms.FARM_SPOT or BShift.take_arrival() or not SideRooms.take_arrival().is_empty():
			return "The farm door's arrival is taken once and drops the older one: %s" % got
		return "")


func test_a_swap_that_fails_leaves_the_player_where_they_were() -> String:
	return _with_rooms(func() -> String:
		for step: Array in [[BShift.ID, Vector2i(5, 2)], [Rooms.ROOM_B, Vector2i(5, 2)]]:
			WalkAreaScene.area_id = step[0]
			WalkAreaScene.arrive_cell = Vector2i(-1, -1)
			var scene: WalkAreaScene = _scene(step[1])
			_swaps.clear()
			scene.use_nearest()
			scene._cancel_stairs(scene._leave_undo[0], scene._leave_undo[1])
			var back: bool = WalkAreaScene.area_id == step[0] and SideRooms.take_arrival().is_empty()
			scene.use_nearest()
			scene.free()
			if not back or _swaps.size() != 2:
				return "A failed door in %s: back %s, swaps %s" % [step[0], back, _swaps]
		return "")


func test_out_of_air_and_shut_out_and_the_hatch_all_reach_the_farm() -> String:
	return _with_rooms(func() -> String:
		WalkAreaScene.begin(BShift.ID, Transform3D.IDENTITY)
		var wants: Array = [[Rooms.ROOM_B, Rooms.FARM_SPOT], [Rooms.ROOM_A, Vector3.INF]]
		for want: Array in wants:
			WalkAreaScene.area_id = want[0]
			var scene: WalkAreaScene = _scene(Vector2i(3, 1))
			scene.leave()
			scene.free()
			if SideRooms.take_arrival().get("spot") != want[1]:
				return "Out of air in %s." % want[0]
		WalkAreaScene.area_id = Rooms.ROOM_B
		var room: WalkAreaScene = _scene(Vector2i(3, 1))
		_swaps.clear()
		CoopWalkers._side_shut_out = true
		room._process(0.1)
		room._process(0.1)
		room.free()
		CoopWalkers._side_shut_out = false
		var got: Dictionary = SideRooms.take_arrival()
		if _swaps != [SceneSwitcher.FARM_SCENE] or got.get("word") != WalkAreaScene.SHUT_OUT_TEXT:
			return "A guest the host refuses goes back to the farm and is told: %s %s" % [_swaps, got]
		# In by a door from another place, out by B Shift's own hatch: the farm opens at that hatch.
		WalkAreaScene.begin(QuietHouse.ID, Transform3D.IDENTITY)
		WalkAreaScene.area_id = BShift.ID
		var shift: WalkAreaScene = _scene(Vector2i(1, 4))
		shift.leave()
		shift.free()
		return "" if not QuietHouse.take_arrival() and BShift.take_arrival() else "The hatch used is the one arrived at.")


func test_a_guest_shut_out_below_a_hatch_goes_back_to_that_hub() -> String:
	return _with_rooms(func() -> String:
		var held: Array = [GameState.rover_zone, GameState.rover_depth, GameState.player_places.duplicate(true)]
		var problem: String = ""
		for below: bool in [true, false]:
			var zone: String = AquiferDepth.ZONE if below else ""
			GameState.rover_zone = zone
			GameState.rover_depth = 0
			GameState.player_places[GameState.local_player_id] = [zone if below else ZonePresence.FARM, 0]
			WalkAreaScene.begin(AquiferCrawl.ID, Transform3D.IDENTITY)
			WalkAreaScene.area_id = Hairbreadth.ID
			var room: WalkAreaScene = _scene(Hairbreadth.INSIDE_LAND)
			_swaps.clear()
			CoopWalkers._side_shut_out = true
			room._process(0.1)
			room._process(0.1)
			room.free()
			CoopWalkers._side_shut_out = false
			var path: String = SceneSwitcher.AQUIFER_SCENE if below else SceneSwitcher.FARM_SCENE
			var word: String = WalkAreaScene.SHUT_OUT_HATCH_TEXT if below else WalkAreaScene.SHUT_OUT_TEXT
			var told: String = SideRooms.take_told()
			var at_hatch: bool = ZoneDepth.arrive_pending and ZoneDepth.arrive_from == AquiferCrawl.ID
			if problem == "" and (_swaps != [path] or told != word or at_hatch != below):
				problem = "Trip still on: %s. Went to %s, told '%s', at the hatch: %s" % [below, _swaps, told, at_hatch]
		GameState.rover_zone = held[0]
		GameState.rover_depth = held[1]
		GameState.player_places = held[2]
		return problem)


func test_the_farm_stands_the_player_at_the_door_and_leaves_the_rover() -> String:
	return _with_rooms(func() -> String:
		var parked := Transform3D(Basis.IDENTITY, Vector3(40.0, 1.0, 30.0))
		WalkAreaScene.begin(BShift.ID, parked)
		SideRooms.set_arrival(Rooms.B_FARM, "Side door word")
		var farm: Node = FarmScene.instantiate()
		_root().add_child(farm)
		var me: String = GameState.local_player_id
		var at: Vector3 = CoopWalkers.spot(CoopWalkers.out[me]) if CoopWalkers.out.has(me) else Vector3.INF
		var rover: Vector3 = farm._rover.global_position
		var told: bool = "Side door word" in farm._hud._log_lines
		farm.free()
		if Vector2(at.x, at.z).distance_to(Vector2(Rooms.FARM_SPOT.x, Rooms.FARM_SPOT.z)) > 0.1:
			return "The player stands at %s." % at
		if Vector2(rover.x - parked.origin.x, rover.z - parked.origin.z).length() > 0.1:  # its height settles
			return "The rover moved to %s." % rover
		return "" if told and not ZoneDepth.arrive_pending else "The word for the phone or the older arrival.")


func test_one_hint_names_the_door_on_one_line() -> String:
	return _with_rooms(func() -> String:
		var wide: Dictionary = Rooms.end(Rooms.ROOM_A, Vector2i(3, 3), Vector2i(3, 3), "W".repeat(SideRooms.TEXT_MAX))
		SideRooms.register({ "id": "test_side_wide", "ends": [wide, Rooms.end(Rooms.ROOM_B, Vector2i(3, 3), Vector2i(3, 3), "Out")] })
		WalkAreaScene.area_id = Rooms.ROOM_A
		WalkAreaScene.arrive_cell = Vector2i(-1, -1)
		var scene: WalkAreaScene = _scene(Vector2i(5, 2))
		scene._update_hint(10.0)
		var near_b: String = scene._hint.text
		scene.walker.position = scene.area.cell_to_world(Vector2i(3, 3))
		scene._hint_dirty = true
		scene._update_hint(10.0)
		var longest: String = scene._hint.text
		var font: Font = scene._hint.get_theme_font(&"font")
		var width: float = font.get_string_size(longest, HORIZONTAL_ALIGNMENT_LEFT, -1, scene._hint.get_theme_font_size(&"font_size")).x
		var labels: int = scene.find_children("HintLabel", "Label", true, false).size()
		var signs: Array = scene.find_children("*", "Label3D", true, false).filter(func(sign: Label3D) -> bool: return sign.text.begins_with("STAIRS"))
		scene.free()
		SideRooms.unregister("test_side_wide")
		if not near_b.contains("Into side B") or not longest.contains(wide["text"]):
			return "The hint must name the door in reach: '%s', '%s'" % [near_b, longest]
		if labels != 1 or not signs.is_empty():
			return "One hint label and no stairs sign: %d, %d" % [labels, signs.size()]
		for size: float in [1.0, 1.25]:
			if width > 1600.0 / size - 32.0:
				return "'%s' is %d wide at text size %s." % [longest, width, size]
		return "")


func test_a_save_inside_opens_on_the_farm() -> String:
	return _with_rooms(func() -> String:
		var held: Dictionary = SaveGame.snapshot()
		var held_scene: String = SaveGame.open_scene
		var tree: SceneTree = Engine.get_main_loop()
		var previous: Node = tree.current_scene
		var scene := Node.new()
		scene.scene_file_path = WalkAreaScene.SCENE_PATH
		tree.root.add_child(scene)
		tree.current_scene = scene
		WalkAreaScene.area_id = Rooms.ROOM_A
		var at: Vector3 = WalkArea.get_area(Rooms.ROOM_A).cell_to_world(Vector2i(3, 2))
		CoopWalkers.area_moved(Rooms.ROOM_A, at, 0.0, 0.0)
		var saved: PackedByteArray = var_to_bytes(SaveGame.snapshot())
		tree.current_scene = previous
		scene.free()
		var problem: String = SaveGame.restore(bytes_to_var(saved))
		var opened: String = SaveGame.open_scene
		var inside: bool = CoopWalkers.is_in_area(GameState.local_player_id)
		var place: String = GameState.place_of(GameState.local_player_id)
		SaveGame.restore(held)
		SaveGame.open_scene = held_scene
		if problem != "" or inside or place != ZonePresence.FARM or opened != SceneSwitcher.FARM_SCENE:
			return "%s opened '%s' in %s, inside %s" % [problem, opened, place, inside]
		return "")


## Area -> [has a hatch, the cells a walker may start at], as they were before side doors.
const OLDER: Dictionary = {
	"aquifer_crawl": [true, [Vector2i(2, 1)]],
	"b_shift": [true, [Vector2i(2, 4)]],
	"burrow_end": [true, [Vector2i(2, 4)]],
	"colony_ruin": [true, [Vector2i(2, 3), Vector2i(23, 2)]],
	"colony_ruin_upper": [false, [Vector2i(2, 2)]],
	"elevator_car": [false, []],
	"elevator_f1": [false, []],
	"elevator_f2": [false, []],
	"elevator_f3": [false, []],
	"elevator_f4": [false, []],
	"elevator_f5": [false, []],
	"elevator_lobby": [true, [Vector2i(2, 4), Vector2i(5, 2), Vector2i(9, 3), Vector2i(9, 3), Vector2i(9, 3), Vector2i(9, 3), Vector2i(9, 3), Vector2i(9, 3)]],
	"elevator_top": [false, []],
	"ice_crawl": [true, [Vector2i(2, 1)]],
	"lava_crawl": [true, [Vector2i(2, 1)]],
	"mine_crawl": [true, [Vector2i(2, 1)]],
	"olympus_crawl": [true, [Vector2i(2, 1)]],
	"polar_crawl": [true, [Vector2i(2, 5)]],
	"quiet_house": [true, [Vector2i(2, 4)]],
	"singing_cave": [true, [Vector2i(8, 9)]],
	"the_maybe": [true, [Vector2i(2, 4)]],
	"valles_crawl": [true, [Vector2i(1, 8)]],
	"vent_maze": [true, [Vector2i(2, 1)]],
}


func test_every_older_area_keeps_its_way_out_and_its_entry_cells() -> String:
	for id: String in OLDER:
		var area: WalkArea = WalkArea.get_area(id)
		var now: Array = [area.has_exit(), Array(WalkersScript._entry_cells(area), TYPE_NIL, &"", null)]
		if now != OLDER[id]:
			return "%s is now %s." % [id, now]
	return ""
