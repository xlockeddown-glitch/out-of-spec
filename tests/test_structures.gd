extends RefCounted
## Farm structures: clearance, cost, levels, refund, move, repair, upgrade,
## XP once, save, the training table, BuildingGate and the view.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")
const SEED: int = 424242
const OTHER: int = 7
const ME: String = "player_1"
## Extras on top of these jobs, once a day from Building 30 (slice 1187): no steps of the ladder.
const DAILY_EXTRAS: Array[String] = ["far_station_stage", "far_big_build"]

var _scanned: bool = false
var _ok: Dictionary = {}
var _room: Array[Vector2i] = []
var _pocket: Vector2i = Structures.NO_ORIGIN
var _seen: Dictionary = {}


class BuildHUD extends FieldPhoneHUD:
	var build_text := ""

	func set_build(text: String, _why: String = "") -> void:
		build_text = text

	func push_log(_line: String, _refused: bool = false) -> void:
		pass


class BuildMoveFarm extends "res://scripts/main_farm.gd":
	var target_cell := Vector2i(10, 10)

	func _build_stopped() -> bool:
		return true

	func _build_cell() -> Vector2i:
		return target_cell

	func _build_origin(target: Vector2i, kind: String, rot: int) -> Vector2i:
		return Structures.placement_origin(target, kind, rot, Vector2.LEFT)


func _make(world_seed: int = SEED) -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(world_seed)
	gs.local_player_id = ME
	return gs


func _at(cell: Vector2i) -> Vector3i:
	return Vector3i(cell.x, 0, cell.y)


func _level(gs: Node, level: int, who: String = ME) -> void:
	gs.player_skill_xp = {}
	if level > 1:
		gs.give_skill_xp("building", gs.xp_for_level(level), who)


func _pose(cell: Vector2i) -> Transform3D:
	var middle: Vector2 = (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	return Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.0, middle.y))


func _scan() -> String:
	if _scanned:
		return "" if not _room.is_empty() else "No open 3 by 3 for a structure."
	var none: Dictionary = {}
	var rovers: Array = []
	var walkers: Array = []
	for x: int in range(-36, 36):
		for z: int in range(-36, 36):
			var cell := Vector2i(x, z)
			var why: String = Structures.problem(cell, "fence", 0, none, none, rovers, none, SEED, walkers, 99)
			if why == "":
				_ok[cell] = true
			elif not _seen.has(why):
				_seen[why] = cell
	for cell: Vector2i in _ok:
		var fits: bool = true
		for x: int in 3:
			for z: int in 3:
				if not _ok.has(cell + Vector2i(x, z)):
					fits = false
		if fits:
			_room.append(cell)
			if _room.size() >= 4:
				break
	for cell: Vector2i in _ok:
		if _ok.has(cell + Vector2i.LEFT) and _ok.has(cell + Vector2i.RIGHT) and _ok.has(cell + Vector2i.UP) and _ok.has(cell + Vector2i.DOWN):
			_pocket = cell
			break
	_scanned = true
	return "" if not _room.is_empty() else "No open 3 by 3 for a structure."


func _room_cell() -> Vector2i:
	return _room[0]


