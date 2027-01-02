extends RefCounted
## The bigger lab dome (slice 1239): the scene, the numbers in LabDome and the ground round it agree,
## and a farm saved before it grew loses nothing and traps nobody.

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const LAB: String = "WorldView/WorldViewport/World/Airlock"


func _farm() -> Node:
	var farm: Node = Farm.new()
	farm.build_registry()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	return farm


## The parts of the scene read without running it.
func _place(scene: Node, path: String) -> Transform3D:
	var at: Node = scene
	var out := Transform3D.IDENTITY
	for part: String in path.split("/"):
		at = at.get_node(part)
		if at is Node3D:
			out *= (at as Node3D).transform
	return out


func test_the_scene_matches_the_numbers() -> String:
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var why: String = ""
	var door: Vector3 = _place(scene, LAB).origin
	var dome: Transform3D = _place(scene, LAB + "/Lab/Body/Dome")
	var porch: Transform3D = _place(scene, LAB + "/Lab/Body/Vestibule")
	var can: CylinderShape3D = scene.get_node(LAB + "/Lab/Body/Dome").shape
	var box: BoxShape3D = scene.get_node(LAB + "/Lab/Body/Vestibule").shape
	if Vector2(door.x, door.z).distance_to(LabDome.DOOR) > 0.01:
		why = "The door is at %s." % door
	elif Vector2(dome.origin.x, dome.origin.z).distance_to(LabDome.CENTER) > 0.02 or not is_equal_approx(can.radius, LabDome.R):
		why = "The round part is at %s, %s m." % [dome.origin, can.radius]
	elif Vector2(porch.origin.x, porch.origin.z).distance_to(LabDome.PORCH_AT) > 0.02 or not Vector2(box.size.x, box.size.z).is_equal_approx(LabDome.PORCH_HALF * 2.0):
		why = "The porch is at %s, %s." % [porch.origin, box.size]
	elif absf(absf(Vector2(porch.basis.x.x, porch.basis.x.z).normalized().dot(Vector2.from_angle(LabDome.PORCH_TURN))) - 1.0) > 0.001:
		why = "The porch is turned another way."
	elif not is_equal_approx(scene.get_node(LAB + "/Lab").model_scale, 0.2 * LabDome.SCALE):
		why = "The model is another size."
	elif StationLayout.site_at("cal_lab").distance_to(LabDome.DOOR) > 0.01 or absf(float(DoorGrease.num("DOOR_X")) - LabDome.DOOR.x) > 0.01 or absf(float(DoorGrease.num("DOOR_Z")) - LabDome.DOOR.y) > 0.01:
		why = "The map or Bram's door test has the old door."
	# What stands beside it is not in it.
	for path: String in ["Airlock/Lab/ChillerModel", "FieldCalPad/Tripod", "FieldCalPad/SignModel"]:
		var at: Vector3 = _place(scene, "WorldView/WorldViewport/World/" + path).origin
		if why == "" and (Vector2(at.x, at.z).distance_to(LabDome.CENTER) < LabDome.R + 0.3 or Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), LabDome.porch(0.4))):
			why = "%s is in the wall, at %s." % [path, at]
	scene.free()
	return why


func test_nothing_else_stands_in_it() -> String:
	for world_seed: int in range(0, 40):
		for id: StringName in FarmBoulders.ROCKS:
			var at: Vector2 = FarmBoulders.position_of(id, world_seed)
			var half: Vector2 = FarmBoulders.half_size(id)
			if LabDome.CENTER.distance_to(LabDome.CENTER.clamp(at - half, at + half)) < LabDome.R:
				return "%s is in it on farm %d." % [id, world_seed]
	var spots: Array[Vector2] = [GameState.Gnats.TREE]
	spots.append_array(CollapseCase.SPOTS)
	for row: Array in MugTrays.POINTS:
		spots.append_array(row)
	for at: Vector2 in spots:
		if Geometry2D.is_point_in_polygon(at, LabDome.circle(0.5)) or Geometry2D.is_point_in_polygon(at, LabDome.porch(0.5)):
			return "%s is in it." % at
	return ""


func test_old_farms_keep_their_rocks_and_ore() -> String:
	var old: Array[Vector4] = BiomeData.first_spots(0)
	var now: Array[Vector4] = BiomeData.spots(0)
	var changed: int = 0
	for i: int in now.size():
		if old[i] != now[i]:
			changed += 1
	if changed != 3 or not Vector4(18.5, 7, 5.5, 5.5) in old or not Vector4(21.5, 10.2, 2, 2) in old or not Vector4(20, 13, 1, 1) in old:
		return "%d rows differ: the draws would move." % changed
	return ""


