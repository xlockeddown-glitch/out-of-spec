extends "res://tests/coop_net.gd"
## The river pump station and plant pad on the west bank (slice 389):
## 3D site, models, flanges, gauges, digits, flow looks, wheel, E use, ground rules and old-save settling.
## The plant on the pad (slice 390) is covered by test_water_plant_site.gd.

const MODELS: Array[String] = [
	"river_pump_house", "river_pump_wheel", "river_pipe", "river_pipe_dive",
	"river_flow_meter", "river_weigh_tank", "river_outfall", "river_spout",
	"well_gauge", "river_pipe_tee", "river_plant_filter", "river_plant_panel", "river_plant_tank", "river_plant_drum",
]
const SEED: int = 389
const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")


func _has_fallback(node: Node) -> bool:
	return node.find_child("Fallback", true, false) != null


func _body_contains(body: StaticBody3D, at: Vector2) -> bool:
	var shape_node := body.get_child(0) as CollisionShape3D
	if shape_node == null or not shape_node.shape is BoxShape3D:
		return false
	var box := shape_node.shape as BoxShape3D
	var parent := body.get_parent() as Node3D
	var world_pos: Vector3 = (parent.transform if parent != null else Transform3D.IDENTITY) * body.transform * shape_node.position
	var half: Vector2 = Vector2(box.size.x, box.size.z) * 0.5
	# Check axis-aligned bounds in XZ (yaws are 0 or 180).
	return absf(at.x - world_pos.x) <= half.x and absf(at.y - world_pos.z) <= half.y


func test_models_exist_and_load_without_fallbacks() -> String:
	for file: String in MODELS:
		if not ResourceLoader.exists(CuteLook.model_path("res://assets/voxels/%s.glb" % file)):
			return "assets/voxels/%s.glb is missing." % file
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	for piece: String in ["PipeWestDive", "PumpHouse", "PumpWheel", "GaugeBefore", "GaugeAfter",
			"PipeMid", "PipeGapWestDive", "PipeGapEastDive", "FlowMeter", "PipeEast", "Spout", "WeighTank", "Outfall",
			"PlantFeedTee", "PlantFeedDive", "PlantFilter", "PlantPanel", "PlantCleanTank", "PlantWasteDrum"]:
		var node: Node = site.find_child(piece, true, false)
		if node == null or _has_fallback(node):
			problem = "%s failed to load its model." % piece
			break
	site.free()
	return problem


func test_flanges_meet_and_spout_over_tank() -> String:
	var pairs: Array[Array] = [
		["PipeWestDive -> PumpHouse", RiverPumpSite.DIVE_WEST_X + 0.5, RiverPumpSite.HOUSE_AT.x - 2.0],
		["PumpHouse -> PipeMid", RiverPumpSite.HOUSE_AT.x + 2.0, RiverPumpSite.PIPE_MID_X - 1.0],
		["PipeMid -> PipeGapWestDive", RiverPumpSite.PIPE_MID_X + 1.0, RiverPumpSite.DIVE_GAP_WEST_X - 0.5],
		["PipeGapEastDive -> FlowMeter", RiverPumpSite.DIVE_GAP_EAST_X + 0.5, RiverPumpSite.METER_X - 0.5],
		["FlowMeter -> PipeEast", RiverPumpSite.METER_X + 0.5, RiverPumpSite.PIPE_EAST_X - 1.0],
		["PipeEast -> Outfall", RiverPumpSite.PIPE_EAST_X + 1.0, RiverPumpSite.OUTFALL_X - 0.8],
	]
	for pair: Array in pairs:
		if absf(float(pair[1]) - float(pair[2])) > 0.05:
			return "Flange mismatch at %s: %.3f vs %.3f." % [pair[0], float(pair[1]), float(pair[2])]
	# Spout at (SPOUT_X, PIPE_Z) yaw 180 has mouth at local (0, 1.35, -2.40) -> world (SPOUT_X, PIPE_Z + 2.40).
	var mouth := Vector2(RiverPumpSite.SPOUT_X, RiverPumpSite.PIPE_Z + 2.40)
	if mouth.distance_to(RiverPumpSite.TANK_AT) > 0.05:
		return "Spout mouth %s is not over tank centre %s." % [mouth, RiverPumpSite.TANK_AT]
	return ""


