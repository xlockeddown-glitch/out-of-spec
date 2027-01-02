extends "res://tests/coop_farm.gd"
## The garden reads a finished farm. Check the places the games actually use,
## independently of the scenery's clearance list.

const SEEDS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 357, 369, 384, 823, 9001, 424242]


func _targets(farm: GameStateScript, day: int) -> Array[Vector2]:
	var out: Array[Vector2] = [Fishing.RACK, Fishing.BENCH, StationLayout.RIVER_BANK_AT,
			StationLayout.LAKE_SHORE_AT, RiverSpeedQuest.LANDING, RiverSpeedQuest.STAND, RiverSpeedQuest.BOARD,
			GameState.Bottles.BANK, DownstreamCase.RILL_AT]
	out.append_array(GameState.Bottles.COURSE)
	for early: bool in [false, true]:
		var roll := Forage.layout(farm.world_seed, day, early)
		for find: Dictionary in roll.finds + roll.homes:
			out.append(find.at)
	out.append_array(OldShapes.sites(farm.world_seed, day))
	out.append_array(SurveyNails.spots(farm, day))
	out.append_array(GameState.Gnats.spots(farm, day))
	for book: String in KeptSpots._games():
		var game: GDScript = KeptSpots._games()[book]
		for slot: int in game.COUNT:
			var at: Vector2 = game.place(farm, slot, day)
			if not at.is_finite():
				continue
			out.append(at)
			if game == PuffBoat:
				for step: int in range(12):
					for side: int in [-1, 0, 1]:
						out.append(PuffBoat.point(slot, at, side, step * 0.1))
	return out


func _clear(row: Dictionary, targets: Array[Vector2], lanes: Dictionary) -> String:
	var at: Vector2 = row.at
	var radius: float = row.radius
	if DrawnPaths.on_drawn_path(at, radius) or DrawnPaths.FootPaths.trail_inset(at) > -radius:
		return "On a path"
	for cell: Vector2i in StreetKit.cells(Rect2(at, Vector2.ZERO).grow(radius)):
		if cell in lanes or Footbridge.on_footprint(cell) or Structures.Lots.cells().has(cell):
			return "On a lane, bridge or lot"
	if row.kind == Waterside.JETTY:
		for m: int in range(floori(RiverSpeedQuest.tune().moor_m), ceili(RiverSpeedQuest.tune().end_m) + 1):
			if at.distance_to(RiverSpeedQuest.river_at(m)) < radius + RiverBoat.LONG_M:
				return "In the rowing course"
		if WestRiver.gap_m(at) > 0.0:
			return "A landing stands in walkable water"
	elif Fishing.by_river(at) or WestRiver.shore_m(at) < radius + Fishing.RIVER_REACH_M:
		return "On a fishing approach"
	for target: Vector2 in targets:
		if target.is_finite() and at.distance_to(target) < radius + 0.4:
			return "On a find, stand or water prompt at %s" % target
	return ""


## Check even pieces the layout would silently drop. The river's collision
## rectangles do not overlap, so their intersections must cover the whole box.
func test_planned_pieces_clear_trails_and_jetties_fit_inside_deep_water() -> String:
	var data := Waterside.table()
	var count := 0
	for entry: Array in data.pieces:
		var at := Vector2(entry[1], entry[2])
		var radius: float = data.models[entry[0]][0] * entry[4]
		if -DrawnPaths.FootPaths.trail_inset(at) < radius + data.numbers.path_margin_m:
			return "%s at %s is too close to the rounded trail" % [entry[0], at]
		if entry[0] != "jetty":
			continue
		count += 1
		var box := Rect2(at, Vector2.ZERO).grow(radius)
		var blocked := 0.0
		for block: Rect2 in WestRiver.blocks():
			blocked += box.intersection(block).get_area()
		if not is_equal_approx(blocked, box.get_area()):
			return "A corner of the jetty at %s is walkable" % at
		if not Waterside._water_clear({"at": at, "radius": radius, "kind": Waterside.JETTY}):
			return "The water check rejected the jetty at %s" % at
	return "" if count > 0 else "Missing jetties"


