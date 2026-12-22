extends RefCounted
## The coffee truck's way is kept clear (slice 425): nothing is built, dug or scattered on it,
## and an old save's building there is taken up for all it cost.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEED: int = 425


## The cells only the truck's own rule keeps clear: on its way, not on a road or a plaza.
func _pocket_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in CoffeeTruck.lane_cells():
		if not BiomeData.is_road_cell(cell) and not BiomeData.is_plaza_cell(cell) and Terrain.can_dig(cell):
			out.append(cell)
	out.sort()
	return out


func test_the_way_covers_the_truck_all_round_its_loop() -> String:
	var length: float = CoffeeTruck.loop_length()
	var steps: int = 1500
	for i: int in steps:
		var state: Dictionary = { "s": length * i / steps, "held": 0.0, "yaw": 0.0, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
		var here: Vector2 = CoffeeTruck.pose(state, 12.0)["at"]
		if not CoffeeTruck.on_lane(Terrain.cell_at(here)):
			return "At %s m the truck is at %s, off its own way." % [state["s"], here]
	for stop: Dictionary in CoffeeTruck.stops():
		var front: Vector2 = CoffeeTruck.heading_of(float(stop["yaw"])) * (CoffeeTruck.length_m() * 0.5 - 0.05)
		var side: Vector2 = CoffeeTruck.right_of(float(stop["yaw"])) * (CoffeeTruck.width_m() * 0.5 - 0.05)
		for corner: Vector2 in [front + side, front - side, side - front, -front - side]:
			if not CoffeeTruck.on_lane(Terrain.cell_at(Vector2(stop["at"]) + corner)):
				return "Parked at %s, a corner of the truck is off its own way." % stop["id"]
	return ""


func test_digging_building_and_stone_are_refused_on_the_way_and_not_beside_it() -> String:
	var cells: Array[Vector2i] = _pocket_cells()
	if cells.size() < 5:
		return "The way should have ground of its own between the roads, got %d cells." % cells.size()
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.stone = 500
	farm.credits = 5000
	var problem: String = ""
	for cell: Vector2i in cells:
		var at := Vector3i(cell.x, 0, cell.y)
		for answer: String in [farm.dig_problem(cell), farm.place_stone(at, StonePieces.PAD), farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if answer != CoffeeTruck.LANE_TEXT:
				problem = "On the truck's way at %s the answer was '%s'." % [cell, answer]
		if problem != "":
			break
	var free: int = 0
	for cell: Vector2i in cells:
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var beside: Vector2i = cell + side
			if CoffeeTruck.on_lane(beside):
				continue
			var answer: String = farm.dig_problem(beside)
			if problem == "" and answer == CoffeeTruck.LANE_TEXT:
				problem = "Beside the truck's way at %s digging should not be refused for the truck." % beside
			free += 1 if answer == "" else 0
	if problem == "" and free == 0:
		problem = "Somewhere right beside the truck's way the ground should be free to dig."
	farm.free()
	return problem


func test_nothing_is_scattered_on_the_way_over_seeds() -> String:
	var problem: String = ""
	for world_seed: int in range(1, 21):
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if CoffeeTruck.on_lane(Terrain.cell_at(prop["at"])):
				problem = "Seed %d scatters %s on the truck's way at %s." % [world_seed, prop["kind"], prop["at"]]
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			if _touches(prop["at"], Vector2(size.x, size.z) * 0.5):
				problem = "Seed %d puts big %s on the truck's way at %s." % [world_seed, prop["kind"], prop["at"]]
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if CoffeeTruck.on_lane(Terrain.cell_at(Vector2(plant.at.x, plant.at.z))):
				problem = "Seed %d grows a plant on the truck's way at %s." % [world_seed, plant.at]
		var laid: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		for id: StringName in laid:
			if _touches(laid[id], FarmBoulders.half_size(id)):
				problem = "Seed %d puts boulder %s on the truck's way at %s." % [world_seed, id, laid[id]]
		if problem != "":
			break
	return problem


func _touches(at: Vector2, half: Vector2) -> bool:
	var low: Vector2i = Terrain.cell_at(at - half)
	var high: Vector2i = Terrain.cell_at(at + half)
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			if CoffeeTruck.on_lane(Vector2i(x, z)):
				return true
	return false


func test_an_old_save_has_the_way_cleared_once_with_everything_paid_back() -> String:
	var cells: Array[Vector2i] = _pocket_cells()
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	(Engine.get_main_loop() as SceneTree).root.add_child(gs)
	var problem: String = ""
	if RiverSave.settle(gs) != 0:
		problem = "A new farm has nothing to clear."
	var fence: Vector2i = cells[0]
	var wall: Vector2i = cells[1]
	var hole: Vector2i = cells[2]
	var pocket: Vector2i = cells[3]
	gs.structures[fence] = { "kind": "fence", "rot": 0, "wear": 0 }
	gs.stone_pieces[wall] = StonePieces.WALL
	gs.dug[hole] = 2
	gs.dug[pocket] = 1
	gs.new_pockets.append(pocket)
	gs.stone = 5
	var phone: int = gs.phone_count
	var cleared: int = RiverSave.settle(gs)
	var stone: int = 5 + int(Structures.cost_of("fence").get("stone", 0)) + StonePieces.cost(StonePieces.WALL)
	if problem != "":
		pass
	elif cleared != 3:
		problem = "The fence, the wall and the hole should be cleared, got %d things." % cleared
	elif gs.structures.has(fence) or gs.stone_pieces.has(wall) or gs.dug.has(hole):
		problem = "The truck's way should be clear."
	elif gs.stone != stone:
		problem = "All the stone should come back: %d, got %d." % [stone, gs.stone]
	elif int(gs.dug.get(pocket, 0)) != 1 or not gs.new_pockets.has(pocket):
		problem = "An ore pocket on the way, and its hole, should stay."
	elif gs.phone_count != phone + 1:
		problem = "One phone message should say so, got %d." % (gs.phone_count - phone)
	var saved: String = JSON.stringify(gs.farm_to_dict())
	if problem == "" and (RiverSave.settle(gs) != 0 or JSON.stringify(gs.farm_to_dict()) != saved or gs.phone_count != phone + 1):
		problem = "Loading it again should change nothing more."
	gs.free()
	FarmCommands.guest = guest
	return problem