func test_needles_digits_water_looks_wheel_and_empty_refresh() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	var needle_b := site.find_child("GaugeBefore", true, false).find_child("Needle", false, false) as Node3D
	var needle_a := site.find_child("GaugeAfter", true, false).find_child("Needle", false, false) as Node3D
	var digits := site.find_child("MeterDigits", true, false) as Label3D
	var dribble := site.find_child("StreamDribble", true, false) as Node3D
	var steady := site.find_child("StreamSteady", true, false) as Node3D
	var steam := site.find_child("ReliefSteam", true, false) as Node3D
	var wheel := site.find_child("PumpWheel", true, false) as Node3D

	site.refresh({})
	if absf(needle_b.rotation.z - WellSite.needle_roll(0.0)) > 1e-5 or absf(needle_a.rotation.z - WellSite.needle_roll(0.0)) > 1e-5:
		problem = "refresh({}) should set needles to 0."
	elif digits.text != "0.0":
		problem = "refresh({}) should show 0.0, got %s." % digits.text
	elif dribble.visible or steady.visible or steam.visible:
		problem = "refresh({}) should hide all flow looks."

	if problem == "":
		site.refresh({"on": true, "dial_before": 47.0, "dial_after": 125.0, "meter_lpm": 18.4, "flowing": "dribble"})
		if absf(needle_b.rotation.z - WellSite.needle_roll(47.0)) > 1e-5 or absf(needle_a.rotation.z - WellSite.needle_roll(125.0)) > 1e-5:
			problem = "Needles did not follow dial_before / dial_after."
		elif digits.text != SP811.number(18.4, 1):
			problem = "Digits should read %s, got %s." % [SP811.number(18.4, 1), digits.text]
		elif not dribble.visible or steady.visible or steam.visible:
			problem = "Dribble state should show only dribble."

	if problem == "":
		site.refresh({"on": true, "dial_before": 45.0, "dial_after": 145.0, "meter_lpm": 40.0, "flowing": "steady"})
		if dribble.visible or not steady.visible or steam.visible:
			problem = "Steady state should show only steady stream."

	if problem == "":
		site.refresh({"on": true, "dial_before": 40.0, "dial_after": 160.0, "meter_lpm": 50.0, "flowing": "relief"})
		if dribble.visible or not steady.visible or not steam.visible:
			problem = "Relief state should show steady stream and steam puff."

	if problem == "":
		var x_before: float = wheel.rotation.x
		site._process(0.1)
		if is_equal_approx(wheel.rotation.x, x_before):
			problem = "Wheel should spin while pump is on."
		site.refresh({"on": false, "flowing": "none"})
		var x_off: float = wheel.rotation.x
		site._process(0.1)
		if not is_equal_approx(wheel.rotation.x, x_off):
			problem = "Wheel should stay still while pump is off."

	site.free()
	return problem


func test_use_at_spots_between_and_away() -> String:
	var at_pump: Dictionary = RiverPumpSite.use_at(RiverPump.PUMP_AT)
	if at_pump.get("spot") != "pump" or at_pump.get("verb", "") == "":
		return "Expected pump use at PUMP_AT, got %s." % [at_pump]
	var at_meter: Dictionary = RiverPumpSite.use_at(RiverPump.METER_AT)
	if at_meter.get("spot") != "meter" or at_meter.get("verb", "") == "":
		return "Expected meter use at METER_AT, got %s." % [at_meter]
	var inside := Vector2(RiverPump.REACH_M - 0.2, 0.0)
	if RiverPumpSite.use_at(RiverPump.PUMP_AT + inside).get("spot") != "pump":
		return "Just inside its reach the pump should still answer."
	if RiverPumpSite.use_at(RiverPump.METER_AT - inside).get("spot") != "meter":
		return "Just inside its reach the meter should still answer."
	if not RiverPumpSite.use_at(RiverPump.PUMP_AT.lerp(RiverPump.METER_AT, 0.5)).is_empty():
		return "Halfway between them, out of reach of both, should return {}."
	if not RiverPumpSite.use_at(RiverPump.PUMP_AT + Vector2(0.0, RiverPump.REACH_M + 0.2)).is_empty():
		return "Outside REACH_M should return {}."
	return ""