func test_no_building_or_digging_there() -> String:
	var farm: Node = _farm()
	var why: String = ""
	for cell: Vector2i in LabDome.cells():
		if Terrain.can_dig(cell):
			why = "%s can be dug: a farm could have a hole, a wall or ore under the dome." % cell
	var wall: Array[Vector2] = [LabDome.CENTER, LabDome.PORCH_AT, Vector2(19, 15), Vector2(25, 9), Vector2(23, 15)]
	for at: Vector2 in wall:
		var cell: Vector2i = Terrain.cell_at(at)
		if Structures.bare_ground_problem(cell, 0) != LabDome.KEEP or farm.dig_problem(cell) == "":
			why = "%s can be used." % at
	for at: Vector2 in [Vector2(29, 11), Vector2(29, 13)]:
		if LabDome.on_footprint(Terrain.cell_at(at)):
			why = "%s is kept for no reason." % at
	farm.free()
	return why


func test_an_old_farm_loses_nothing() -> String:
	var farm: Node = _farm()
	var stock: int = farm.stone
	var credits: int = farm.credits
	var crate: Dictionary = Structures.cost_of("storage_crate")
	for at: Vector2 in [Vector2(19, 15), Vector2(25, 9), Vector2(29, 9)]:
		farm.structures[Terrain.cell_at(at)] = {"kind": "storage_crate", "rot": 0, "day_built": 1, "wear": 0}
	stock += int(crate.get("stone", 0)) * 2
	credits += int(crate.get("credits", 0)) * 2
	var why: String = ""
	for i: int in 2:
		why += farm.farm_from_dict(farm.farm_to_dict())
		if farm.structures.size() != 1 or farm.stone != stock or farm.credits != credits:
			why += "Load %d: %s left, stone %d of %d, credits %d of %d. " % [i, farm.structures.keys(), farm.stone, stock, farm.credits, credits]
		if farm.phone_log.count(LabDome.CLEARED) != 1:
			why += "Load %d: told %d times. " % [i, farm.phone_log.count(LabDome.CLEARED)]
	farm.free()
	return why


func test_nobody_is_left_inside() -> String:
	var farm: Node = _farm()
	var why: String = ""
	for at: Vector2 in [Vector2(20, 14.4), Vector2(25.2, 9.0), Vector2(24.4, 13.0), Vector2(22.6, 14.0)]:
		farm.rover_transforms["player_1"] = Transform3D(Basis(Vector3.UP, 0.4), Vector3(at.x, 0.05, at.y))
		CoopWalkers.out["player_1"] = [at.x, 0.0, at.y, 0.0, 0.0]
		RiverSave.settle(farm)
		var pose: Vector3 = farm.rover_transforms["player_1"].origin
		var on_foot: Array = CoopWalkers.out["player_1"]
		for now: Vector2 in [Vector2(pose.x, pose.z), Vector2(on_foot[0], on_foot[2])]:
			if Geometry2D.is_point_in_polygon(now, LabDome.circle(0.2)) or Geometry2D.is_point_in_polygon(now, LabDome.porch(0.2)):
				why += "%s is still in the wall at %s. " % [at, now]
			elif now.distance_to(at) > 12.0:
				why += "%s was sent far off to %s. " % [at, now]
		var before: Transform3D = farm.rover_transforms["player_1"]
		RiverSave.settle(farm)
		if farm.rover_transforms["player_1"] != before:
			why += "It moved twice. "
	CoopWalkers.out.erase("player_1")
	farm.free()
	return why