func test_clearance_rules() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var problems: PackedStringArray = []
	var none: Dictionary = {}
	var rovers: Array = []
	var walkers: Array = []
	if Structures.problem(Vector2i(-1, -1), "fence", 0, none, none, rovers, none, SEED, walkers, 99) != "The plot stays clear.":
		problems.append("The plot must stay clear.")
	if Structures.problem(Vector2i(80, 0), "fence", 0, none, none, rovers, none, SEED, walkers, 99) != "Nothing can be built on this ground.":
		problems.append("The land's edge must refuse a structure.")
	if not _seen.has(BiomeData.ROAD_TEXT):
		problems.append("A road cell must be refused.")
	elif Structures.problem(_seen[BiomeData.ROAD_TEXT], "fence", 0, none, none, rovers, none, SEED, walkers, 99) != BiomeData.ROAD_TEXT:
		problems.append("The road refusal must stay the road's own text.")
	if not _seen.has(BiomeMarkers.BLOCKED_TEXT):
		problems.append("A pad must be refused.")
	# Slice 335 (6b): building on a plaza cell and on a pad is refused, with its own text.
	var plaza_cell := Vector2i(1 << 30, 1 << 30)
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza.get("at"))
		var radius: int = ceili(StationLayout.plaza_radius(plaza) / Terrain.CELL_M) + 1
		var middle := Vector2i(floori(at.x / Terrain.CELL_M), floori(at.y / Terrain.CELL_M))
		for dx: int in range(-radius, radius + 1):
			for dz: int in range(-radius, radius + 1):
				var found: Vector2i = middle + Vector2i(dx, dz)
				if BiomeData.is_plaza_cell(found) and not BiomeData.is_road_cell(found) and found not in [Terrain.cell_at(Fishing.DINER), Terrain.cell_at(Fishing.FALLBACK)]:
					plaza_cell = found
					break
			if plaza_cell.x != 1 << 30:
				break
		if plaza_cell.x != 1 << 30:
			break
	if plaza_cell.x == 1 << 30:
		problems.append("No plaza cell found.")
	elif Structures.problem(plaza_cell, "fence", 0, none, none, rovers, none, SEED, walkers, 99) != BiomeData.PLAZA_TEXT:
		problems.append("A plaza cell must be refused with the plaza text.")
	var pad_at := Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z)
	var pad_cells: int = 0
	for dx: int in range(-3, 4):
		for dz: int in range(-3, 4):
			var pad_cell: Vector2i = Terrain.cell_at(pad_at) + Vector2i(dx, dz)
			if not BiomeMarkers.is_pad_cell(pad_cell):
				continue
			# A network approach can share an edge cell with the pad. Road clearance is
			# checked first there. Every remaining pad cell must give the pad's own text.
			var expected: String = BiomeData.ROAD_TEXT if BiomeData.is_road_cell(pad_cell) else BiomeMarkers.BLOCKED_TEXT
			if expected == BiomeMarkers.BLOCKED_TEXT:
				pad_cells += 1
			var actual: String = Structures.problem(pad_cell, "fence", 0, none, none, rovers, none, SEED, walkers, 99)
			if actual != expected:
				problems.append("Pad cell %s must give '%s', got '%s'." % [pad_cell, expected, actual])
	if pad_cells == 0:
		problems.append("The Aquifer pad needs cells beyond the road.")
	if not _seen.has("Too near the water to build."):
		problems.append("Water must be refused.")
	if not _seen.has("A building is in the way."):
		problems.append("A building must be refused.")
	if not _seen.has("A boulder is in the way."):
		problems.append("A boulder in this window must be refused.")
	# Some seed-0 rocks sit beside the relay road, so their middle cell reads as
	# road first. At least one authored rock must read as a boulder.
	var rock0_hit: bool = false
	var laid0: Dictionary = FarmBoulders.layout(0)
	for id: Variant in laid0:
		var rock0: Vector2i = Terrain.cell_at(laid0[id])
		if Structures.problem(rock0, "fence", 0, none, none, rovers, none, 0, walkers, 99) == "A boulder is in the way.":
			rock0_hit = true
	if not rock0_hit:
		problems.append("Seed 0's authored boulders must be in the way.")
	var moved: Vector2 = FarmBoulders.layout(OTHER)[&"RockA"]
	var rock1: Vector2i = Terrain.cell_at(moved)
	if Structures.problem(rock1, "fence", 0, none, none, rovers, none, OTHER, walkers, 99) != "A boulder is in the way.":
		problems.append("A seeded boulder must be in the way: %s at %s" % [rock1, moved])
	var open: Vector2i = _room_cell()
	var pieces: Dictionary = { open: StonePieces.WALL }
	if Structures.problem(open, "fence", 0, none, pieces, rovers, none, SEED, walkers, 99) != "Stone is built here. Take it up first.":
		problems.append("Stone on the cell must be taken up first.")
	var stood: Dictionary = { open: { "kind": "fence", "rot": 0 } }
	if Structures.problem(open, "path", 0, stood, none, rovers, none, SEED, walkers, 99) != "Something is built here.":
		problems.append("A second structure must not overlap the first.")
	var dug_fill: Dictionary = { open: 1 }
	if Structures.problem(open, "fence", 0, none, none, rovers, dug_fill, SEED, walkers, 99) != "Fill it in first.":
		problems.append("A dug cell must be filled first.")
	var dug_steep: Dictionary = { open: Terrain.MAX_DIG_STEPS }
	if Structures.problem(open, "fence", 0, none, none, rovers, dug_steep, SEED, walkers, 99) != "Too steep to build.":
		problems.append("A deep hole must be too steep.")
	var blocking: Array = [_pose(open)]
	if Structures.problem(open, "fence", 0, none, none, blocking, none, SEED, walkers, 99) != "The rover is in the way. Back it up.":
		problems.append("A rover on the cell must be asked to back up.")
	var feet: Array = [(Vector2(open) + Vector2.ONE * 0.5) * Terrain.CELL_M]
	if Structures.problem(open, "fence", 0, none, none, rovers, none, SEED, feet, 99) != "Someone is standing there.":
		problems.append("A walker on the cell must be refused.")
	if Structures.problem(open, "nope", 0, none, none, rovers, none, SEED, walkers, 99) != "There is no such structure.":
		problems.append("An unknown kind must be refused.")
	if Structures.problem(open, "fence", 2, none, none, rovers, none, SEED, walkers, 99) != "That way around does not fit.":
		problems.append("A bad rotation must be refused.")
	if not _seen.has("Keep the rover lane clear.") and not _seen.has("A boulder is in the way."):
		problems.append("Surface clutter must be able to refuse a cell.")
	return "\n".join(problems)


