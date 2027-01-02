extends RefCounted
## Slice 1268: the closed shop fronts round Station Square. They are the first solid things on open
## ground, so what players have, what can be found and where people are always comes first.

const Ground := preload("res://tests/test_groundfall_ui.gd")
const Net := preload("res://tests/test_claim_coop.gd")
const SEEDS: Array[int] = [357, 7]
## From a road's middle, and from a person's round or a footpath.
const ROAD_M: float = 3.0
const WALK_M: float = 1.0
## How far behind a front the camera cannot see the ground.
const HIDES_M: float = 6.0
const WEED: Dictionary = {"crop_id": "dust_turnip", "planted_day": 0, "planted_at": 0.0, "days_grown": 3, "setpoint": 0.2,
		"out_of_band_days": 0, "out_today": false, "advance": 0}


func _stands(farm: Node = GameState) -> Array:
	return range(TownFronts.rows().size()).map(func(k: int) -> bool: return TownFronts.stands(farm, k))


func _ids(on: Array) -> String:
	return ", ".join(range(on.size()).filter(func(k: int) -> bool: return on[k]).map(func(k: int) -> String: return TownFronts.rows()[k]["id"]))


## The first fronts that stand, by index.
func _up(count: int, farm: Node = GameState) -> Array[int]:
	var out: Array[int] = []
	for k: int in TownFronts.rows().size():
		if out.size() < count and TownFronts.stands(farm, k):
			out.append(k)
	return out


func _at(k: int) -> Vector2:
	return TownFronts.rows()[k]["at"]