func test_twenty_seeds_leave_every_place_clear() -> String:
	var lanes := BigScatter.lane_cells()
	lanes.merge(BigScatter.branch_cells())
	var farm: GameStateScript = GameStateScript.new()
	var old_seed := GameState.world_seed
	var seen: Dictionary = {}
	var problem := ""
	for i: int in SEEDS.size():
		farm.world_seed = SEEDS[i]
		GameState.world_seed = farm.world_seed
		SurfaceScatter.reset()
		EnvScatter.reset()
		var day := i + 1
		var targets := _targets(farm, day)
		var dealt := hash(MapFillNear.dealt_layout(farm.world_seed))
		var rows := Waterside.candidates(farm.world_seed)
		Forage.layout(farm.world_seed, day, true)
		var morning := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
		var before := Waterside.layout(farm, day, rows)
		if morning != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
			problem = "Drawing the garden changed the dew morning on seed %d" % farm.world_seed
			break
		var land := before.filter(func(row: Dictionary) -> bool: return row.kind != Waterside.JETTY)
		if land.is_empty() or before.size() == land.size():
			problem = "Missing bank or landing on seed %d" % farm.world_seed
			break
		for row: Dictionary in before:
			seen[row.kind] = true
			var why := _clear(row, targets, lanes)
			if why != "":
				problem = "%s, %s at %s on seed %d" % [why, row.kind, row.at, farm.world_seed]
				break
		if problem != "":
			break
		if dealt != hash(MapFillNear.dealt_layout(farm.world_seed)) or targets != _targets(farm, day):
			problem = "Drawing the garden changed the deal on seed %d" % farm.world_seed
			break
		# An old path reaches the piece with its second cell, not its origin.
		var cell := Terrain.cell_at(land[0].at)
		var origin := cell - Vector2i.DOWN
		farm.structures[origin] = {"kind": "wide_path", "rot": 1}
		var after := Waterside.layout(farm, day, rows)
		if not farm.structures.has(origin) or after.any(func(row: Dictionary) -> bool:
			return cell in row.cells or origin in row.cells):
			problem = "A piece stood on a player's path on seed %d" % farm.world_seed
			break
		farm.structures.clear()
	farm.free()
	GameState.world_seed = old_seed
	SurfaceScatter.reset()
	EnvScatter.reset()
	if problem != "":
		return problem
	for kind: String in Waterside.table().models:
		if not seen.has(StringName(kind)):
			return "No %s was drawn in twenty gardens" % kind
	return ""


func test_model_bounds_and_lamp() -> String:
	var models: Dictionary = Waterside.table().models
	for kind: String in models:
		var bag := StreetKit.model(StringName(kind))
		if bag.verts.is_empty():
			return "Missing model for %s" % kind
		for v: Vector3 in bag.verts:
			if Vector2(v.x, v.z).length() > models[kind][0] or v.y > models[kind][1]:
				return "%s extends past the space it checks" % kind
		if kind == "jetty":
			var lit := false
			for color: Color in bag.colors:
				lit = lit or color.a > 0.0
			if not lit:
				return "The jetty lamp has no glowing glass"
	return ""


func test_batches_yield_to_edits_parking_and_morning() -> String:
	GameState.set_world_seed(357)
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var kit := StreetKit.new()
	Waterside.install(root, kit)
	var banks: Waterside = root.get_node("Waterside")
	var why := _mounted(banks, kit)
	root.free()
	kit.free()
	return why