func test_colony_ruin_refuses_preview_and_placement() -> String:
	var gs: Node = _make()
	gs.stone = 20
	var problems: PackedStringArray = []
	for point: Vector2 in [ColonyRuin.ENTRANCE_AT, ColonyRuin.PARK_AT]:
		var cell := Terrain.cell_at(point)  # metres to a farm cell (slice 352)
		if not ColonyRuin.on_footprint(cell):
			problems.append("Expected %s to be on the Colony Ruin footprint." % cell)
		var preview: String = gs.preview_structure(_at(cell), "fence", 0)
		var built: String = gs.place_structure(_at(cell), "fence", 0)
		if preview != ColonyRuin.DIG_REFUSAL or built != ColonyRuin.DIG_REFUSAL:
			problems.append("Colony Ruin at %s must refuse preview and placement, got %s / %s." % [cell, preview, built])
	if gs.stone != 20 or not gs.structures.is_empty() or gs.skill_xp("building", ME) != 0:
		problems.append("Refused placements must leave stone, structures and XP alone.")
	gs.free()
	return "\n".join(problems)


func test_placement_starts_at_the_near_edge_in_each_facing() -> String:
	var target := Vector2i(-8, 10)
	var facings: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
	# A 3 x 2 tool barn tests both axes, and both dimensions swap on rotation.
	var expected: Array[Vector2i] = [target, target + Vector2i(-2, 0), target, target + Vector2i(0, -1),
		target, target + Vector2i(-1, 0), target, target + Vector2i(0, -2)]
	for rot: int in [0, 1]:
		for i: int in facings.size():
			var actual: Vector2i = Structures.placement_origin(target, "tool_barn", rot, facings[i])
			if actual != expected[rot * facings.size() + i]:
				return "Wrong origin %s for facing %s at rotation %d." % [actual, facings[i], rot]
			if Structures.placement_origin(target, "fence", rot, facings[i]) != target:
				return "A one-cell fence must stay on the target cell when facing %s." % facings[i]
	return ""


func test_a_footprint_must_not_trap_the_rover() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	if _pocket == Structures.NO_ORIGIN:
		return "No open cell with four open sides."
	var none: Dictionary = {}
	var walls: Dictionary = {}
	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		walls[_pocket + side] = StonePieces.WALL
	var rovers: Array = [_pose(_pocket)]
	var why: String = Structures.problem(_pocket + Vector2i.RIGHT, "fence", 0, none, walls, rovers, none, SEED, [], 99)
	if why != "That would trap the rover.":
		return "Closing the last side must trap the rover: %s" % why
	var path: String = Structures.problem(_pocket + Vector2i.RIGHT, "path", 0, none, walls, rovers, none, SEED, [], 99)
	if path == "That would trap the rover.":
		return "A path must not count as boxing the rover in."
	return ""


func test_a_rover_across_two_cells_needs_an_open_side_on_the_outer_ring() -> String:
	var scan := _scan()
	if scan != "":
		return scan
	var last := Structures.NO_ORIGIN
	for cell: Vector2i in _ok:
		if StonePieces.problem(cell, StonePieces.WALL, {}, [], {}, SEED) == "":
			last = cell
			break
	if last == Structures.NO_ORIGIN:
		return "No open spot for both a wall and a fence."
	var first := last + Vector2i.LEFT + Vector2i.UP
	var second := first + Vector2i.DOWN
	var parked := _pose(first)
	parked.origin.z += Terrain.CELL_M * 0.5
	var rovers: Array[Transform3D] = [parked]
	var fences: Dictionary = {}
	for cell: Vector2i in [first + Vector2i.LEFT, first + Vector2i.RIGHT, second + Vector2i.LEFT, second + Vector2i.DOWN]:
		fences[cell] = { "kind": "fence", "rot": 0 }
	var walls: Dictionary[Vector2i, int] = {}
	if Structures.problem(last, "fence", 0, fences, walls, rovers, {}, SEED, [], 99) != "":
		return "The tractor still has an exit at the other end."
	walls[first + Vector2i.UP] = StonePieces.WALL
	if Structures.problem(last, "fence", 0, fences, walls, rovers, {}, SEED, [], 99) != "That would trap the rover.":
		return "The sixth side must not close around a tractor parked on a cell edge."
	if StonePieces.problem(last, StonePieces.WALL, walls, rovers, {}, SEED, [], [], fences) != "That would trap the rover.":
		return "A stone wall must not close the same gap either."
	return ""


func test_cost_and_level_gates() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var gs: Node = _make()
	var problems: PackedStringArray = []
	var open: Vector2i = _room_cell()
	_level(gs, 1)
	gs.stone = 0
	gs.credits = 0
	if gs.place_structure(_at(open), "fence", 0) == "" or not gs.structures.is_empty():
		problems.append("No stone must refuse a fence.")
	gs.stone = 2
	gs.credits = -1
	if gs.place_structure(_at(open), "fence", 0) != "" or gs.stone != 0 or gs.credits != -1:
		problems.append("A fence in debt should take only its two stone.")
	if gs.structures.has(open):
		gs.remove_structure(_at(open))
	gs.stone = 100
	gs.credits = 500
	for kind: String in Structures.kinds():
		var gate: int = Structures.level_of(kind)
		if gate > 1:
			_level(gs, gate - 1)
			var below: String = gs.place_structure(_at(open), kind, 0)
			if below != "Needs Building %d." % gate or not gs.structures.is_empty():
				problems.append("%s below its level: %s" % [kind, below])
		_level(gs, gate)
		var built: String = gs.place_structure(_at(open), kind, 0)
		if built != "":
			problems.append("%s at its level: %s" % [kind, built])
		elif str(gs.structures[open].get("kind", "")) != kind:
			problems.append("%s did not store." % kind)
		gs.remove_structure(_at(open))
		if not gs.structures.is_empty():
			problems.append("%s was not taken down." % kind)
	if not Structures.can_afford("fence", 2, 0) or Structures.can_afford("fence", 1, 0):
		problems.append("can_afford must follow the stone cost.")
	gs.free()
	return "\n".join(problems)