func _pose(at: Vector2) -> Array:
	return [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


## How far the line comes from the nearest edge of a front.
func _gap(row: Dictionary, line: Array) -> float:
	var near: float = INF
	for i: int in line.size() - 1:
		var steps: int = maxi(ceili((line[i] as Vector2).distance_to(line[i + 1]) * 4.0), 1)
		for n: int in steps + 1:
			near = minf(near, PuckerLook.plan_gap_m(row["plan"], (line[i] as Vector2).lerp(line[i + 1], float(n) / steps)))
	return near


func _reseed(world_seed: int) -> void:
	GameState.world_seed = world_seed
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()


func test_plots_leave_roads_rounds_doors_and_finds_clear() -> String:
	var walks: Array = DrawnPaths.FootPaths.lines().values()
	for who: Dictionary in DataManager.get_value(&"npc_rounds", "characters", []):
		var line: Array = who["route"].filter(func(p: Array) -> bool: return p[0] == "farm").map(func(p: Array) -> Vector2: return Vector2(p[1], p[2]))
		if not line.is_empty():
			walks.append(line + [line[0]])
	var others: Array[Rect2] = []
	for row: Dictionary in StreetKit.rows():
		others.append(StreetKit.footprint(row))
	others.append_array(DrawnPosts._solid_boxes())
	for row: Dictionary in TownFronts.plots():
		for line: Array in BiomeData.road_lines():
			if _gap(row, line) < ROAD_M:
				return "%s is %.2f m from a road's middle." % [row["id"], _gap(row, line)]
		for line: Array in walks:
			if _gap(row, line) < WALK_M:
				return "%s is %.2f m from where people walk." % [row["id"], _gap(row, line)]
		for cell: Vector2i in row["cells"]:
			if BiomeMarkers.is_blocked_cell(cell) or Structures.Lots.cells().has(cell):
				return "%s stands on a marker or a lot." % row["id"]
		for box: Rect2 in others:
			if TownFronts._meets(row["plan"], box):
				return "%s stands in something at %s." % [row["id"], box]
		for door: Dictionary in DrawnPaths.aprons():
			for p: Vector2 in row["plan"]:
				if DrawnPosts._in_front(p, door["at"], door["out"], door["half"] + 0.5, DrawnPosts.DOOR_FRONT_M):
					return "%s stands in front of a door." % row["id"]
		for other: Dictionary in TownFronts.plots():
			if other != row and not Geometry2D.intersect_polygons(row["plan"], other["plan"]).is_empty():
				return "%s stands in %s." % [row["id"], other["id"]]
	var was: int = GameState.world_seed
	var problem := ""
	for world_seed: int in SEEDS:
		_reseed(world_seed)
		var ground := FarmBorders.open_ground(world_seed)
		for row: Dictionary in TownFronts.rows():
			for cell: Vector2i in row["cells"]:
				if ground.is_free((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M, 0.25, {cell: true} as Dictionary[Vector2i, bool]):
					problem = "With seed %d a find could lie under %s." % [world_seed, row["id"]]
	_reseed(was)
	return problem


## Boards, doors, work spots and labels, also the ones a later quest brings out.
func test_no_front_or_piece_takes_or_hides_a_place_to_use() -> String:
	return await Ground.new()._on_the_farm(func(_world: RefCounted, farm: Node) -> String: return _places_to_use(farm))


func _places_to_use(farm: Node) -> String:
	var seen: int = 0
	var fronts := farm.find_child("TownFronts", true, false) as TownFronts
	var plots := TownFronts.rows().duplicate()
	# The lake trail can have a find right on a plot. That cottage must be absent.
	for k: int in range(plots.size(), TownFronts.plots().size()):
		if fronts.shown[k]:
			plots.append(TownFronts.plots()[k])
	for node: Node in farm.find_children("*", "Node3D", true, false):
		var path: String = str(farm.get_path_to(node))
		if not (node is Clickable or node is Label3D or node is CollisionShape3D) or path.contains("TownFronts") or path.contains("StreetKit"):
			continue
		var at := Vector2(node.global_position.x, node.global_position.z)
		var point: Array[Vector2] = [at, at]
		var used: bool = not node is CollisionShape3D or path.contains("ProjectBoard")
		for row: Dictionary in plots:
			if at.distance_to(row["at"]) > 9.0:
				continue
			seen += 1
			if _gap(row, point) < (1.3 if used else 0.9):
				return "%s is %.2f m from %s." % [row["id"], _gap(row, point), path]
			# The camera looks from +x and +z, so a front on that side stands in the way.
			var off: Vector2 = (row["at"] as Vector2 - at).rotated(-PI / 4.0)
			if used and off.x > 0.0 and off.x < HIDES_M and absf(off.y) < 2.2:
				return "%s hides %s." % [row["id"], path]
		for piece: Dictionary in StreetKit.rows():
			if used and StreetKit.footprint(piece).grow(0.3).has_point(at):
				return "The %s at %s stands at %s." % [piece["kind"], piece["at"], path]
	return "" if seen > 5 else "Only %d places near the fronts." % seen


func test_every_front_is_small_closed_and_one_drawing() -> String:
	var words: Array[String] = []
	for row: Dictionary in TownFronts.rows():
		var mesh: Mesh = TownFronts.look_of(row).mesh()
		if mesh.get_surface_count() != 1 or mesh.get_aabb().end.y > 4.0:
			return "%s takes %d draws and is %.1f m tall." % [row["id"], mesh.get_surface_count(), mesh.get_aabb().end.y]
		if not row["note"] in ["Closed", "Closed today", "Back soon"]:
			return "%s does not say that it is closed." % row["id"]
		if row["words"] in words:
			return "Two fronts say %s." % row["words"]
		words.append(row["words"])
		# The floor is above the ground at every corner, and what is under it reaches down to the lowest.
		var pose: Transform3D = TownFronts.pose_of(row)
		for p: Vector2 in row["plan"]:
			var gap: float = pose.origin.y - Terrain.height(p, {} as Dictionary[Vector2i, int])
			if gap < -0.02 or gap > TownFronts.number("deep_m"):
				return "%s is %.2f m over the ground at a corner." % [row["id"], gap]
	return "" if words.size() in range(6, 9) else "There are %d fronts." % words.size()


func test_most_fronts_stand_on_a_new_farm() -> String:
	return await Ground.new()._on_the_farm(func(_world: RefCounted, farm: Node) -> String:
		var was: int = GameState.world_seed
		var least: int = 99
		for world_seed: int in SEEDS:
			_reseed(world_seed)
			for day: int in [1, 7, 20]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)
				least = mini(least, _stands().count(true))
		_reseed(was)
		if not (farm.find_child("TownFronts", true, false) is TownFronts):
			return "The farm has no shop fronts."
		return "" if least >= 3 else "On some day only %d fronts stand." % least)


## A farm from before the fronts: a building, a crop, a hole, a stone path and a parked rover on five plots.
func test_an_old_save_keeps_everything_and_a_cleared_plot_gets_its_front() -> String:
	return await Ground.new()._on_the_farm(_old_save)


func _old_save(world: RefCounted, farm: Node) -> String:
	var fronts := farm.find_child("TownFronts", true, false) as TownFronts
	var up: Array[int] = _up(4)
	if up.size() < 4:
		return "Only %s stand to begin with." % _ids(_stands())
	var cells: Array = up.map(func(k: int) -> Vector2i: return Terrain.cell_at(_at(k)))
	var rover: String = GameState.rover_for("player_1")
	var before: Transform3D = GameState.rover_transforms[rover]
	GameState.structures[cells[0]] = {"kind": "fence", "rot": 0, "wear": 0, "day_built": 0, "repaired_day": -1, "upgraded": false}
	GameState.plantings[Vector3i(cells[1].x, 0, cells[1].y)] = WEED.duplicate()
	GameState.dug[cells[2]] = 1
	await world._park(farm, _at(up[3]))
	GameState.rover_transforms[rover] = Transform3D(Basis.IDENTITY, (farm.get(&"_rover") as Node3D).global_position)
	var whole: Dictionary = SaveGame.snapshot()
	var save: Dictionary = whole["farm"]
	SaveGame.restore(whole.duplicate(true))
	await world._frames(4)
	fronts.refresh()
	var kept: Dictionary = SaveGame.snapshot()["farm"]
	for key: String in ["structures", "plantings", "dug", "stone_pieces"]:
		if str(kept.get(key)) != str(save.get(key)) or not save.has(key):
			return "Loading the farm changed %s from %s to %s." % [key, str(save.get(key)).left(300), str(kept.get(key)).left(300)]
	# Any load sets a rover down on its wheels, so only its height may differ.
	if GolfCart.flat(GameState.rover_transforms[rover].origin).distance_to(_at(up[3])) > 0.01:
		return "Loading the farm moved the rover to %s." % GameState.rover_transforms[rover].origin
	for k: int in up:
		if fronts.shown[k] or fronts.bodies[k].collision_layer != 0:
			return "%s stands on a player's things." % TownFronts.rows()[k]["id"]
	if GameState.dig_problem(cells[1]) == TownFronts.table()["dig"]:
		return "A front that isn't there refuses a shovel."
	# The plots are cleared one after another.
	GameState.structures.erase(cells[0])
	GameState.plantings.erase(Vector3i(cells[1].x, 0, cells[1].y))
	GameState.dug.erase(cells[2])
	await world._park(farm, GolfCart.flat(before.origin))
	GameState.rover_transforms[rover] = before
	GameState.structures_changed.emit()
	await world._frames(4)
	fronts.refresh()
	for k: int in up:
		if not fronts.shown[k] or fronts.bodies[k].collision_layer != Ford.LAYER_WORLD:
			return "%s does not stand on the cleared plot." % TownFronts.rows()[k]["id"]
	# Now nobody digs, builds or paves there.
	var cell := Vector3i(cells[0].x, 0, cells[0].y)
	var said: Array[String] = [GameState.dig_problem(cells[0]), GameState.place_stone(cell, 0, "player_1"), GameState._structure_problem(cells[0], "fence", 0, "player_1")]
	return "" if said == [TownFronts.table()["dig"], TownFronts.table()["build"], TownFronts.table()["build"]] else "Dig, pave, build: %s" % [said]


func test_a_front_waits_until_nobody_stands_there() -> String:
	return await Ground.new()._on_the_farm(_somebody)


func _somebody(world: RefCounted, farm: Node) -> String:
	var fronts := farm.find_child("TownFronts", true, false) as TownFronts
	var k: int = _up(1)[0]
	var row: Dictionary = TownFronts.rows()[k]
	var cell: Vector2i = Terrain.cell_at(_at(k))
	var away: Vector2 = _at(k) + Vector2(0, 9)
	var half: Vector2 = row["half"]
	var wall: Vector2 = _at(k) + Vector2(0, half.y + Walker.RADIUS_M).rotated(-row["turn"])
	for spot: Array in [[_at(k), false], [_at(k) + Vector2(0, half.y - 0.1).rotated(-row["turn"]), false], [wall, true], [away, true]]:
		# Ore lies there while they come, and is gone once they are there.
		GameState.new_pockets.append(cell)
		fronts.refresh()
		# Off the farm and back, or the walker goes on from where it was.
		GameState._walkers().out.erase(GameState.local_player_id)
		await world._frames(3)
		await world._stand(spot[0])
		GameState.new_pockets.erase(cell)
		for wait: int in 60:
			var pose: Array = GameState._walkers().out[GameState.local_player_id]
			if Vector2(pose[0], pose[2]).distance_to(spot[0]) < 0.05:
				break
			await world._frames(1)
		fronts.refresh()
		if fronts.shown[k] != spot[1] or (fronts.bodies[k].collision_layer != 0) != spot[1]:
			return "With a player at %s the front is %s." % [spot[0], fronts.shown[k]]
	# A rover and a cart, half on the plot.
	var rover: String = GameState.rover_for("player_1")
	var was: Transform3D = GameState.rover_transforms[rover]
	# The plot is empty while it drives on, or the wall would push the rover off again.
	GameState.new_pockets.append(cell)
	fronts.refresh()
	await world._frames(3)
	await world._park(farm, _at(k) + Vector2(1.2, 0))
	GameState.rover_transforms[rover] = Transform3D(Basis.IDENTITY, (farm.get(&"_rover") as Node3D).global_position)
	GameState.new_pockets.erase(cell)
	fronts.refresh()
	if TownFronts.stands(GameState, k):
		return "A front goes up on a parked rover, %s from its middle." % (GolfCart.flat(GameState.rover_transforms[rover].origin) - _at(k))
	await world._park(farm, GolfCart.flat(was.origin))
	GameState.rover_transforms[rover] = was
	GameState.carts["player_9"] = {"at": Transform3D(Basis.IDENTITY, Vector3(_at(k).x, 0, _at(k).y))}
	var on_cart: bool = TownFronts.stands(GameState, k)
	GameState.carts.erase("player_9")
	if on_cart:
		return "A front goes up on a parked cart."
	return "" if TownFronts.stands(GameState, k) else "The front never comes back."


## Places that today's games use, and ore that grew back, keep a plot open.
func test_what_can_be_found_today_comes_first() -> String:
	return await Ground.new()._on_the_farm(func(_world: RefCounted, _farm: Node) -> String:
		var up: Array[int] = _up(2)
		GameState.new_pockets.append(Terrain.cell_at(_at(up[0])))
		if TownFronts.stands(GameState, up[0]):
			return "A front stands on ore."
		GameState.new_pockets.clear()
		var was: int = GameState.world_seed
		var held: int = 0
		for world_seed: int in SEEDS:
			_reseed(world_seed)
			for day: int in range(1, 41, 3):
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 21.5)
				if not GameState.forage_night():
					return "It is not night."
				var spots: Array[Vector2] = SurveyNails.spots(GameState, day) + GameState.Gnats.spots(GameState, day)
				for id: String in KeptSpots._games():
					if KeptSpots._games()[id] != PollenPuffs:
						for slot: int in KeptSpots._games()[id].COUNT:
							spots.append(KeptSpots._games()[id].place(GameState, slot, day))
				for meeting: Dictionary in Meetings.for_day(world_seed, day):
					spots.append(meeting.at)
				for k: int in TownFronts.rows().size():
					for at: Vector2 in spots:
						if at.is_finite() and PuckerLook.plan_gap_m(TownFronts.rows()[k]["plan"], at) < 1.0:
							held += 1
							if TownFronts.stands(GameState, k):
								return "With seed %d on day %d, %s stands on today's place at %s." % [world_seed, day, TownFronts.rows()[k]["id"], at]
		_reseed(was)
		return "" if held > 0 else "No place of a day ever came near a front, so this proves nothing.")