func test_spots_and_gap_clear_of_colliders_and_landmarks() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var problem: String = ""
	for body: Node in site.find_children("*", "StaticBody3D", true, false):
		var sb := body as StaticBody3D
		if _body_contains(sb, RiverPump.PUMP_AT) or _body_contains(sb, RiverPump.METER_AT):
			problem = "Collider %s blocks PUMP_AT or METER_AT." % sb.get_parent().name
			break
		for gx: float in [-32.5, -31.5, -30.5]:
			if _body_contains(sb, Vector2(gx, RiverPumpSite.PIPE_Z)):
				problem = "Collider %s blocks the 3 m gap at x=%.1f." % [sb.get_parent().name, gx]
				break
	site.free()
	if problem != "":
		return problem

	# Check nothing of ours overlaps roads, river beyond intake, ClaimPatch, MaybeShed or FarmYard.
	for foot: Rect2 in RiverPumpSite.footprints():
		for other_list: Array in [ClaimPatch.landmark_footprints().values(), MaybeShed.landmark_footprints().values(), FarmYard.landmark_footprints().values()]:
			for other: Rect2 in other_list:
				if foot.intersects(other):
					return "Pump footprint %s intersects %s." % [foot, other]
		var first: Vector2i = Terrain.cell_at(foot.position)
		var last: Vector2i = Terrain.cell_at(foot.end - Vector2.ONE * 0.01)
		for x: int in range(first.x, last.x + 1):
			for z: int in range(first.y, last.y + 1):
				var cell := Vector2i(x, z)
				if BiomeData.is_road_cell(cell):
					return "Pump footprint hits road cell %s." % cell
				if x * Terrain.CELL_M >= -40 and WestRiver.is_near(cell):
					return "Pump footprint hits river cell %s beyond intake." % cell
	return ""