func test_remove_refunds_half_and_a_refused_move_stays() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var gs: Node = _make()
	_level(gs, 90)
	gs.stone = 40
	gs.credits = 80
	var open: Vector2i = _room_cell()
	var other: Vector2i = _room[1]
	var problems: PackedStringArray = []
	gs.place_structure(_at(open), "shed", 0)
	var stone_after: int = gs.stone
	var credits_after: int = gs.credits
	if gs.remove_structure(_at(open)) != "" or gs.stone != stone_after + 3 or gs.credits != credits_after + 5:
		problems.append("A shed must refund half: stone %d credits %d" % [gs.stone, gs.credits])
	gs.place_structure(_at(open), "fence", 0)
	var carried: Dictionary = gs.structures[open]
	var before_stone: int = gs.stone
	var before_xp: int = gs.skill_xp("building", ME)
	if gs.move_structure(_at(open), _at(Vector2i(-1, -1)), 0) == "" or not is_same(gs.structures.get(open), carried) or gs.structures.has(Vector2i(-1, -1)):
		problems.append("A move onto the plot must leave the same fence in hand.")
	if gs.stone != before_stone or gs.skill_xp("building", ME) != before_xp:
		problems.append("A refused move must spend nothing and pay no XP.")
	if gs.move_structure(_at(open), _at(other), 1) != "" or gs.structures.has(open) or str(gs.structures[other].get("kind", "")) != "fence":
		problems.append("A free move must land on the new cell.")
	if gs.stone != before_stone:
		problems.append("Moving must not cost stone.")
	if gs.move_structure(_at(other), _at(other), 1) != "It is already there.":
		problems.append("The same spot and turn must say it is already there.")
	gs.free()
	return "\n".join(problems)


func test_cap_stone_overlap_and_free_move() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var gs: Node = _make()
	_level(gs, 90)
	gs.stone = 80
	gs.credits = 200
	var open: Vector2i = _room_cell()
	var other: Vector2i = _room[1]
	var problems: PackedStringArray = []
	if gs.place_structure(_at(open), "fence", 0) != "":
		gs.free()
		return "The fence did not place."
	if gs.place_stone(_at(open), StonePieces.PAD) != Structures.TAKEN_DOWN or gs.stone_pieces.has(open):
		problems.append("A stone must not go on a structure.")
	var before: int = gs.skill_xp("building", ME)
	if gs.move_structure(_at(open), _at(other), 0) != "" or gs.skill_xp("building", ME) != before:
		problems.append("A move must land and pay no XP.")
	var far: int = 5000
	var rec: Dictionary = (gs.structures[other] as Dictionary).duplicate()
	while gs.structures.size() < Structures.MAX_STRUCTURES:
		far += 1
		gs.structures[Vector2i(far, far)] = rec.duplicate()
	if gs.place_structure(_at(open), "fence", 0) != "The farm can hold no more." or gs.structures.has(open):
		problems.append("A full farm must refuse one more.")
	gs.free()
	return "\n".join(problems)


## What a job pays on top the first time that day.
func _daily_extra(source: String, level: int) -> int:
	var out: int = 0
	for id: String in DAILY_EXTRAS:
		var extra: Dictionary = DataManager.get_record(&"skills", id, "xp_sources")
		if level >= 30 and source in extra.on:
			out += int(extra.xp)
	return out