## Every game works out the fronts for itself. Nothing is sent, so they must come out the same.
func test_two_players_and_a_late_joiner_see_the_same_fronts() -> String:
	var net: Net = Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var copy: Node = guest.commands.state
		var same: Callable = func(ends: Array, what: String) -> String:
			net._host_sync.send_farm()
			var met: bool = net._both(func() -> bool:
				return ends.all(func(end: Node) -> bool: return _stands(end.commands.state) == _stands(farm)))
			return "" if met else "%s: the host has %s, the guests %s." % [what, _ids(_stands(farm)), ends.map(func(end: Node) -> String: return _ids(_stands(end.commands.state)))]
		var problem: String = same.call([guest], "At the start")
		var up: Array[int] = _up(3, farm)
		if problem != "" or up.size() < 3:
			return problem if problem != "" else "Only %s stand." % _ids(_stands(farm))
		# A hole, a guest on foot and a parked rover, one on each plot.
		farm.dug[Terrain.cell_at(_at(up[0]))] = 1
		farm.terrain_changed.emit()
		var me: String = copy.local_player_id
		net._walk(me, _at(up[1]))
		net._host_end.tell_walkers(net._host_end.commands.walkers.out)
		farm.rover_transforms[farm.rover_for("player_1")] = Transform3D(Basis.IDENTITY, Vector3(_at(up[2]).x, 0.0, _at(up[2]).y))
		problem = same.call([guest], "With three plots taken")
		for k: int in up:
			if problem == "" and TownFronts.stands(copy, k):
				problem = "The guest sees %s on a taken plot." % TownFronts.rows()[k]["id"]
		if problem != "":
			return problem
		var late: Node = net._join()
		if late == null:
			return "The third player got no farm."
		# The first word on who walks where comes right after the farm. Until then a guest puts up nothing new.
		net._host_end.tell_walkers(net._host_end.commands.walkers.out)
		if not net._both(func() -> bool: return late.commands.walkers.out.has(me)):
			return "The late player never hears who walks where."
		if _stands(late.commands.state) != _stands(farm):
			return "Just after joining: the host has %s, the late one %s." % [_ids(_stands(farm)), _ids(_stands(late.commands.state))]
		# The hole is filled: everyone gets that front.
		farm.dug.erase(Terrain.cell_at(_at(up[0])))
		farm.terrain_changed.emit()
		problem = same.call([guest, late], "After filling the hole")
		if problem == "" and not TownFronts.stands(late.commands.state, up[0]):
			problem = "The filled plot stays empty."
		return problem)