func _mounted(banks: Waterside, kit: StreetKit) -> String:
	if banks.get_child_count() < 1 or banks.get_child_count() > 4:
		return "Expected at most four batches"
	for child: Node in banks.get_children():
		var part := child as MeshInstance3D
		if not part or part.get_child_count() or part.mesh.get_surface_count() != 1 or part.mesh.surface_get_material(0) != StreetKit.material():
			return "Each bank should be just one street mesh"
	var index := banks.shown.find_custom(func(row: Dictionary) -> bool: return row.kind == &"birch")
	if index < 0:
		return "Missing birch"
	var tree := banks.shown[index]
	var at: Vector2 = tree.at
	var cell := Terrain.cell_at(at)
	var soil := Vector3i(cell.x, 0, cell.y)
	var mesh: Mesh = banks._zones[tree.zone].mesh
	var spots: Array[Vector3] = [Vector3(at.x, at.y, 0.8)]
	kit.look_for_rovers(spots)
	kit.look_for_rovers(spots)
	banks._process(0.0)
	if tree in banks.shown or (tree.zone in banks._zones and banks._zones[tree.zone].mesh == mesh):
		return "A parked rover did not change the drawing"
	kit.look_for_rovers([] as Array[Vector3])
	banks._process(0.0)
	if tree not in banks.shown:
		return "The tree did not come back"
	for sample: Array in [[GameState.dug, cell, 1, GameState.terrain_changed],
			[GameState.stone_pieces, cell, StonePieces.PAD, GameState.stone_changed],
			[GameState.tilled_cells, soil, true, GameState.crops_changed],
			[GameState.plantings, soil, {"crop_id": "reed"}, GameState.crops_changed]]:
		var work: Dictionary = sample[0]
		var changed: Signal = sample[3]
		work[sample[1]] = sample[2]
		changed.emit()
		banks._process(0.0)
		var hidden := tree not in banks.shown and work.has(sample[1])
		work.erase(sample[1])
		changed.emit()
		banks._process(0.0)
		if not hidden or tree not in banks.shown:
			return "Edit or undo missed the tree at %s" % at
	var old_day := GameClock.get_day_index()
	var waits := GameClock.morning_waits
	GameClock.morning_waits = false
	GameClock.skip_to_next_morning()
	GameClock.morning_waits = waits
	banks._process(0.0)
	if banks._day != old_day + 1 or banks.shown != Waterside.layout(GameState, banks._day, banks.placed):
		return "Yesterday's garden survived the morning deal"
	return _morning_in_view(banks)


## A tree that comes back with the new day must not grow in front of somebody.
func _morning_in_view(banks: Waterside) -> String:
	var index := banks.shown.find_custom(func(row: Dictionary) -> bool: return row.kind == &"birch")
	var tree := banks.shown[index]
	var camera := Camera3D.new()
	banks.get_parent().add_child(camera)
	camera.make_current()
	camera.look_at_from_position(tree.pose.origin + Vector3(9, 9, 9), tree.pose.origin)
	banks.shown.erase(tree)
	banks._day -= 1
	banks._process(1.0)
	if tree in banks.shown:
		return "A tree grew in front of the camera"
	banks._changed()
	banks._process(1.0)
	if tree in banks.shown:
		return "An edit let a waiting tree grow in view"
	camera.look_at_from_position(tree.pose.origin + Vector3(9, 9, 9), tree.pose.origin + Vector3(18, 9, 18))
	banks._process(1.0)
	if tree not in banks.shown:
		return "The tree never came back after the camera turned away"
	return ""


func test_an_edit_does_not_deal_the_night_lights_again() -> String:
	GameState.set_world_seed(357)
	var day := GameClock.get_day_index()
	Waterside._places(GameState, day)
	var before := Waterside._glow
	GameState.dug[Vector2i(-30, 10)] = 1
	Waterside._places(GameState, day)
	var same := is_same(before, Waterside._glow)
	GameState.dug.erase(Vector2i(-30, 10))
	if not same:
		return "Digging dealt the night's lights again"
	Waterside._places(GameState, day + 1)
	var fresh := Waterside._glow
	return "" if fresh == GameState.Gnats.spots(GameState, day + 1) else "A new day kept the old lights"


func test_friends_see_the_same_pieces_before_and_after_building() -> String:
	return _play(_friends)


func _friends(host: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var day := GameClock.get_day_index()
	var rows := Waterside.candidates(host.world_seed)
	var before := Waterside.layout(host, day, rows)
	if before.is_empty() or before != Waterside.layout(copy, day, Waterside.candidates(copy.world_seed)):
		return "A joining guest got a different garden"
	host.stone = 10
	for row: Dictionary in before:
		if row.kind == Waterside.JETTY:
			continue
		var cell := Terrain.cell_at(row.at)
		var target := Vector3i(cell.x, 0, cell.y)
		if host.preview_structure(target, "fence", 0) != "":
			continue
		var why := host.place_structure(target, "fence", 0)
		if why != "":
			return why
		_host_sync.send_farm()
		if not _both(func() -> bool: return copy.structures.has(cell)):
			return "The guest did not get the fence"
		var after := Waterside.layout(host, day, rows)
		if row in after or not host.structures.has(cell) or after != Waterside.layout(copy, day, Waterside.candidates(copy.world_seed)):
			return "The fence did not replace the same piece on both farms"
		return ""
	return "No piece stood on buildable ground"