func test_repair_upgrade_and_xp_once() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var gs: Node = _make()
	_level(gs, 90)
	gs.stone = 80
	gs.credits = 200
	var open: Vector2i = _room_cell()
	var problems: PackedStringArray = []
	var before: int = gs.skill_xp("building", ME)
	if gs.place_structure(_at(open), "fence", 0) != "":
		gs.free()
		return "The fence did not place."
	var gained: int = gs.skill_xp("building", ME) - before
	if gained != int(DataManager.get_record(&"skills", "build_fence", "xp_sources").get("xp", -1)):
		problems.append("A fence must pay build_fence once: %d" % gained)
	gs.remove_structure(_at(open))
	gs.place_structure(_at(open), "fence", 0)
	if gs.skill_xp("building", ME) != before + gained:
		problems.append("Placing the same fence again must not pay again.")
	gs.structures[open]["wear"] = 12
	var credits: int = gs.credits
	if gs.repair_structure(_at(open)) != "" or int(gs.structures[open]["wear"]) != 0:
		problems.append("Repair must clear wear.")
	if gs.credits != credits - 3:  # 4 CR, a quarter less from Building 45
		problems.append("Repair must spend its credits.")
	var repaired: int = gs.skill_xp("building", ME)
	gs.structures[open]["wear"] = 12
	if gs.repair_structure(_at(open)) != "Already repaired today." or gs.skill_xp("building", ME) != repaired:
		problems.append("A second repair the same day must pay nothing.")
	gs.remove_structure(_at(open))
	gs.place_structure(_at(open), "shed", 0)
	var stone: int = gs.stone
	var xp: int = gs.skill_xp("building", ME)
	if gs.upgrade_structure(_at(open)) != "" or str(gs.structures[open]["kind"]) != "tool_barn":
		problems.append("A shed must become a tool barn.")
	if gs.stone != stone - 6 or gs.skill_xp("building", ME) != xp + 12 + _daily_extra("upgrade_structure", 90):
		problems.append("The upgrade must spend the difference and pay once: stone %d xp %d" % [gs.stone, gs.skill_xp("building", ME)])
	xp = gs.skill_xp("building", ME)
	if gs.upgrade_structure(_at(open)) == "" or gs.skill_xp("building", ME) != xp:
		problems.append("A tool barn must not upgrade again.")
	if not Structures.windbreak_near(open, { open: { "kind": "windbreak", "rot": 0 } }):
		problems.append("windbreak_near must see a windbreak on the cell.")
	if Structures.windbreak_near(open + Vector2i(9, 9), { open: { "kind": "windbreak", "rot": 0 } }):
		problems.append("windbreak_near must fall off.")
	if not Structures.stores("storage_crate") or Structures.stores("fence"):
		problems.append("Only the storage crate carries the storage flag.")
	gs.free()
	return "\n".join(problems)


func test_save_round_trip_and_bad_entries() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var gs: Node = _make()
	_level(gs, 90)
	gs.stone = 50
	gs.credits = 40
	var open: Vector2i = _room_cell()
	gs.place_structure(_at(open), "light_post", 1)
	gs.structures[open]["wear"] = 3
	var problems: PackedStringArray = []
	var data: Dictionary = gs.farm_to_dict()
	var back: Node = _make()
	if back.farm_from_dict(data) != "" or back.structures.get(open, {}).get("kind", "") != "light_post":
		problems.append("The structure must come back.")
	elif int(back.structures[open]["rot"]) != 1 or int(back.structures[open]["wear"]) != 3:
		problems.append("Rotation and wear must come back.")
	var told: Array[int] = [0]
	back.structures_changed.connect(func() -> void: told[0] += 1)
	back.farm_from_dict(data)
	if told[0] != 1:
		problems.append("Loading must tell that structures changed.")
	var worn: Dictionary = gs.farm_to_dict()
	worn["structures"][open]["wear"] = 500
	if back.farm_from_dict(worn) != "" or int(back.structures[open]["wear"]) != Structures.MAX_WEAR:
		problems.append("Wear above the top must clamp.")
	for bad: Dictionary in [
		{ "structures": [] },
		{ "structures": { "x": { "kind": "fence", "rot": 0 } } },
		{ "structures": { open: { "kind": "nope", "rot": 0 } } },
		{ "structures": { open: { "kind": "fence", "rot": 4 } } },
		{ "structures": { open: "fence" } },
		{ "structures": { open: { "kind": "shed", "rot": 0 }, open + Vector2i(1, 1): { "kind": "fence", "rot": 0 } } },
	]:
		var copy: Dictionary = gs.farm_to_dict()
		copy.merge(bad, true)
		if gs.farm_dict_problem(copy) == "":
			problems.append("Loaded %s" % [bad])
	var old: Dictionary = gs.farm_to_dict()
	old.erase("structures")
	if gs.farm_from_dict(old) != "" or not gs.structures.is_empty():
		problems.append("A save from before structures must load with none.")
	gs.free()
	back.free()
	return "\n".join(problems)


func test_structures_age_on_wooden_kinds() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var gs: Node = _make()
	_level(gs, 30)
	gs.stone = 20
	gs.place_structure(_at(_room_cell()), "fence", 0)
	gs.place_structure(_at(_room[1]), "path", 0)
	var told: Array[int] = [0]
	gs.structures_changed.connect(func() -> void: told[0] += 1)
	gs._age_structures()
	var wear: int = int(gs.structures[_room_cell()]["wear"])
	var problems: PackedStringArray = []
	if wear != Structures.WEAR_DAY and wear != Structures.WEAR_STORM:
		problems.append("A fence must weather: %d" % wear)
	if int(gs.structures[_room[1]]["wear"]) != 0:
		problems.append("A path must not weather.")
	if told[0] != 1:
		problems.append("Aging must tell listeners once.")
	gs.structures.clear()
	gs._age_structures()
	if told[0] != 1:
		problems.append("An empty farm must not tell listeners.")
	gs.free()
	return "\n".join(problems)