func test_every_place_and_round_can_still_be_reached() -> String:
	var was: int = GameState.world_seed
	var problem := ""
	for world_seed: int in SEEDS:
		_reseed(world_seed)
		var context: Dictionary = LayoutSweep.lane_context(world_seed)
		var without: Dictionary = LayoutSweep.lane_result(world_seed, context)
		var fixed: Dictionary[Vector2i, String] = (context["fixed"] as Dictionary).duplicate()
		for row: Dictionary in TownFronts.plots():
			for cell: Vector2i in row["cells"]:
				fixed[cell] = row["id"]
		context["fixed"] = fixed
		var with: Dictionary = LayoutSweep.lane_result(world_seed, context)
		if with["unreachable"] != without["unreachable"]:
			problem = "With seed %d the fronts cut off %s, without them %s." % [world_seed, with["unreachable"], without["unreachable"]]
	_reseed(was)
	return problem


## A way straight through the front whose two ends are well clear of everything solid.
func _clear_side(row: Dictionary) -> Vector2:
	for turn: int in 12:
		var side: Vector2 = Vector2(0, 7).rotated(PI * turn / 12.0)
		var ends: Array = [row["at"] + side, row["at"] - side]
		if ends.all(func(at: Vector2) -> bool: return RoverAutopilot.solid_outlines().all(func(plan: PackedVector2Array) -> bool: return PuckerLook.plan_gap_m(plan, at) > 2.5)):
			return side
	return Vector2(0, 7)


## People's detours and the autopilot's route both keep off every plot.
func test_people_and_the_autopilot_go_round() -> String:
	var outlines: Array[PackedVector2Array] = RoverAutopilot.solid_outlines()
	for row: Dictionary in TownFronts.plots():
		var side: Vector2 = _clear_side(row)
		var here := Vector3(row["at"].x + side.x, 0, row["at"].y + side.y)
		var goal := Vector3(row["at"].x - side.x, 0, row["at"].y - side.y)
		var hops: int = 0
		while not here.is_equal_approx(goal):
			var next: Vector3 = RoverAutopilot.waypoint(here, goal)
			hops += 1
			for other: Dictionary in TownFronts.plots():
				if _gap(other, [GolfCart.flat(here), GolfCart.flat(next)]) < Terrain.ROVER_HALF_WIDTH_M:
					return "The autopilot drives into %s on the way round %s." % [other["id"], row["id"]]
			if hops > 9:
				return "The autopilot never gets round %s." % row["id"]
			here = next
		if hops < 2:
			return "Nothing is in the way at %s." % row["id"]
	# What old farms were dealt by must not know the fronts.
	return "" if outlines.size() == RoverAutopilot.solids().size() + TownFronts.plots().size() else "The deals' solids have changed."
