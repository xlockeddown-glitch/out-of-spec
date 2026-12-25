extends RefCounted
## The worn tracks from the roads to the story places (StoryTracks): each open place is reached
## from a road round everything in the way, nothing shows before its place is open, and nothing
## but the picture changes.

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const SEEDS: Array[int] = [0, 7, 99, 424242]
const WELL_AT := Vector2(-71.0, 91.0)
const QUESTS: Dictionary[String, String] = {
	"camp": GroundfallCase.QUEST, "house": QuietCase.QUEST, "ship": SecondCase.QUEST_ID,
}


## Every place open, the well drilled at WELL_AT.
func _all_open() -> Dictionary[String, Vector2]:
	var farm: Node = GameStateScript.new()
	farm.well_state = { "site": [WELL_AT.x, WELL_AT.y] }
	var out: Dictionary[String, Vector2] = {}
	for id: String in StoryTracks.IDS:
		out[id] = StoryTracks.door(id, farm)
	farm.free()
	return out


## The outer edges of both ruts, every step.
func _edges(line: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in line.size():
		var side: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		for off: float in [-StoryTracks.HALF_M, 0.0, StoryTracks.HALF_M]:
			out.append(line[i] + side * off)
	return out


## Every solid of the eight places and of the ruin a track goes by, as its four corners from above.
func _solids() -> Dictionary[String, PackedVector2Array]:
	var out: Dictionary[String, PackedVector2Array] = {}
	var well: WellSite = WellSite.build()
	well.refresh({ "stage": "set", "site": [WELL_AT.x, WELL_AT.y], "pipes": 0, "depth": 0, "dial": 0.0, "tries": 0, "last": "" })
	for site: Node3D in [ClaimPatch.build(), GroundfallCamp.build(), BShiftHatch.build(), SticksBridge.build(), QuietHouseDoor.build(), QuillShip.build(), BurrowEndDoor.build(), well]:
		for node: Node in site.find_children("*", "CollisionShape3D", true, false):
			var shape := (node as CollisionShape3D).shape as BoxShape3D
			if shape == null:
				continue
			var pose: Transform3D = (node as Node3D).transform
			var up: Node = node.get_parent()
			while up is Node3D:
				pose = (up as Node3D).transform * pose
				up = up.get_parent()
			var corners := PackedVector2Array()
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var at: Vector3 = pose * Vector3(corner.x * shape.size.x * 0.5, 0, corner.y * shape.size.z * 0.5)
				corners.append(Vector2(at.x, at.z))
			out["%s solid %d" % [site.name, out.size()]] = corners
		site.free()
	for block: Array in ColonyRuin.OUTCROP_BLOCKS:
		var foot: Rect2 = LandmarkDressing.footprint(ColonyRuin.ENTRANCE_AT + Vector2(block[1].x, block[1].z), Vector2(block[0].x, block[0].z) * 0.5)
		out["ruin %s" % block[1]] = PackedVector2Array([foot.position, Vector2(foot.end.x, foot.position.y), foot.end, Vector2(foot.position.x, foot.end.y)])
	return out


func test_every_place_is_reached_from_a_road() -> String:
	var open: Dictionary[String, Vector2] = _all_open()
	for world_seed: int in SEEDS:
		var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(world_seed, open)
		for id: String in StoryTracks.IDS:
			var line: PackedVector2Array = lines[id]
			if line.size() < 5:
				return "Seed %d has no track to the %s." % [world_seed, id]
			if line[-1].distance_to(open[id]) > 0.1:
				return "Seed %d: the track to the %s ends at %s, not at its door %s." % [world_seed, id, line[-1], open[id]]
			for i: int in line.size() - 1:
				if line[i].distance_to(line[i + 1]) > StoryTracks.STEP_M * 1.6:
					return "Seed %d: the track to the %s jumps at %s." % [world_seed, id, line[i]]
			if StoryTracks.AFTER.has(id):
				var trunk: PackedVector2Array = lines[StoryTracks.AFTER[id]]
				var on: int = trunk.find(line[0])
				if on < 0 or StoryTracks.strength(on * StoryTracks.STEP_M, trunk.size() * StoryTracks.STEP_M) < 0.95:
					return "Seed %d: the track to the %s doesn't leave the other one where that shows." % [world_seed, id]
			elif BiomeData.road_gap(line[0]) > BiomeData.ROAD_HALF_M:
				return "Seed %d: the track to the %s starts %.1f m off the road." % [world_seed, id, BiomeData.road_gap(line[0])]
	return ""


func test_no_track_goes_through_anything() -> String:
	var open: Dictionary[String, Vector2] = _all_open()
	var solids: Dictionary[String, PackedVector2Array] = _solids()
	if solids.size() < 15:
		return "Only %d solids found at the places." % solids.size()
	for world_seed: int in SEEDS:
		var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(world_seed, open)
		var things: Dictionary[String, Rect2] = {}
		things["plot"] = LandmarkDressing.footprint(Vector2.ZERO, Vector2.ONE * BiomeData.PLOT_HALF_M)
		things["cold gap"] = SticksBridge.footprint().grow_side(SIDE_BOTTOM, -3.0)
		var rocks: Dictionary[Vector2i, HillDressing.Rock] = HillDressing.rocks(world_seed)
		for rock: Vector2i in rocks:
			things["rock %s" % rock] = LandmarkDressing.footprint(Vector2(rock), HillDressing.rock_half_m(rock, world_seed))
		for prop: Dictionary in BigScatter.props(world_seed):
			things["%s %s" % [prop["kind"], prop["at"]]] = LandmarkDressing.footprint(prop["at"], Vector2(prop["size"].x, prop["size"].z) * 0.5)
		for name: StringName in FarmBoulders.ROCKS:
			things[String(name)] = LandmarkDressing.footprint(FarmBoulders.position_of(name, world_seed), FarmBoulders.half_size(name))
		var feet: Dictionary[String, Rect2] = FrostDressing.feature_footprints(world_seed)
		for label: String in feet:
			things["frost " + label] = feet[label]
		for prop: Dictionary in EnvScatter.permanent_props(world_seed):
			things["%s %s" % [prop["model"], prop["at"]]] = LandmarkDressing.footprint(prop["at"], Vector2.ONE * 0.4)
		EnvScatter.reserved_cells(world_seed)
		for beacon: Vector2 in EnvScatter._spots:
			things["beacon ring %s" % beacon] = LandmarkDressing.footprint(beacon, Vector2.ONE * 2.0)
		for id: String in lines:
			for at: Vector2 in _edges(lines[id]):
				if Terrain.water_depth_m(at, true) > 0.0:
					return "Seed %d: the track to the %s is in the water at %s." % [world_seed, id, at]
				if at.distance_to(lines[id][0]) > 15.0 and BiomeData.road_gap(at) < BiomeData.ROAD_HALF_M:
					return "Seed %d: the track to the %s crosses a road at %s." % [world_seed, id, at]
				for label: String in solids:
					if Geometry2D.is_point_in_polygon(at, solids[label]):
						return "Seed %d: the track to the %s goes through %s at %s." % [world_seed, id, label, at]
				for label: String in things:
					if things[label].has_point(at):
						return "Seed %d: the track to the %s goes through %s at %s." % [world_seed, id, label, at]
	return ""


## Most farms have a way to every place; where there is none, nothing is drawn.
func test_nearly_every_farm_has_all_seven() -> String:
	var open: Dictionary[String, Vector2] = _all_open()
	var none: Array[String] = []
	const FARMS: int = 12
	for world_seed: int in range(1000, 1000 + FARMS):
		var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(world_seed, open)
		for id: String in StoryTracks.IDS:
			if lines[id].is_empty():
				none.append("%d %s" % [world_seed, id])
	return "" if none.size() <= 2 else "No way for %d of %d: %s" % [none.size(), FARMS * 7, none]


## The ground itself, where no way of these farms happens to be tried.
func test_water_buildings_and_other_roads_are_never_free() -> String:
	var ground := StoryTracks.Clear.new(7, _all_open())
	var far := Vector2(500.0, 500.0)
	for point: Vector3 in WestRiver.line_points():
		var at := Vector2(point.x, point.y)
		if Terrain.water_depth_m(at, true) > 0.0 and ground.is_free(at, far):
			return "The river is free at %s." % at
	for at: Vector2 in [Terrain.WASH_AT, ColonyRuin.ENTRANCE_AT + Vector2(1.5, 0.0), Vector2(5.0, 5.0), SticksBridge.footprint().get_center(),
			QuietHouseDoor.HOUSE_AT, SecondCase.LANDING, WELL_AT, GroundfallCamp.POD_AT, PathNetwork.node_at("east_hub"), PathNetwork.leg("wash_fork", "east_hub")[1]]:
		if ground.is_free(at, far):
			return "%s is taken, and a track may lie there." % at
	var road: Vector2 = PathNetwork.leg("wash_fork", "east_hub")[1]
	if not ground.is_free(road, road):
		return "A track must be able to leave its own road."
	return ""


## On this farm an ice ridge lay right before the Quiet House's door (FrostDressing keeps it off now).
func test_the_track_to_the_quiet_house_ends_at_its_door() -> String:
	var open: Dictionary[String, Vector2] = { "house": QuietCase.DOOR_AT }
	for world_seed: int in [2043, 0, 7]:
		var line: PackedVector2Array = StoryTracks.plan(world_seed, open)["house"]
		if line.is_empty() or not line[-1].is_equal_approx(open["house"]):
			return "Seed %d: the track does not end at the door." % world_seed
	return ""


## With something right before the door the track ends beside it.
func test_a_blocked_door_is_reached_as_near_as_can_be() -> String:
	var open: Dictionary[String, Vector2] = { "house": QuietCase.DOOR_AT }
	var block := Vector3(QuietCase.DOOR_AT.x, QuietCase.DOOR_AT.y, 2.5)
	var dressing: Array[Vector3] = [block]
	var line: PackedVector2Array = StoryTracks.plan(2043, open, dressing)["house"]
	if line.is_empty() or line[-1].distance_to(open["house"]) > StoryTracks.DOOR_GAP_M:
		return "The house has no track when something stands before its door."
	for at: Vector2 in line:
		if at.distance_to(open["house"]) < block.z:
			return "The track goes through what stands before the door, at %s." % at
	return ""


func test_the_same_farm_gets_the_same_tracks_and_another_one_its_own() -> String:
	var open: Dictionary[String, Vector2] = _all_open()
	var first: Dictionary[String, PackedVector2Array] = StoryTracks.plan(99, open)
	var other: Dictionary[String, PackedVector2Array] = StoryTracks.plan(7, open)
	if StoryTracks.plan(99, open) != first:
		return "Two plans for one seed differ."
	if other["house"] == first["house"]:
		return "The rocks of another farm should move the track to the house."
	# What opens later never moves a track that is there, but for a well in its way.
	var few: Dictionary[String, Vector2] = { "claim": open["claim"], "hatch": open["hatch"] }
	var early: Dictionary[String, PackedVector2Array] = StoryTracks.plan(99, few)
	if early.size() != 2 or early["hatch"] != first["hatch"]:
		return "The hatch's track moved when the other places opened."
	return ""


func test_the_way_goes_round_what_a_look_puts_there() -> String:
	var open: Dictionary[String, Vector2] = { "camp": _all_open()["camp"] }
	var before: PackedVector2Array = StoryTracks.plan(7, open)["camp"]
	var middle: Vector2 = before[floori(before.size() / 2.0)]
	var dressing: Array[Vector3] = [Vector3(middle.x, middle.y, 1.5)]
	for at: Vector2 in StoryTracks.plan(7, open, dressing)["camp"]:
		if at.distance_to(middle) < 1.5:
			return "The track goes through a decoration at %s." % middle
	return ""


# --- What is open ----------------------------------------------------------------------

func test_a_new_farm_has_none_and_each_story_opens_its_own() -> String:
	var farm: Node = GameStateScript.new()
	var problem: String = ""
	if not StoryTracks.doors(farm).is_empty():
		problem = "A new farm shows %s." % [StoryTracks.doors(farm).keys()]
	for id: String in QUESTS:
		farm.quest_state = { QUESTS[id]: { "step": 0 } }
		if problem == "" and StoryTracks.doors(farm).keys() != [id]:
			problem = "%s should open the %s, got %s." % [QUESTS[id], id, StoryTracks.doors(farm).keys()]
	farm.quest_state = {}
	farm.claim_state.called = true
	if problem == "" and StoryTracks.doors(farm).keys() != ["claim"]:
		problem = "Roz's call should open the claim."
	farm.well_state = { "site": [WELL_AT.x, WELL_AT.y] }
	if problem == "" and StoryTracks.doors(farm).keys() != ["claim", "well"]:
		problem = "The rig should open the well."
	farm.free()
	return problem


## Finding the knocking pipe is the hunt (quest_places.json, "finds"), so no track until somebody
## has knocked. The bridge's opens with its own call.
func test_the_hatch_stays_a_hunt_until_somebody_knocks() -> String:
	var farm: Node = GameStateScript.new()
	var problem: String = ""
	farm.quest_state = { SticksCase.QUEST: { "step": 0 } }
	if farm.sticks_stage != "called" or not StoryTracks.doors(farm).is_empty():
		problem = "The call alone gives the hatch away."
	farm.sticks_state = { "step": 0, "boots": false, "met": false, "read": false, "said": "", "day": 1 }
	if problem == "" and StoryTracks.doors(farm).keys() != ["hatch"]:
		problem = "An open hatch should have its track, got %s." % [StoryTracks.doors(farm).keys()]
	farm.sticks_state.met = true
	farm.sticks_state.said = "who"
	farm.quest_state[BridgeCase.QUEST] = { "step": 0 }
	if problem == "" and StoryTracks.doors(farm).keys() != ["hatch", "bridge"]:
		problem = "The bridge should have its track, got %s." % [StoryTracks.doors(farm).keys()]
	farm.free()
	return problem


# --- In the farm -----------------------------------------------------------------------

func _close_all() -> void:
	GameState.quest_state = {}
	GameState.sticks_state = {}
	GameState.groundfall_state = {}
	GameState.quiet_state = {}
	GameState.second_state = {}
	GameState.well_state = {}
	GameState.claim_state = ClaimCase.clean()
	GameState.dug.clear()
	GameState.stone_pieces.clear()
	GameState.structures.clear()


func _in_tree() -> StoryTracks:
	var tracks := StoryTracks.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(tracks)
	tracks.finish()
	return tracks


func _corners(tracks: StoryTracks, id: String) -> PackedVector3Array:
	var drawn := tracks.get_node_or_null(NodePath(id)) as MeshInstance3D
	return PackedVector3Array() if drawn == null else drawn.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


## A guest gets the farm's state from the host and the same signals, so this is a guest's farm too.
func test_a_track_comes_with_its_place_on_a_guest_too() -> String:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	_close_all()
	GameState.world_seed = 7
	var tracks: StoryTracks = _in_tree()
	var problem: String = ""
	if tracks.get_child_count() != 0 or tracks.is_processing():
		problem = "A farm with no story open draws %d tracks." % tracks.get_child_count()
	GameState.quest_state = { GroundfallCase.QUEST: { "step": 0 } }
	GameState.groundfall_changed.emit()
	if problem == "" and not tracks._queued:
		problem = "The camp's own signal should ask for a new look."
	tracks.refresh()  # What the signal asked for, at the end of the frame.
	tracks.finish()
	if problem == "" and (tracks.get_child_count() != 1 or _corners(tracks, "camp").is_empty()):
		problem = "The camp's track should be there, got %d." % tracks.get_child_count()
	var plan: Dictionary[String, PackedVector2Array] = StoryTracks.plan(7, StoryTracks.doors(GameState))
	if problem == "" and tracks.lines() != plan:
		problem = "The guest's track differs from the plan."
	for node: Node in tracks.find_children("*", "", true, false):
		if node is CollisionObject3D or node is Light3D:
			problem = "A track is only drawn: %s." % node
	# Another farm is loaded, with nothing open.
	_close_all()
	tracks.refresh()
	tracks.finish()
	if problem == "" and tracks.get_child_count() != 0:
		problem = "A track stayed behind when the farm changed."
	tracks.free()
	FarmCommands.guest = guest
	return problem


func test_a_dug_or_built_cell_has_no_track_until_it_is_cleared() -> String:
	_close_all()
	GameState.world_seed = 7
	GameState.quest_state = { GroundfallCase.QUEST: { "step": 0 } }
	var tracks: StoryTracks = _in_tree()
	var whole: PackedVector3Array = _corners(tracks, "camp")
	var line: PackedVector2Array = tracks.lines()["camp"]
	var cell: Vector2i = Terrain.cell_at(line[floori(line.size() / 2.0)])
	var problem: String = "" if whole.size() > 100 else "The track is too short to test: %d." % whole.size()
	for kind: String in ["dug", "stone", "built"]:
		match kind:
			"dug":
				GameState.dug[cell] = 1
				GameState.terrain_changed.emit()
			"stone":
				GameState.stone_pieces[cell] = StonePieces.WALL
				GameState.stone_changed.emit()
			"built":
				GameState.structures[cell] = { "kind": "fence", "rot": 0, "wear": 0 }
				GameState.structures_changed.emit()
		var left: PackedVector3Array = _corners(tracks, "camp")
		if problem == "" and (left.size() >= whole.size() or left.size() < whole.size() * 0.7):
			problem = "%s: %d of %d corners are left." % [kind, left.size(), whole.size()]
		var square := Rect2(Vector2(cell) * Terrain.CELL_M, Vector2.ONE * Terrain.CELL_M).grow(-0.01)
		var inner: int = 0
		for corner: Vector3 in left:
			inner += int(square.has_point(Vector2(corner.x, corner.z)))
		if problem == "" and inner > 4:
			problem = "%s: %d corners still lie on the cell." % [kind, inner]
		GameState.dug.erase(cell)
		GameState.stone_pieces.erase(cell)
		GameState.structures.erase(cell)
		GameState.terrain_changed.emit()
		GameState.stone_changed.emit()
		GameState.structures_changed.emit()
		if problem == "" and _corners(tracks, "camp") != whole:
			problem = "%s: the piece didn't come back." % kind
	tracks.free()
	_close_all()
	return problem


func test_the_rules_of_the_ground_stay_as_they_are() -> String:
	var open: Dictionary[String, Vector2] = _all_open()
	var lines: Dictionary[String, PackedVector2Array] = StoryTracks.plan(7, open)
	var roads: int = PathNetwork.lines().size()
	for id: String in lines:
		for i: int in range(20, lines[id].size()):
			var cell: Vector2i = Terrain.cell_at(lines[id][i])
			if not StoryTracks.AFTER.has(id) and BiomeData.is_road_cell(cell):
				return "The track to the %s made %s a road cell." % [id, cell]
			if DrawnPaths.on_drawn_path(lines[id][i]) and BiomeData.road_gap(lines[id][i]) > 4.0:
				return "The track to the %s is drawn as a path." % id
	return "" if roads == PathNetwork.paths().size() else "The network has other lines now."


## Lit as the ground is: no glow, no shine, no shadow. It lies on the ground, and fades at the end.
func test_it_lies_flat_and_never_shines() -> String:
	# The ruts only darken or lighten the ground already lit under them: multiplied in, with no light of their own.
	var material: ShaderMaterial = StoryTracks.pressed_material()
	var code: String = material.shader.code
	if not code.contains("blend_mul") or not code.contains("unshaded") or not code.contains("shadows_disabled") or code.contains("EMISSION") or material.next_pass != null:
		return "The track shines at night."
	_close_all()
	GameState.world_seed = 7
	GameState.quest_state = { GroundfallCase.QUEST: { "step": 0 }, QuietCase.QUEST: { "step": 0 } }
	var tracks: StoryTracks = _in_tree()
	var drawn: Array[Node] = tracks.get_children()
	var problem: String = "" if drawn.size() == 2 else "%d tracks drawn, want 2." % drawn.size()
	for track: MeshInstance3D in drawn:
		if track.material_override != material or track.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			problem = "The track to the %s isn't pressed into the ground, or casts a shadow." % track.name
	tracks.free()
	_close_all()
	if problem != "":
		return problem
	var line: PackedVector2Array = StoryTracks.plan(7, _all_open())["hatch"]
	var arrays: Array = StoryTracks.mesh_of(line, {}, {}).surface_get_arrays(0)
	var presses: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var most: float = 0.0
	for i: int in points.size():
		if presses[i].y < 0.0 or presses[i].y > 1.0:
			return "The track is pressed in by %.2f at %s, want 0 to 1." % [presses[i].y, points[i]]
		most = maxf(most, presses[i].y)
		var gap: float = points[i].y - Terrain.height(Vector2(points[i].x, points[i].z), {}, true)
		if gap < 0.0 or gap > 0.15:
			return "The track is %.2f m off the ground at %s." % [gap, points[i]]
	for i: int in range(0, order.size(), 3):
		var a: Vector3 = points[order[i]]
		var face: Vector3 = (points[order[i + 1]] - a).cross(points[order[i + 2]] - a)
		if face.length() < 0.0001 or absf(face.normalized().y) < 0.7:
			return "The track stands on edge or has an empty piece at %s." % a
	if most < 0.7:
		return "The track can hardly be seen: %.2f at its strongest." % most
	if arrays[Mesh.ARRAY_COLOR] != null or arrays[Mesh.ARRAY_NORMAL] != null:
		return "The track carries colors or normals that its paint never reads."
	var whole: float = 40.0
	if StoryTracks.strength(whole * 0.5, whole) < 0.99 or StoryTracks.strength(whole - 1.0, whole) > 0.3 or StoryTracks.strength(whole, whole) > 0.01:
		return "The track should thin out at its end."
	return ""


## A piece a frame: the slowest one may not be felt (20 ms for all of them was the brief's goal).
func test_the_tracks_are_laid_a_piece_a_frame() -> String:
	_close_all()
	GameState.world_seed = 7
	var tracks: StoryTracks = _in_tree()
	GameState.quest_state = { GroundfallCase.QUEST: { "step": 0 }, QuietCase.QUEST: { "step": 0 } }
	tracks.refresh()
	var steps: int = 0
	while tracks.is_processing() and steps < 50:
		tracks._process(0.016)
		steps += 1
	var drawn: int = tracks.get_child_count()
	tracks.free()
	_close_all()
	return "" if drawn == 2 and steps == 6 else "Two tracks took %d steps and drew %d." % [steps, drawn]


func test_the_farm_has_them() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/main_farm.gd")
	return "" if source.count("StoryTracks.new()") == 1 else "The farm should add StoryTracks once."