func test_building_gate_and_training() -> String:
	var problems: PackedStringArray = []
	var saved: Dictionary = GameState.player_skill_xp.duplicate(true)
	GameState.player_skill_xp = { ME: {} }
	GameState.give_skill_xp("building", GameState.xp_for_level(50), ME)
	if BuildingGate.meets(BuildingGate.HOUSE_LOFT, ME):
		problems.append("Building 50 alone must not open the loft.")
	if BuildingGate.meets("house_bigger_footprint", ME):
		problems.append("Building 50 must not open a footprint that also needs Decorating 20.")
	GameState.give_skill_xp("decorating", GameState.xp_for_level(30), ME)
	if not BuildingGate.meets(BuildingGate.HOUSE_LOFT, ME):
		problems.append("Building 50 and Decorating 30 must open the loft.")
	if BuildingGate.meets(BuildingGate.HOUSE_STOREY, ME):
		problems.append("The second storey still needs Building 55 and Decorating 40.")
	var storey: Dictionary = DataManager.get_record(&"skills", BuildingGate.HOUSE_STOREY, "unlocks")
	var effects: String = GameState.skill_effects_text("building", ME)
	if int(storey.get("level", 0)) != 55 or not effects.contains("Level 55: A second story") or effects.count("A second story") != 1:
		problems.append("Building should list the second storey once at level 55. " + effects)
	if BuildingGate.level_text({ "building": 50, "decorating": 30 }) != "Building 50 + Decorating 30":
		problems.append("Level text was %s" % BuildingGate.level_text({ "building": 50, "decorating": 30 }))
	if not BuildingGate.can_build("fence", ME) or BuildingGate.can_build("lookout_tower", ME):
		problems.append("can_build must follow the kind's Building level.")
	GameState.player_skill_xp = saved
	if not GameState.training_gaps("building").is_empty():
		problems.append("Building training gaps: %s" % [GameState.training_gaps("building")])
	var table: Array = DataManager.get_record(&"skills", "building", "skills").get("training", [])
	var last: int = 0
	for tier: Dictionary in table:
		var source: String = str(tier.get("source", ""))
		var record: Dictionary = DataManager.get_record(&"skills", source, "xp_sources")
		if record.is_empty():
			problems.append("Missing source %s" % source)
		if source in DAILY_EXTRAS:
			continue
		if source == "station_project_stage":  # slice 1185: everyone can help from level 1, so it is no step of the ladder
			continue
		var gap: int = int(tier["min_level"]) - last
		if last > 0 and (gap < 2 or gap > 5):
			problems.append("Tier gap %d at level %s" % [gap, tier["min_level"]])
		last = int(tier["min_level"])
	for first: int in range(1, 100, 10):
		var end: int = mini(first + 9, 99)
		var sources: Dictionary = {}
		for tier: Dictionary in table:
			var at: int = int(tier["min_level"])
			if at >= first and at <= end:
				sources[str(tier["source"])] = true
		if sources.size() < 2:
			problems.append("Band %d-%d has %d sources." % [first, end, sources.size()])
	for kind: String in Structures.kinds():
		var gate: int = Structures.level_of(kind)
		var lined: bool = false
		for tier: Dictionary in table:
			if int(tier["min_level"]) == gate and str(tier["source"]) == Structures.source_of(kind):
				lined = true
		if not lined:
			problems.append("%s level %d is not on its family's tier." % [kind, gate])
	return "\n".join(problems)


func test_each_building_training_tier_awards_its_xp_at_its_level() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var table: Array = DataManager.get_record(&"skills", "building", "skills").get("training", [])
	var problems: PackedStringArray = []
	for tier: Dictionary in table:
		var source: String = str(tier["source"])
		if source in DAILY_EXTRAS:
			continue
		var gs: Node = _make()
		var level: int = int(tier["min_level"])
		_level(gs, level)
		gs.stone = 100
		gs.credits = 500
		var at: Vector3i = _at(_room_cell())
		var setup: String = ""
		if source == "repair_structure":
			setup = gs.place_structure(at, "fence", 0)
			gs._age_structures()
		elif source == "upgrade_structure":
			setup = gs.place_structure(at, "shed", 0)
		var xp_before: int = gs.skill_xp("building", ME)
		var result: String = setup if setup != "" else _do_building_training(gs, at, source, level)
		var gained: int = gs.skill_xp("building", ME) - xp_before
		if result != "" or gained != int(tier["xp"]) + _daily_extra(source, level):
			problems.append("Building %d %s earned %d of %d XP. %s" % [level, source, gained, int(tier["xp"]) + _daily_extra(source, level), result])
		gs.free()
	return "\n".join(problems)


func _do_building_training(gs: Node, at: Vector3i, source: String, level: int) -> String:
	match source:
		"place_structure":
			return gs.place_stone(at, StonePieces.WALL)
		"repair_structure":
			return gs.repair_structure(at)
		"upgrade_structure":
			return gs.upgrade_structure(at)
		"station_project_stage":  # slice 1185
			var project: Dictionary = StationProjects.fresh()
			project.open = StationProjects.FOOTBRIDGE
			gs.station_projects = project
			StationProjects._finish_stage(gs, [ME])
			return ""
	for kind: String in Structures.kinds():
		if Structures.source_of(kind) == source and Structures.level_of(kind) <= level:
			return gs.place_structure(at, kind, 0)
	return "No structure for this source is available at this level."