func test_a_well_rig_there_moves_with_its_work() -> String:
	var farm: Node = _farm()
	var cell0: Vector2i = Terrain.cell_at(Vector2(25, 9))
	var site: Vector2 = WellRig.site_of(cell0)
	farm.well_state = {"stage": "drill", "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "pipes": 2, "depth": 3}
	var moved: int = RiverSave._move_well_rig(farm, LabDome.on_footprint)
	var now := Vector2i(farm.well_state.cell0[0], farm.well_state.cell0[1])
	var at := Vector2(farm.well_state.site[0], farm.well_state.site[1])
	var why: String = ""
	if moved != 1 or WellRig.pad_cells(now).any(LabDome.on_footprint) or at != WellRig.site_of(now):
		why = "The rig is at %s." % at
	elif farm.well_state.pipes != 2 or farm.well_state.depth != 3 or farm.well_state.stage != "drill":
		why = "Its work is lost."
	elif RiverSave._move_well_rig(farm, LabDome.on_footprint) != 0:
		why = "It moved twice."
	farm.free()
	return why


## The jar shelf moved for the dome. A rover or a player who stood at its new place, or at its other
## place on a farm where that one is taken, is beside it after loading.
func test_nobody_is_left_in_the_jar_shelf() -> String:
	var farm: Node = _farm()
	var why: String = ""
	for world_seed: int in [1, 44]:
		farm.world_seed = world_seed
		var shelf: Vector2 = GameState.Gnats.shelf(farm)
		if shelf != (GameState.Gnats.TREE if world_seed == 1 else GameState.Gnats.OTHER_TREE):
			why += "The shelf is at %s on farm %d. " % [shelf, world_seed]
		farm.rover_transforms["player_1"] = Transform3D(Basis(Vector3.UP, 0.4), Vector3(shelf.x + 0.1, 0.05, shelf.y))
		CoopWalkers.out["player_1"] = [shelf.x, 0.0, shelf.y, 0.0, 0.0]
		RiverSave.settle(farm)
		var pose: Transform3D = farm.rover_transforms["player_1"]
		var on_foot: Array = CoopWalkers.out["player_1"]
		for now: Vector2 in [Vector2(pose.origin.x, pose.origin.z), Vector2(on_foot[0], on_foot[2])]:
			if now.distance_to(shelf) < 0.6 or now.distance_to(shelf) > 12.0:
				why += "%s is no place beside the shelf at %s. " % [now, shelf]
		RiverSave.settle(farm)
		if farm.rover_transforms["player_1"] != pose or CoopWalkers.out["player_1"] != on_foot:
			why += "It moved twice. "
	CoopWalkers.out.erase("player_1")
	farm.free()
	return why


func _rig(farm: Node) -> void:
	var cell0: Vector2i = Terrain.cell_at(Vector2(25, 9))
	var site: Vector2 = WellRig.site_of(cell0)
	farm.well_state = {"stage": "drilling", "site": [site.x, site.y], "cell0": [cell0.x, cell0.y], "valve": 0, "pipes": 1, "depth": 2, "mud": 1,
		"tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0, "ref": -1.0, "last": "", "hours": 0.0}


func _rig_cell(farm: Node) -> Vector2i:
	return Vector2i(farm.well_state.cell0[0], farm.well_state.cell0[1])


## The rig is never set down on a player, and on a farm built full all round it goes further off.
func test_the_moved_rig_finds_clear_ground() -> String:
	var farm: Node = _farm()
	var why: String = WellRig.problem(farm.well_state)
	_rig(farm)
	why += WellRig.problem(farm.well_state)
	RiverSave._move_well_rig(farm, LabDome.on_footprint)
	var first: Vector2i = _rig_cell(farm)
	var stand: Vector2 = WellRig.site_of(first)
	CoopWalkers.out["player_1"] = [stand.x, 0.0, stand.y, 0.0, 0.0]
	_rig(farm)
	if RiverSave._move_well_rig(farm, LabDome.on_footprint) != 1 or Terrain.cell_at(stand) in WellRig.pad_cells(_rig_cell(farm)):
		why += "The rig stands on a player at %s. " % stand
	CoopWalkers.out.erase("player_1")
	_rig(farm)
	var old: Vector2i = _rig_cell(farm)
	for dx: int in range(-12, 13):
		for dz: int in range(-12, 13):
			farm.stone_pieces[old + Vector2i(dx, dz)] = 1
	if RiverSave._move_well_rig(farm, LabDome.on_footprint) != 1 or WellRig.pad_cells(_rig_cell(farm)).any(LabDome.on_footprint):
		why += "With no room near, the rig stays in the dome. "
	elif farm.well_state.pipes != 1 or farm.well_state.depth != 2 or farm.well_state.stage != "drilling":
		why += "Its work is lost. "
	farm.free()
	return why


## The host puts an old farm right, and a guest who joins gets exactly that farm and changes nothing.
func test_a_guest_sees_what_the_host_put_right() -> String:
	var host: Node = _farm()
	_rig(host)
	host.structures[Terrain.cell_at(Vector2(19, 15))] = {"kind": "storage_crate", "rot": 0, "day_built": 1, "wear": 0}
	host.rover_transforms["player_1"] = Transform3D(Basis.IDENTITY, Vector3(20, 0.05, 14.4))
	var old: Dictionary = host.farm_to_dict()
	var why: String = host.farm_from_dict(old)
	var saved: Dictionary = host.farm_to_dict()
	var guest: Node = _farm()
	var held: bool = FarmCommands.guest
	FarmCommands.guest = true
	why += guest.farm_from_dict(saved)
	why += guest.farm_from_dict(guest.farm_to_dict())
	FarmCommands.guest = held
	if _rig_cell(host) == Terrain.cell_at(Vector2(25, 9)) or not host.structures.is_empty() or host.phone_log.count(LabDome.CLEARED) != 1:
		why += "The host did not put it right. "
	for field: String in ["rover_transforms", "structures", "well_state", "stone", "credits", "phone_log"]:
		if guest.get(field) != host.get(field):
			why += "The guest has another %s: %s, not %s. " % [field, guest.get(field), host.get(field)]
	guest.free()
	host.free()
	return why


## Asking for the ground with the first dome and then with this one builds the scene once, not twice.
func test_one_sweep_makes_both_grounds() -> String:
	var first: Dictionary = LayoutSweep.first_cells(77)
	LayoutSweep.fixed_cells(77)
	return "" if is_same(LayoutSweep.first_cells(77), first) else "The farm was swept twice."


## On farm 44 a boulder lies on the tree's new place, on farm 1341 a bigger one. Broken or not, the
## jars stand at the other tree there, where a player can walk up to them.
func test_no_boulder_lies_on_the_jar_tree() -> String:
	var farm: Node = _farm()
	var why: String = ""
	for world_seed: int in [44, 1341]:
		farm.world_seed = world_seed
		farm.boulder_hits.clear()
		var tree: Vector2 = GameState.Gnats.shelf(farm)
		for id: StringName in FarmBoulders.ROCKS:
			var at: Vector2 = FarmBoulders.position_of(id, world_seed)
			var half: Vector2 = FarmBoulders.half_size(id)
			if tree.distance_to(tree.clamp(at - half, at + half)) < GameState.Gnats.REACH:
				why += "%s lies on the tree on farm %d. " % [id, world_seed]
			farm.boulder_hits[id] = GameState.BOULDER_HITS
		if GameState.Gnats.shelf(farm) != tree:
			why += "The tree jumps on farm %d once the boulders are broken. " % world_seed
		if LabDome.CENTER.distance_to(tree) < LabDome.R + 1.0 or not Terrain.cell_at(tree) in LayoutSweep._reachable(LayoutSweep.fixed_cells(world_seed).duplicate()):
			why += "Nobody can walk up to %s on farm %d. " % [tree, world_seed]
	farm.world_seed = 1
	if GameState.Gnats.shelf(farm) != GameState.Gnats.TREE:
		why += "The tree moved on a farm with no boulder there."
	farm.free()
	return why


## The coffee truck's whole body, all the way round its line, and everybody's place at its stops.
func test_the_coffee_truck_drives_clear_of_it() -> String:
	var loop: PackedVector2Array = CoffeeTruck.loop_points()
	var porch: PackedVector2Array = LabDome.porch(0.0)
	for i: int in loop.size():
		var way: Vector2 = loop[i].direction_to(loop[(i + 1) % loop.size()])
		var body: PackedVector2Array = CoffeeTruck.box_corners(loop[i], atan2(way.x, way.y))
		for k: int in body.size():
			var end: Vector2 = body[(k + 1) % body.size()]
			var gap: float = LabDome.CENTER.distance_to(Geometry2D.get_closest_point_to_segment(LabDome.CENTER, body[k], end)) - LabDome.R
			for n: int in porch.size():
				var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(body[k], end, porch[n], porch[(n + 1) % porch.size()])
				gap = minf(gap, near[0].distance_to(near[1]))
			if gap < 3.0:
				return "At %s the truck is %.1f m from the wall." % [loop[i], gap]
	for stop: Dictionary in CoffeeTruck.stops():
		for at: Vector2 in [stop.at, stop.hatch, stop.post]:
			if at.is_finite() and LabDome.CENTER.distance_to(at) < LabDome.R + 15.0:
				return "People at %s stand by the dome." % stop.id
	return ""


## The bigger dome takes no ground that a find, a home, a stone or a small game was dealt to, so none had to move.
func test_nothing_was_dealt_to_its_ground() -> String:
	var held: int = GameState.world_seed
	var why: String = ""
	for world: int in [0, 31, 384]:
		GameState.world_seed = world
		var bare: Node = FirstDome.bare(world)
		var places: Array[Vector2] = []
		for stone: Variant in FarmBorders.open_ground(world).border_stones:
			places.append(stone.at if stone is Dictionary else Vector2(stone.x, stone.y))
		if places.is_empty():
			why = "Farm %d has no border stones to check." % world
		for day: int in 8:
			var layout: Dictionary = Forage.layout(world, day)
			for row: Dictionary in layout.finds:
				places.append(row.at)
			for i: int in EggRuns.COUNT:
				places.append(EggRuns.place(bare, i, day))
			for i: int in MugTrays.COUNT:
				places.append(MugTrays.place(bare, i, day))
			for i: int in PollenPuffs.COUNT:
				places.append(PollenPuffs.place(bare, i, day))
			for i: int in KnockStones.COUNT:
				places.append(KnockStones.place(bare, i, day))
			places.append_array(SurveyNails.spots(bare, day))
		for at: Vector2 in places:
			if at.is_finite() and FirstDome.at_the_dome(at, 0.1):
				why = "Something was dealt to %s on farm %d." % [at, world]
		bare.free()
	GameState.world_seed = held
	return why
