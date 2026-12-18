extends RefCounted
## Slice 352: ColonyRuin.on_footprint takes a farm CELL, and the footprint is in metres
## (Terrain.CELL_M per cell). The ruin's ground (x 82-100 m, z 4-16 m) is cells x 41-49,
## z 2-7: those are refused; the cells beside it, and the far cells the old cell-as-metre
## check refused (x 82-100, z 4-16 as cells), are not refused for the ruin.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEED: int = 424242
const INSIDE: Array[Vector2i] = [Vector2i(41, 2), Vector2i(49, 7), Vector2i(45, 5), Vector2i(41, 7), Vector2i(49, 2)]
## One cell outside each edge.
const BESIDE: Array[Vector2i] = [Vector2i(40, 5), Vector2i(50, 5), Vector2i(45, 1), Vector2i(45, 8)]
## Cells the old check refused, far from the ruin.
const OLD_BUG: Array[Vector2i] = [Vector2i(90, 5), Vector2i(85, 10), Vector2i(99, 15)]


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.stone = 99
	farm.credits = 999
	return farm


func _at(cell: Vector2i) -> Vector3i:
	return Vector3i(cell.x, 0, cell.y)


## [dig, place_stone, place_structure, preview_structure] answers at `cell` on a fresh farm.
func _answers(cell: Vector2i) -> Array[String]:
	var farm: Node = _farm()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var out: Array[String] = [
		farm.dig_problem(cell),
		farm.place_stone(_at(cell), StonePieces.PAD),
		farm.place_structure(_at(cell), "fence", 0),
		farm.preview_structure(_at(cell), "fence", 0),
	]
	FarmCommands.guest = held_guest
	farm.free()
	return out


func test_the_ruin_ground_is_refused_in_cells() -> String:
	var problems: PackedStringArray = []
	for cell: Vector2i in INSIDE:
		if not ColonyRuin.on_footprint(cell):
			problems.append("Cell %s is under the ruin." % cell)
		var answers: Array[String] = _answers(cell)
		for i: int in answers.size():
			if answers[i] != ColonyRuin.DIG_REFUSAL:
				problems.append("%s at %s must be refused for the ruin, got '%s'." % [["dig", "place_stone", "place_structure", "preview"][i], cell, answers[i]])
	for spot: Vector2 in [ColonyRuin.ENTRANCE_AT, ColonyRuin.PARK_AT, ColonyRuin.FOOTPRINT_AT]:
		if not ColonyRuin.on_footprint(Terrain.cell_at(spot)):
			problems.append("The cell under %s m must be on the ruin." % spot)
	return "\n".join(problems)


func test_beside_the_ruin_and_the_old_far_cells_are_not_the_ruin() -> String:
	var problems: PackedStringArray = []
	for cell: Vector2i in BESIDE + OLD_BUG:
		if ColonyRuin.on_footprint(cell):
			problems.append("Cell %s is not under the ruin." % cell)
		var answers: Array[String] = _answers(cell)
		if ColonyRuin.DIG_REFUSAL in answers:
			problems.append("Nothing at %s may be refused for the ruin, got %s." % [cell, answers])
	return "\n".join(problems)


## Builds already on the ruin's cells in an old save (made while the check missed them)
## load as they were: the load does not judge cells by the ruin.
func test_an_old_save_with_builds_on_the_ruin_loads_them() -> String:
	var farm: Node = _farm()
	var problems: PackedStringArray = []
	var open: Vector2i = Structures.NO_ORIGIN
	for x: int in range(-30, 30, 3):
		for z: int in range(-30, 30, 3):
			if open == Structures.NO_ORIGIN and farm.place_structure(_at(Vector2i(x, z)), "fence", 0) == "":
				open = Vector2i(x, z)
	if open == Structures.NO_ORIGIN:
		farm.free()
		return "No open cell for a fence."
	var fence: Dictionary = farm.structures[open]
	farm.structures.erase(open)
	farm.structures[Vector2i(45, 5)] = fence
	farm.stone_pieces[Vector2i(46, 5)] = StonePieces.PAD
	farm.dug[Vector2i(44, 4)] = 1
	var saved: Dictionary = farm.farm_to_dict()
	farm.free()
	var loaded: Node = _farm()
	var why: String = loaded.farm_from_dict(saved)
	if why != "":
		problems.append("A save with builds on the ruin must load, got '%s'." % why)
	if not loaded.structures.has(Vector2i(45, 5)) or loaded.structures[Vector2i(45, 5)].get("kind") != "fence":
		problems.append("The fence on the ruin must be kept: %s." % [loaded.structures])
	if loaded.stone_pieces.get(Vector2i(46, 5), -1) != StonePieces.PAD:
		problems.append("The pad on the ruin must be kept: %s." % [loaded.stone_pieces])
	if loaded.dug.get(Vector2i(44, 4), 0) != 1:
		problems.append("The dug cell on the ruin must be kept.")
	# Taken up it may be: what was built can be taken back, nothing new goes on.
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	if loaded.place_stone(_at(Vector2i(46, 5)), StonePieces.TAKE_UP) != "" or loaded.stone_pieces.has(Vector2i(46, 5)):
		problems.append("A pad left on the ruin must be able to come up.")
	if loaded.place_stone(_at(Vector2i(46, 5)), StonePieces.PAD) != ColonyRuin.DIG_REFUSAL:
		problems.append("A new pad on the ruin must be refused after the load.")
	FarmCommands.guest = held_guest
	loaded.free()
	return "\n".join(problems)