func test_terrain_changed_reseats_placed_structure() -> String:
	var scan: String = _scan()
	if scan != "":
		return scan
	var cell: Vector2i = _room_cell()
	var saved_structures: Dictionary[Vector2i, Dictionary] = GameState.structures.duplicate(true)
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug.duplicate()
	var saved_levels: Dictionary[Vector2i, float] = Terrain.level_points.duplicate()
	GameState.structures.clear()
	GameState.structures[cell] = { "kind": "fence", "rot": 0, "wear": 0 }
	GameState.dug.clear()
	Terrain.level_points.clear()
	var view := StructuresView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var node_name := "%d_%d" % [cell.x, cell.y]
	var before: float = (view.get_node(node_name) as Node3D).position.y
	GameState.dug[cell] = 1
	GameState.terrain_changed.emit()
	var built_y: float = (view.get_node(node_name) as Node3D).position.y
	view.free()
	GameState.structures = saved_structures
	GameState.dug = saved_dug
	Terrain.level_points = saved_levels
	return "" if is_equal_approx(built_y, before - Terrain.DIG_STEP_M) else "A placed structure must follow the changed ground height."


func test_build_mode_can_close_when_the_rover_is_away() -> String:
	var farm: Node = MainFarmScript.new()
	var rover := RoverController.new()
	var hud := BuildHUD.new()
	rover.rover_id = GameState.ROVER
	farm._rover = rover
	farm._hud = hud
	var zone: String = GameState.rover_zone
	var depth: int = GameState.rover_depth
	var heat_trip: bool = GameState.zone_heat_trip
	var lent: bool = GameState.rover_lent
	var lent_from: String = GameState.rover_lent_from
	var loading: bool = GameState._putting_farm
	var walkers: Dictionary = CoopWalkers.out.duplicate()
	var asking: bool = CoopWalkers.asking
	GameState._putting_farm = true
	GameState.rover_zone = GameState.TUNNELS_ZONE
	GameState.rover_lent = true
	GameState.rover_lent_from = rover.rover_id
	CoopWalkers.out.erase(GameState.local_player_id)
	CoopWalkers.asking = false
	var toggle := InputEventAction.new()
	toggle.action = &"build_mode"
	toggle.pressed = true
	farm._build_on = true
	farm._build_carrying = true
	farm._handle_build(toggle)
	var closed: bool = not farm._build_on and not farm._build_carrying
	farm._handle_build(toggle)
	var still_closed: bool = not farm._build_on
	GameState.rover_zone = zone
	GameState.rover_depth = depth
	GameState.zone_heat_trip = heat_trip
	GameState.rover_lent = lent
	GameState.rover_lent_from = lent_from
	GameState._putting_farm = loading
	CoopWalkers.out = walkers
	CoopWalkers.asking = asking
	farm.free()
	rover.free()
	hud.free()
	if not closed:
		return "An away rover must not prevent closing Build Mode and dropping the carry."
	return "" if still_closed else "Build Mode must stay closed when the rover is away."


func test_upgrade_preview_uses_the_existing_origin_and_rotation() -> String:
	var saved := GameState.structures
	var xp := GameState.player_skill_xp
	var stone := GameState.stone
	var credits := GameState.credits
	GameState.structures = {}
	GameState.player_skill_xp = { GameState.local_player_id: { "building": GameState.xp_for_level(60) } }
	GameState.stone = 6
	GameState.credits = 20
	var farm := BuildMoveFarm.new()
	farm._structures_view = StructuresView.new()
	var hud := BuildHUD.new()
	farm._hud = hud
	farm._build_on = true
	farm._build_kind = "tool_barn"
	var problem := "No clear spot for a tool barn."
	for x: int in range(-30, 30):
		var origin := Vector2i(x, -20)
		if GameState.preview_structure(_at(origin), "tool_barn", 1) != "":
			continue
		GameState.structures[origin] = { "kind": "shed", "rot": 1 }
		farm.target_cell = origin + Vector2i.ONE
		farm._update_build_preview()
		var ghost := farm._structures_view._ghost
		var center := (Vector2(origin) + Vector2(1.0, 1.5)) * Terrain.CELL_M
		problem = ""
		if farm._build_why != "" or ghost == null or Vector2(ghost.position.x, ghost.position.z) != center:
			problem = "A shed upgrade should be green at the rotated shed's origin: %s" % farm._build_why
		elif "6 stone, 20 CR" not in hud.build_text:
			problem = "The preview should quote only the upgrade cost: %s" % hud.build_text
		elif GameState.stone != 6 or GameState.credits != 20 or GameState.structures[origin].kind != "shed":
			problem = "Previewing the upgrade must not buy it."
		break
	farm._structures_view.free()
	farm._hud.free()
	farm.free()
	GameState.structures = saved
	GameState.player_skill_xp = xp
	GameState.stone = stone
	GameState.credits = credits
	return problem