func test_dig_build_and_stone_refused_on_both_pads_and_allowed_outside() -> String:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var problem: String = ""
	for spot: Vector2 in [Vector2(-38.0, 12.0), Vector2(-26.4, 14.4), Vector2(-27.0, 8.0)]:
		var cell: Vector2i = Terrain.cell_at(spot)
		var at := Vector3i(cell.x, 0, cell.y)
		if not RiverPumpSite.on_footprint(cell) or farm.dig_problem(cell) != RiverPumpSite.DIG_REFUSAL:
			problem = "Digging at %s should be refused: %s." % [spot, farm.dig_problem(cell)]
			break
		# The level farm ground can't be dug anywhere, and says so first.
		var refusal: String = Terrain.dig_problem(cell, {}, farm.world_seed, {})
		if refusal == "" or (Terrain.can_dig(cell) and refusal != RiverPumpSite.DIG_REFUSAL):
			problem = "Terrain.dig_problem should refuse %s, got '%s'." % [spot, refusal]
			break
		for answer: String in [farm.place_stone(at, StonePieces.PAD), farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if answer != RiverPumpSite.DIG_REFUSAL:
				problem = "Building/stone at %s returned %s." % [spot, answer]
				break
		if problem != "":
			break
	if problem == "":
		var outside: Vector2i = Terrain.cell_at(Vector2(-26.0, 20.0))
		if RiverPumpSite.on_footprint(outside):
			problem = "Ground south of station should be outside footprint."
		elif farm.dig_problem(outside) == RiverPumpSite.DIG_REFUSAL:
			problem = "Ground outside footprint should not get pump refusal."
	farm.free()
	return problem


func test_no_scatter_bush_or_pocket_on_pads_over_seeds() -> String:
	for world_seed: int in range(1, 21):
		for prop: Dictionary in SurfaceScatter.props(world_seed):
			if RiverPumpSite.covers(prop["at"]):
				return "Seed %d scatters %s on pump/pad at %s." % [world_seed, prop["kind"], prop["at"]]
		for prop: Dictionary in BigScatter.props(world_seed):
			var size: Vector3 = prop["size"]
			var prop_rect := LandmarkDressing.footprint(prop["at"], Vector2(size.x, size.z) * 0.5)
			for foot: Rect2 in RiverPumpSite.footprints():
				if foot.intersects(prop_rect):
					return "Seed %d puts big %s on pump/pad at %s." % [world_seed, prop["kind"], prop["at"]]
		for plant: HillDressing.Placed in HillDressing.plants(world_seed):
			if RiverPumpSite.covers(Vector2(plant.at.x, plant.at.z), plant.half_m()):
				return "Seed %d puts plant on pump/pad at %s." % [world_seed, plant.at]
		for cell: Vector2i in OrePocket.cells(world_seed):
			if RiverPumpSite.on_footprint(cell):
				return "Seed %d puts ore pocket on pump/pad at %s." % [world_seed, cell]
	OrePocket.reset()
	return ""


func test_farm_boulders_leave_room_round_the_pump() -> String:
	for world_seed: int in range(0, 201):
		var laid: Dictionary[StringName, Vector2] = FarmBoulders.layout(world_seed)
		for id: StringName in laid:
			var half: Vector2 = FarmBoulders.half_size(id) + Vector2.ONE * 2.5
			for foot: Rect2 in RiverPumpSite.footprints():
				if Rect2(laid[id] - half, half * 2.0).intersects(foot):
					return "Seed %d puts %s at %s, too near the pump or plant pad." % [world_seed, id, laid[id]]
			for other: StringName in laid:
				if other != id and laid[id].distance_to(laid[other]) < FarmBoulders.APART_M:
					return "Seed %d puts %s at %s, too near %s." % [world_seed, id, laid[id], other]
	# A boulder that never stood there keeps its old place: seed 1's other three.
	if FarmBoulders.position_of(&"RockB", 1) != Vector2(-7, 29) or FarmBoulders.position_of(&"RockC", 1) != Vector2(27, 3) \
			or FarmBoulders.position_of(&"RockD", 1) != Vector2(5, -16):
		return "Only the boulder on the pump's ground should move on seed 1: %s." % [FarmBoulders.layout(1)]
	return ""


## Boulders were moved off the pump's ground, so in an old save one may now stand on a fence.
func test_a_moved_boulder_takes_up_what_it_lands_on_once() -> String:
	var saved_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(1)
	var under: Vector2i = Terrain.cell_at(FarmBoulders.position_of(&"RockA", 1))
	var fence := {"kind": "fence", "rot": 0, "wear": 0}
	gs.structures[under] = fence.duplicate()
	gs.stone = 0
	RiverSave.settle(gs)
	var problem: String = ""
	if gs.structures.has(under) or gs.stone != int(Structures.cost_of("fence").get("stone", 0)):
		problem = "An old save's fence under a moved boulder should go back to stock."
	RiverPump.wake(gs)
	gs.structures[under] = fence.duplicate()
	RiverSave.settle(gs)
	if problem == "" and not gs.structures.has(under):
		problem = "Once the pump is there, a load should leave the ground by the boulders alone."
	gs.free()
	FarmCommands.guest = saved_guest
	return problem


func test_old_save_settling_on_pump_and_plant_pad() -> String:
	var saved_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	(Engine.get_main_loop() as SceneTree).root.add_child(gs)

	var hole_cell: Vector2i = Terrain.cell_at(Vector2(-27.0, 8.0))  # inside PLANT_PAD
	var fence_cell: Vector2i = Terrain.cell_at(Vector2(-35.0, 12.0))  # inside STATION
	var stone_cell: Vector2i = Terrain.cell_at(Vector2(-25.0, 7.0))  # inside PLANT_PAD
	var pocket_cell: Vector2i = Terrain.cell_at(Vector2(-38.0, 13.0))  # inside STATION
	gs.dug[hole_cell] = 2
	gs.structures[fence_cell] = {"kind": "fence", "rot": 0, "wear": 0}
	gs.stone_pieces[stone_cell] = StonePieces.WALL
	gs.new_pockets.append(pocket_cell)
	gs.stone = 5
	gs.credits = 50
	var rover_at := Vector2(-28.0, 8.0)
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, Vector3(rover_at.x, 0.0, rover_at.y))

	var phone_before: int = gs.phone_count
	var moved: int = RiverSave.settle(gs)
	var problem: String = ""
	var expected_stone: int = 5 + int(Structures.cost_of("fence").get("stone", 0)) + StonePieces.cost(StonePieces.WALL)
	if moved < 5:
		problem = "Expected at least 5 settled items, got %d." % moved
	elif gs.dug.has(hole_cell):
		problem = "Hole on PLANT_PAD should be filled."
	elif gs.structures.has(fence_cell) or gs.stone_pieces.has(stone_cell):
		problem = "Structure and stone should be taken up."
	elif gs.stone != expected_stone:
		problem = "Expected %d stone after refund, got %d." % [expected_stone, gs.stone]
	elif gs.new_pockets[0] == pocket_cell or RiverPumpSite.on_footprint(gs.new_pockets[0]):
		problem = "Ore pocket should move clear of pump/pad."
	else:
		var r_pos: Vector3 = gs.rover_transforms[gs.ROVER].origin
		if RiverPumpSite.covers(Vector2(r_pos.x, r_pos.z), Terrain.ROVER_REACH_M):
			problem = "Rover should be moved clear of pump/pad."
		elif gs.phone_count != phone_before + 1:
			problem = "Expected 1 phone message, got %d." % (gs.phone_count - phone_before)

	if problem == "":
		var snapshot: String = JSON.stringify(gs.farm_to_dict())
		if RiverSave.settle(gs) != 0 or JSON.stringify(gs.farm_to_dict()) != snapshot:
			problem = "Second settle should change nothing."
		elif gs.phone_count != phone_before + 1:
			problem = "Second settle should not post another phone message."
	if problem == "":
		# The pump is there now: a rover driven up beside it stays where it was parked.
		RiverPump.wake(gs)
		var parked := Transform3D(Basis.IDENTITY, Vector3(-31.5, 0.0, 14.0))
		gs.rover_transforms[gs.ROVER] = parked
		if RiverSave.settle(gs) != 0 or gs.rover_transforms[gs.ROVER] != parked:
			problem = "A rover parked by the working pump should stay put on a load."
		elif gs.phone_count != phone_before + 1:
			problem = "Parking by the pump should not bring a phone message."

	gs.free()
	FarmCommands.guest = saved_guest
	return problem