func test_carrying_sends_the_carried_kind_footprint_and_selected_rotation() -> String:
	var farm := BuildMoveFarm.new()
	var source := Vector2i(-10, -10)
	var saved := GameState.structures.duplicate(true)
	var was_guest := FarmCommands.guest
	var old_remote := FarmCommands.remote
	var sent: Array = []
	GameState.structures.clear()
	GameState.structures[source] = { "kind": "tool_barn", "rot": 0, "wear": 0, "day_built": 4 }
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> String:
		sent.append_array([action, arguments])
		return ""
	farm._hud = BuildHUD.new()
	farm._build_on = true
	farm.target_cell = source
	await farm._build_place()
	# An unchanged copy from FarmSync should keep the move alive.
	GameState.structures[source] = GameState.structures[source].duplicate()
	farm.target_cell = Vector2i(10, 10)
	farm._build_rot = 1
	await farm._build_place()
	farm._hud.free()
	FarmCommands.remote = old_remote
	FarmCommands.guest = was_guest
	GameState.structures = saved
	farm.free()
	var expected := [&"move_structure", [Vector3i(-10, 0, -10), Vector3i(9, 0, 10), 1, "tool_barn", 4]]
	return "" if sent == expected else "Expected the move command to use the rotated barn's footprint: %s" % [sent]


func test_the_view_builds_every_kind_and_frees() -> String:
	var saved: Dictionary = GameState.structures.duplicate(true)
	GameState.structures.clear()
	var i: int = 0
	for kind: String in Structures.kinds():
		GameState.structures[Vector2i(i * 4, 80)] = {
			"kind": kind, "rot": 0, "day_built": 0, "wear": 0, "upgraded": false, "repaired_day": -1,
		}
		i += 1
	var view := StructuresView.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(view)
	var problems: PackedStringArray = []
	if view.get_child_count() != Structures.kinds().size():
		problems.append("The view must have one child per kind, got %d." % view.get_child_count())
	var lamp: bool = false
	var fence_body: bool = false
	var path_body: bool = false
	for child: Node in view.get_children():
		if child.get_node_or_null("Lamp") != null:
			lamp = true
		if child.name == "0_80":
			fence_body = child.get_node_or_null("Body") is StaticBody3D
		if child.name == "4_80":
			path_body = child.get_node_or_null("Body") != null
	if not lamp:
		problems.append("A light post must carry a Lamp.")
	if not fence_body:
		problems.append("A fence must have a body.")
	if path_body:
		problems.append("A path must not have a body.")
	view.set_ghost(Vector2i(70, 80), "fence", 0, true, true)
	if view.get_node_or_null("Ghost") == null:
		problems.append("The ghost must show.")
	view.set_ghost(Vector2i.ZERO, "", 0, false, false)
	if view.get_node_or_null("Ghost") != null:
		problems.append("The ghost must go away.")
	view.free()
	if is_instance_valid(view):
		problems.append("The view must free.")
	GameState.structures.clear()
	for origin: Variant in saved:
		GameState.structures[origin] = saved[origin]
	return "\n".join(problems)


func test_a_saved_fence_at_the_mast_can_be_kept_or_taken_down() -> String:
	for world_seed: int in range(1, 11):
		var mast := Terrain.cell_at(Kites.rack(world_seed))
		for rot: int in [0, 1]:
			var step := Vector2i.RIGHT if rot == 0 else Vector2i.DOWN
			if Structures.bare_ground_problem(mast + step, world_seed) != "" \
					or Structures.bare_ground_problem(mast + step * 2, world_seed) != "":
				continue
			var farm: Node = _make(world_seed)
			_level(farm, 90)
			farm.stone = 50
			farm.credits = 100
			var save: Dictionary = farm.farm_to_dict()
			save.structures[mast] = {"kind": "fence", "rot": rot, "wear": 16, "day_built": 1}
			var why: String = farm.farm_from_dict(save)
			if why == "":
				why = _keep_fence(farm, mast, rot)
			farm.free()
			return why
	return "No room to extend the saved fence."


func _keep_fence(farm: Node, mast: Vector2i, rot: int) -> String:
	var at := _at(mast)
	if farm.structures.get(mast, {}).get("wear") != 16:
		return "The saved fence at the mast lost its wear or disappeared."
	if farm.repair_structure(at) != "" or farm.structures[mast].wear != 0:
		return "The old fence at the mast must still take a repair."
	if farm.preview_structure(at, "long_fence", rot, ME, mast) != "" or farm.upgrade_structure(at) != "":
		return "The old fence must still be able to grow away from the mast."
	if farm.structures[mast].kind != "long_fence" or farm.remove_structure(at) != "" or not farm.structures.is_empty():
		return "The upgraded fence could not be taken down."
	if farm.place_structure(at, "fence", rot) != "Keep the kite mast clear.":
		return "Taking the fence down must give the cell back to the mast."
	return ""


func test_skipping_a_neighbor_does_not_let_an_upgrade_reach_the_mast() -> String:
	# Road runs left of and above the mast (test_structures_coop holds that over many farms). A footprint that
	# reaches the mast from another cell takes one of those first, so problem() never gets as far as the mast.
	# Ask about the mast cell alone, as it does for each cell of an upgrade.
	for world_seed: int in range(1, 11):
		var mast := Terrain.cell_at(Kites.rack(world_seed))
		for step: Vector2i in [Vector2i.LEFT, Vector2i.UP]:
			var old := {mast + step: {"kind": "fence", "rot": 0}}
			var why := Structures._cell_problem(mast, old, {}, {}, world_seed, mast + step)
			if why != "Keep the kite mast clear.":
				return "Extending a fence onto the mast gave '%s'." % why
	return ""