func test_every_collider_stands_on_the_kept_ground() -> String:
	var site: RiverPumpSite = RiverPumpSite.build()
	var outside: Array[String] = []
	var count: int = 0
	for body: Node in site.find_children("*", "StaticBody3D", true, false):
		var shape_node := body.get_child(0) as CollisionShape3D
		var box := shape_node.shape as BoxShape3D
		var at: Vector3 = (body.get_parent() as Node3D).transform * (body as Node3D).transform * shape_node.position
		var foot := Rect2(at.x - box.size.x * 0.5, at.z - box.size.z * 0.5, box.size.x, box.size.z)
		count += 1
		# A hair of slack: positions are 32-bit.
		if not RiverPumpSite.STATION.grow(0.001).encloses(foot) and not RiverPumpSite.PLANT_PAD.grow(0.001).encloses(foot):
			outside.append("%s %s" % [body.get_parent().name, foot])
	site.free()
	if count < 8:
		return "Expected at least eight colliders, found %d." % count
	return "" if outside.is_empty() else "Outside the station's kept ground: %s" % [outside]


## A whole save from before the pump, loaded with the site up: what the moved boulder landed on
## goes back to stock before the pump wakes, a rover parked there is pushed out, and it all
## happens once.
func test_an_old_save_loads_clear_of_the_moved_boulder() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
		var tree := Engine.get_main_loop() as SceneTree
		var site: RiverPumpSite = RiverPumpSite.build()
		tree.root.add_child(site)
		var rock: Vector2 = FarmBoulders.position_of(&"RockA", 1)
		var under: Vector2i = Terrain.cell_at(rock)
		var old: Dictionary = saved.duplicate(true)
		old.erase("river_state")
		old.erase("river_secret")
		old.world_seed = 1
		old.structures = {under: {"kind": "fence", "rot": 0, "wear": 0}}
		old.stone_pieces = {}
		old.dug = {}
		old.stone = 0
		old.rover_transforms = (old.rover_transforms as Dictionary).merged({GameState.ROVER: Transform3D(Basis.IDENTITY, Vector3(rock.x, 0.0, rock.y))}, true)
		var problem: String = GameState.farm_from_dict(old)
		if problem == "":
			problem = _clear_of_boulder(rock, under)
		if problem == "" and GameState.river_state.is_empty():
			problem = "The site should have woken the pump."
		if problem == "":
			# The pump is in the save now. A fence put there since is the player's own business.
			var again: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
			again.structures = {under: {"kind": "fence", "rot": 0, "wear": 0}}
			problem = GameState.farm_from_dict(again)
			if problem == "" and not GameState.structures.has(under):
				problem = "A second load should not clear the ground again."
		site.free()
		var restored: String = GameState.farm_from_dict(saved)
		return problem if problem != "" else restored)


func _clear_of_boulder(rock: Vector2, under: Vector2i) -> String:
	if GameState.structures.has(under) or GameState.stone != int(Structures.cost_of("fence").get("stone", 0)):
		return "The fence under the moved boulder should be back in stock: %d stone." % GameState.stone
	var pose: Vector3 = (GameState.rover_transforms[GameState.ROVER] as Transform3D).origin
	var gap: Vector2 = (Vector2(pose.x, pose.z) - rock).abs()
	var half: Vector2 = FarmBoulders.half_size(&"RockA")
	if gap.x < half.x and gap.y < half.y:
		return "The rover is still under the moved boulder, %s from its middle." % gap
	if RiverPumpSite.on_footprint(Terrain.cell_at(Vector2(pose.x, pose.z))):
		return "The rover was pushed onto the pump's ground."
	return ""
