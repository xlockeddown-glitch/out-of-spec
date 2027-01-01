extends RefCounted

const Fence := preload("res://scripts/world/field_fence.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const SyncTests := preload("res://tests/test_farm_sync.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const OUT := Vector3i(4, 0, 1)
const REED: String = "biscuit_reed"


func test_yard_and_bed() -> String:
	if GameState.PLOT != Rect2i(-6, -6, 12, 12) or BiomeData.PLOT_HALF_M != 12.0:
		return "The reserved yard moved."
	if GameState.FIELD != Rect2i(-4, -4, 8, 8) or not GameState.PLOT.encloses(GameState.FIELD):
		return "The bed needs 64 cells inside the yard."
	var shader: String = FileAccess.get_file_as_string("res://assets/shaders/ground.gdshader")
	if not shader.contains("const float FIELD_M = %.1f;" % (GameState.FIELD.end.x * Terrain.CELL_M)):
		return "The land and the field disagree."
	if GameState.dig_problem(Vector2i(5, 1)) == "" or Structures.site_problem(Vector2i(5, 1), 357) != "The plot stays clear.":
		return "The lane was opened to digging or building."
	return ""


func test_planting_limits_and_guest() -> String:
	var commands: Node = preload("res://tests/test_farm_commands.gd").new()._make()
	var farm: Farm = commands.state
	var problem: String = _limits(farm, commands)
	farm.free()
	commands.free()
	return problem


func _limits(farm: Farm, commands: Node) -> String:
	farm.credits = 5000
	for x: int in range(-6, 6):
		for z: int in range(-6, 6):
			var cell := Vector3i(x, 0, z)
			var inside: bool = x >= -4 and x < 4 and z >= -4 and z < 4
			if farm.till(cell) != inside:
				return "Till at %s" % cell
			if inside:
				if farm.field_problem(cell) != "" or farm.plant_crop(cell, REED) != "":
					return "Plant at %s" % cell
			elif farm.plant_crop(cell, REED) != "You can't plant in the lane. The field is just inside the fence.":
				return "Missing lane message at %s" % cell
	if farm.untilled_cells() != 0 or farm.plantings.size() != 64:
		return "Field count."
	farm.tilled_cells[OUT] = true
	farm.elevator_state["seeds"] = 1
	var resting: String = "You can't plant here any more. The field is inside the fence now."
	for money: int in [100, 0]:
		farm.credits = money
		var before: Dictionary = farm.action_counts.duplicate(true)
		var lines: Array = farm.phone_log.duplicate()
		for seed_id: String in [REED, ElevatorLasts.CROP]:
			if farm.plant_crop(OUT, seed_id) != resting or commands.execute("player_2", &"plant_crop", [OUT, seed_id, 0, farm.seed_cost(seed_id)]) != resting:
				return "A resting spot accepted a seed or gave the wrong words."
		if farm.credits != money or farm.elevator_state.seeds != 1 or before != farm.action_counts or farm.plantings.has(OUT) or lines != farm.phone_log:
			return "A refusal spent money, seed or advance, or paid XP."
	return ""


func test_old_save_and_late_join() -> String:
	return SyncTests.new()._as_guest(func(host: Farm, guest: Farm, _bytes: PackedByteArray) -> String:
		FarmCommands.guest = false
		host.plantings.clear()
		host.tilled_cells.clear()
		host.get_sensor(host.SOIL_PROBE_ID).error = 0.0
		host.get_sensor(host.SOIL_PROBE_ID).cal_due_day = 100
		host.till(Vector3i.ZERO)
		host.plant_crop(Vector3i.ZERO, REED, 0)
		for x: int in range(-6, 6):
			for z: int in range(-6, 6):
				var cell := Vector3i(x, 0, z)
				host.tilled_cells[cell] = true
				host.plantings[cell] = host.plantings[Vector3i.ZERO].duplicate()
		var ripe := Vector3i(-6, 0, -6)
		host.plantings[ripe].days_grown = 3
		host.plantings[ripe].out_of_band_days = 1
		var buildings := preload("res://tests/test_structures.gd").new()
		if buildings._scan() != "":
			return "No site for the old farm's lamp."
		var site: Vector3i = buildings._at(buildings._room_cell())
		buildings._level(host, 90)
		host.stone = 50
		if host.place_structure(site, "light_post", 1) != "":
			return "Could not place the lamp."
		host.cistern_liters = 500.0
		host._draw_cistern(1.0 / 24.0)
		if not is_equal_approx(host.cistern_liters, 500.0 - 143 * Farm.CISTERN_DRAW_L_PER_PLOT_HOUR):
			return "Outer rows missed a drink."
		GameClock.elapsed_days += 1.0
		host._grow_crops()
		var book: Dictionary = host.farm_to_dict()
		host.plantings.clear()
		var why: String = host.farm_from_dict(book)
		if why != "" or host.plantings.size() != 144 or host.plantings[OUT].days_grown != 1:
			return "Old crops lost at load: " + why
		var kept: Dictionary = host.structures.get(Vector2i(site.x, site.z), {})
		if kept.get("kind") != "light_post" or kept.get("rot") != 1 or host.read_probe() != "":
			return "Loading moved the lamp or stopped the probe."
		if not is_equal_approx(host.adjust_setpoint(OUT, 1), 0.41) or host.soil_probe_reading(OUT) != 41.0:
			return "The outside set point is stuck."
		var bytes: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		why = FarmSync.join(bytes, guest)
		FarmCommands.guest = false
		if why != "" or guest.plantings != host.plantings:
			return "Guest missed the old field: " + why
		for day: int in 2:
			GameClock.elapsed_days += 1.0
			host._grow_crops()
		if not host.is_crop_ready(OUT) or host.harvest_crop(ripe).get("in_spec", true):
			return "Old crops lost growth or grade."
		var xp: int = host.action_xp("harvest_in_spec")
		var inside: Dictionary = host.harvest_crop(Vector3i.ZERO)
		var gained: int = host.action_xp("harvest_in_spec") - xp
		var outside: Dictionary = host.harvest_crop(OUT)
		if inside != outside or gained <= 0 or host.action_xp("harvest_in_spec") != xp + gained * 2 or host.crop_sale_price(outside) != 24:
			return "The same harvest gave different pay or XP."
		if host.till(OUT) or host.plant_crop(OUT) != Farm.RESTING_SOIL or not host.tilled_cells.has(OUT) or not WhatNow._can_plant(host):
			return "A harvested lane or a free inner cell was counted wrong."
		bytes = FarmSync.capture(host)
		FarmCommands.guest = true
		why = FarmSync.update(bytes, guest)
		return "" if why == "" and guest.plantings == host.plantings and guest.tilled_cells == host.tilled_cells else "Harvest update: " + why)


func test_plant_turns_only_a_full_bed() -> String:
	var farm: Farm = SyncTests.new()._make_state()
	var last := Vector3i(3, 0, 3)
	for x: int in range(-4, 4):
		for z: int in range(-4, 4):
			farm.tilled_cells[Vector3i(x, 0, z)] = true
	farm.tilled_cells.erase(last)
	farm.plant_crop(Vector3i.ZERO, REED, 0, "player_2")
	var before: int = farm.action_count("till", "player_2")
	farm.till(last)
	farm.plant_crop(last, REED, 0, "player_2")
	var valid: bool = before == 0 and farm.action_count("till", "player_2") == 1 and farm.action_count("till", HOST) == 1 and farm.action_xp("till", "player_2") == 0
	farm.free()
	return "" if valid else "Planting should turn only a full bed, once, for the planter, without till XP."


func test_world_against_the_unfenced_farm() -> String:
	var signatures: Dictionary = {357: 2435313417, 774: 174521155, 424242: 1025878378}
	for seed_value: int in signatures:
		var lamps: Array = []
		for id: StringName in RoadLamps.lamp_ids():
			lamps.append(RoadLamps.spots(id))
		if SurfaceScatter.signature(SurfaceScatter.props(seed_value)) != signatures[seed_value] or hash(EnvScatter.fixed_props(seed_value)) != 551877854:
			return "Scatter moved on %d." % seed_value
		if hash(BiomeData.road_lines()) != 2267128600 or hash(lamps) != 3105408324:
			return "Roads or lamps moved on %d." % seed_value
	return ""


func test_crop_quests_for_one_and_four() -> String:
	var day: float = GameClock.elapsed_days
	var problem: String = ""
	for count: int in [1, 4]:
		var crew: Array[String] = [HOST, "player_2", "player_3", "player_4"]
		crew.resize(count)
		for full: bool in [false, true]:
			var farm: Farm = SyncTests.new()._make_state()
			GameClock.elapsed_days = 0.0
			farm.get_sensor(Farm.SOIL_PROBE_ID).error = 0.0
			if full:
				for x: int in range(-6, 6):
					for z: int in range(-6, 6):
						farm.tilled_cells[Vector3i(x, 0, z)] = true
			problem = _quests(farm, crew, full)
			farm.free()
			if problem != "":
				GameClock.elapsed_days = day
				return "%s (%d players, full %s)" % [problem, count, full]
	GameClock.elapsed_days = day
	return ""


func _quests(farm: Farm, crew: Array[String], full: bool) -> String:
	var reached: Array[String] = []
	for quest: Dictionary in QuestEngine.quests():
		for step: Dictionary in quest.steps:
			var action: String = step.get("counter", "")
			if action not in ["plant_crop", "till", "harvest_in_spec", "crops_sold_in_spec"]:
				continue
			reached.append(quest.id)
			var own: bool = quest.scope == QuestEngine.SCOPE_PLAYER
			for who: String in crew if own else [HOST]:
				var owner: String = who if own else ""
				var entry: Dictionary = QuestEngine._accepted(farm, quest, crew, owner)
				var state: Dictionary = {quest.id: entry}
				# Begin at the crop step, after any unrelated lab work.
				for earlier: Dictionary in quest.steps:
					if earlier.id == step.id:
						break
					entry.steps_done.append(earlier.id)
				if action == "till":
					var rows: Array = QuestLog.build([quest], state, state, {"soil_left": farm.untilled_cells()}).open
					if rows.is_empty() or rows[0].step.contains("No new soil left: planting counts.") != full:
						return "Missing soil hint for " + quest.id
				for i: int in QuestEngine.step_need(step):
					var cell := Vector3i(i - 4, 0, 0)
					if not full and action == "till":
						cell = _fresh(farm)
					if not farm.tilled_cells.has(cell) and not farm.till(cell, who):
						return "No soil for " + quest.id
					var seed_id: String = step.get("where", {}).get("crop_id", REED)
					if farm.plant_crop(cell, seed_id, 0, who) != "":
						return "No seed for " + quest.id
					farm.plantings[cell].days_grown = 10
					farm.harvest_crop(cell, who)
					farm.sell_harvest_to_lin(who)
				if quest.id == "masa_public_lease":
					farm.read_probe(who)
				QuestEngine._update_one(farm, quest, state, crew, false, owner)
				if entry.done < 0:
					return "Stuck on %s for %s" % [quest.id, who]
	for id: String in ["masa_public_lease", "lin_turn_the_bed", "daily_orin_row", "first_water", "lin_seed_rows", "lin_mood_request", "daily_lin_reeds", "thirsty_probe"]:
		if id not in reached:
			return "Missing step for " + id
	return ""


func _fresh(farm: Farm) -> Vector3i:
	for x: int in range(-4, 4):
		for z: int in range(-4, 4):
			if not farm.tilled_cells.has(Vector3i(x, 0, z)):
				return Vector3i(x, 0, z)
	return Vector3i.MAX


func test_gates_lane_and_old_row() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var farm: Node = await world._open_farm()
	# move_and_slide uses the engine's frame duration, even when we step the driver by hand.
	await world._tree().physics_frame
	var problem: String = _crossings(farm, farm._rover)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func _crossings(farm: Node, rover: RoverController) -> String:
	var fence: Fence = rover.get_parent().get_node("FieldFence")
	if not fence.find_children("*", "CollisionObject3D", true, false).is_empty() or fence.get_child_count() != 4:
		return "Fence takes a hit or is not batched."
	var equipment: Dictionary = {
		"SoilProbeModel": Vector2(-7.8, 12.5), "IrrigationJunctionModel": Vector2(-9, 13.2),
		"WaterCisternModel": Vector2(-11.6, 13.2), "HarvestCrateModel": Vector2(3, 13),
		"ShippingPalletModel": Vector2(1, 13.3), "BramFuelStand": Vector2(19.7, -5.1),
		"AirDryerModel": Vector2(14.5, -5.1), "SortingSkipModel": Vector2(-14, 1),
	}
	for id: String in equipment:
		var item: Node3D = rover.get_parent().get_node(id)
		if not Vector2(item.position.x, item.position.z).is_equal_approx(equipment[id]):
			return id + " moved."
		if id.ends_with("Model") and item.get_node("Inspect").collision_layer != 8:
			return id + " cannot be inspected."
	var gates: Array[Vector2] = [Vector2(-9, -2.5), Vector2(5, 9), Vector2(9, -5), Vector2(5, -9)]
	if gates != FieldSoil.GATES:
		return "Gate positions changed."
	if fence._leaves.instance_count + fence._leaves_left.instance_count != 4 or absf(fence._bays.mesh.get_aabb().size.x - Fence.BAY_M) > 0.001:
		return "Wrong gate count or bay length."
	var built: String = _posts_and_leaves(fence)
	if built != "":
		return built
	var reduced: bool = GameSettings.reduced_effects()
	var swung: String = _gate_in_the_rails(fence, rover)
	GameSettings.set_reduced_effects(reduced)
	if swung != "":
		return swung
	for gate: Vector2 in gates:
		var normal: Vector2 = Vector2(signf(gate.x), 0) if absf(gate.x) == 9 else Vector2(0, signf(gate.y))
		for piece: Fence.Piece in fence.pieces:
			if piece.near(gate, 2.69):
				return "Gate too narrow at %s" % gate
		for way: int in [-1, 1]:
			if not _drive(rover, gate - normal * 2 * way, gate + normal * 2 * way):
				return "Could not cross %s heading %d." % [gate, way]
	var turn := Vector2(-10.5, -10.5)
	for i: int in 4:
		if not _drive(rover, turn, turn.orthogonal()):
			return "Blocked lane from %s" % turn
		turn = turn.orthogonal()
	if not _drive(rover, Vector2(7, 3), Vector2(11, 3)):
		return "A rail stopped the tractor."
	rover.position = Vector3.ZERO
	GameState.till(Vector3i.ZERO)
	GameState.plant_crop(Vector3i.ZERO, REED)
	GameState.tilled_cells[OUT] = true
	GameState.plantings[OUT] = GameState.plantings[Vector3i.ZERO].duplicate()
	GameState.plantings[OUT].days_grown = 3
	GameState.tilled_cells[OUT + Vector3i.BACK] = true
	GameState.plantings[OUT + Vector3i.BACK] = GameState.plantings[OUT].duplicate()
	GameState.crops_changed.emit()
	if FarmTools.problem(FarmTools.Tool.SEEDS, OUT, true, "") != Farm.RESTING_SOIL:
		return "Seeds missed the resting spot."
	var grid: FarmGrid = rover.soil_grid
	if not grid.takes_work(OUT) or not grid._crop_models[OUT] is MeshInstance3D:
		return "The old crop lost its mound or harvest."
	if (grid._crop_models[OUT] as MeshInstance3D).mesh != (grid._crop_models[OUT + Vector3i.BACK] as MeshInstance3D).mesh:
		return "Each old crop built its own mound."
	GameState.harvest_crop(OUT + Vector3i.BACK)
	var seen: int = 0
	for piece: Fence.Piece in fence.pieces:
		if piece.near(Vector2(9, 3), 0.01):
			seen += 1
			if not piece.occupied or piece.down != 1.0:
				return "Wood in the old row."
	GameState.harvest_crop(OUT)
	fence._process(1.0)
	if FarmTools.problem(FarmTools.Tool.SEEDS, OUT, true, "") != Farm.RESTING_SOIL:
		return "Seeds offered the old row again."
	if seen == 0 or grid.takes_work(OUT) or grid._crop_models.has(OUT) or GroundSounds.surface(Vector3(9, 0, 3), grid, "") == &"soil":
		return "A harvested mound still shows or sounds like soil."
	for piece: Fence.Piece in fence.pieces:
		if piece.near(Vector2(9, 3), 0.01) and (piece.occupied or piece.down != 0.0):
			return "The rail did not come back."
	var yields: String = _rails_for_animals(farm, fence)
	if yields != "":
		return yields
	return _walk(farm, rover.get_parent())


func _posts_and_leaves(fence: Fence) -> String:
	for corner: Vector2 in [Vector2(-9, -9), Vector2(9, -9), Vector2(9, 9), Vector2(-9, 9)]:
		var posts: int = 0
		for piece: Fence.Piece in fence.pieces:
			if piece.batch == fence._posts and Vector2(piece.pose.origin.x, piece.pose.origin.z).distance_to(corner) < 0.5:
				posts += 1
		if posts != 1:
			return "%d posts on the corner %s." % [posts, corner]
	var sides: Array[Vector2] = []
	for piece: Fence.Piece in fence.pieces:
		if piece.batch != fence._leaves and piece.batch != fence._leaves_left:
			continue
		var side := Vector2.ZERO
		side[piece.a.abs().max_axis_index()] = signf(piece.a[piece.a.abs().max_axis_index()])
		sides.append(side)
		# The bars hang outside the rails, and the lantern stands on its post, so the leaf reaches little further.
		var box: AABB = piece.pose * piece.batch.mesh.get_aabb()
		var out := Vector3(side.x, 0.0, side.y)
		var reach: float = maxf(box.position.dot(out), box.end.dot(out))
		if Vector3(piece.pose.origin).dot(out) < 9.2 or reach > 9.45:
			return "The leaf on side %s doesn't fold outward: its middle is at %s, it reaches %.2f." % [side, piece.pose.origin, reach]
	sides.sort()
	if sides != ([Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT] as Array[Vector2]):
		return "The leaves hang on %s." % [sides]
	return ""


## Moves `body` in even steps at `mps`, as the farm would, and calls `each` after every frame.
func _go(fence: Fence, body: Node3D, from: Vector2, to: Vector2, mps: float, each: Callable = Callable()) -> void:
	var steps: int = maxi(1, ceili(from.distance_to(to) / mps * 60.0))
	for i: int in steps + 1:
		var at: Vector2 = from.lerp(to, float(i) / steps)
		body.global_position = Vector3(at.x, body.global_position.y, at.y)
		if from != to:
			body.global_basis = Basis.looking_at(Vector3(to.x - from.x, 0, to.y - from.y))
		fence._process(1.0 / 60.0)
		if each.is_valid():
			each.call(at)


func _wait(fence: Fence, seconds: float) -> void:
	for i: int in ceili(seconds * 60.0):
		fence._process(1.0 / 60.0)


func _open_bays(fence: Fence) -> int:
	var open: int = 0
	for run: Fence.Run in fence.runs:
		for door: Fence.Door in run.doors:
			open += door.last - door.first + 1
	return open


## Slice 1237: beside the fence nothing moves. Only the piece somebody goes through opens, and it closes behind them.
func _gate_in_the_rails(fence: Fence, rover: RoverController) -> String:
	GameSettings.set_reduced_effects(false)
	rover.position = Vector3.ZERO
	var body := Node3D.new()
	fence.get_parent().add_child(body)
	fence.pets["test"] = body
	var found: Array[String] = [""]
	var still := func(_at: Vector2) -> void:
		if _open_bays(fence) > 0:
			found[0] = "The fence opened for somebody who only walks beside it."
	# Along the rails on both sides, near enough to touch them, and standing there.
	for x: float in [-8.6, -9.45]:
		_go(fence, body, Vector2(x, 1.0), Vector2(x, 7.0), 3.0, still)
		_go(fence, body, Vector2(x, 7.0), Vector2(x, 7.0), 3.0, still)
	# Walking up to it and stopping: it may start to open, but it doesn't stay open.
	_go(fence, body, Vector2(-6, 4), Vector2(-8.5, 4), 3.0)
	_wait(fence, 1.5)
	if found[0] == "" and _open_bays(fence) > 0:
		found[0] = "The fence stays open for somebody who stands beside it."
	# Through the middle of a piece, both ways.
	var bay: Fence.Piece
	for run: Fence.Run in fence.runs:
		for piece: Fence.Piece in run.bays:
			if piece.near(Vector2(-9, 4), 0.01):
				bay = piece
	var z: float = (bay.a.y + bay.b.y) * 0.5
	for way: int in [1, -1]:
		var most: Array[int] = [0]
		var at_rails: Array[float] = [-1.0]
		_go(fence, body, Vector2(-9 + 3 * way, z), Vector2(-9 - 3 * way, z), 3.0, func(at: Vector2) -> void:
			most[0] = maxi(most[0], _open_bays(fence))
			if at_rails[0] < 0.0 and (at.x + 9.0) * way <= 0.3:
				at_rails[0] = fence.open_at(Vector2(-9, z))
				# The far end of the piece has swung to the side they walk to.
				var tip: Transform3D = bay.shown
				if (tip.origin.x + 9.0) * way > -0.6:
					found[0] = "The piece doesn't swing ahead of them: its middle is at %s." % tip.origin)
		if found[0] == "" and (most[0] != 1 or at_rails[0] < 0.9):
			found[0] = "Going through opened %d pieces, %.2f open on arrival." % [most[0], at_rails[0]]
		_wait(fence, 1.0)
		if found[0] == "" and (_open_bays(fence) > 0 or bay.shown.origin.distance_to(bay.pose.origin) > 0.001):
			found[0] = "The piece didn't close behind them."
	# Somebody who stops just inside doesn't keep it open.
	_go(fence, body, Vector2(-11, z), Vector2(-7.6, z), 3.0)
	_wait(fence, 0.2)
	if found[0] == "" and fence.open_at(Vector2(-9, z)) != 1.0:
		found[0] = "The piece swings back into somebody who is still in its way."
	_wait(fence, 2.0)
	if found[0] == "" and _open_bays(fence) > 0:
		found[0] = "The piece stays open for somebody who stopped inside."
	# At a post two pieces part like a double gate, and the post goes with one of them.
	var most_two: Array[int] = [0]
	_go(fence, body, Vector2(-6, bay.a.y), Vector2(-12, bay.a.y), 3.0, func(_at: Vector2) -> void: most_two[0] = maxi(most_two[0], _open_bays(fence)))
	_wait(fence, 1.0)
	if found[0] == "" and (most_two[0] != 2 or _open_bays(fence) > 0):
		found[0] = "At a post %d pieces opened." % most_two[0]
	# The tractor at road speed has room in time.
	fence.pets.erase("test")
	var road: Array[float] = [-1.0]
	_go(fence, rover, Vector2(-4, z), Vector2(-14, z), 8.0, func(at: Vector2) -> void:
		if road[0] < 0.0 and at.x <= -7.8:
			road[0] = fence.open_at(Vector2(-9, z)))
	if found[0] == "" and road[0] < 0.9:
		found[0] = "The tractor meets rails that are %.2f open." % road[0]
	_wait(fence, 1.0)
	# With fewer effects it opens and closes at once.
	GameSettings.set_reduced_effects(true)
	rover.position = Vector3(-9, 0, z)
	fence._process(0.001)
	if found[0] == "" and fence.open_at(Vector2(-9, z)) != 1.0:
		found[0] = "With reduced effects the piece should be open at once."
	rover.position = Vector3.ZERO
	fence._process(0.001)
	if found[0] == "" and _open_bays(fence) > 0:
		found[0] = "With reduced effects the piece should close at once."
	body.free()
	return found[0]


## The farm's own lists feed the fence: whatever is in them opens the rails it stands in.
func _rails_for_animals(farm: Node, fence: Fence) -> String:
	var pet := PetFollower.new()
	pet.species_id = "hen"
	farm._walkers.add_child(pet)
	farm._pet_followers["player_2"] = pet
	var animal: Node3D = farm._animals._groups.values()[0].animals[0].node
	var home: Vector3 = animal.position
	var problem: String = ""
	for body: Node3D in [pet, animal]:
		var who: String = "pet" if body == pet else "wild animal"
		for stop: Array in [[Vector3(5, 0, 3), 0.0, "opened with the %s far away"], [Vector3(9, 0, 3), 1.0, "stayed shut for a %s"], [Vector3(20, 0, 3), 0.0, "did not close after a %s"]]:
			body.global_position = stop[0]
			fence._process(1.0)
			if fence.open_at(Vector2(9, 3)) != stop[1]:
				problem = "The rails " + stop[2] % who
			if fence.open_at(Vector2(-9, 4)) != 0.0:
				problem = "The rails across the field opened for a %s." % who
			if problem != "":
				break
		if problem != "":
			break
	animal.position = home
	farm._pet_followers.erase("player_2")
	pet.free()
	return problem


func _drive(rover: RoverController, start: Vector2, end: Vector2) -> bool:
	var way: Vector2 = start.direction_to(end)
	rover.steering.error = 0.0
	rover.global_position = Vector3(start.x, 0.05, start.y)
	rover.rotation.y = atan2(-way.x, -way.y)
	rover._applied_throttle = 1.0
	rover._speed_mps = 4.0
	for i: int in 600:
		rover._drive(1.0 / 60.0)
		var at := Vector2(rover.position.x, rover.position.z)
		if at.distance_to(end) < 0.45:
			return true
	return false


func _walk(farm: Node, world: Node) -> String:
	var walker := Walker.new()
	world.add_child(walker)
	walker.position = Vector3(7, 0.05, 3)
	var pet := PetFollower.new()
	pet.species_id = "hen"
	world.add_child(pet)
	var animal: Dictionary = farm._animals._groups.values()[0].animals[0]
	animal.node.position = Vector3(7, 0, 3)
	var paused: bool = GameClock.paused
	GameClock.paused = false
	for i: int in 240:
		if walker.position.x < 11.0:
			walker.walk(Vector3.RIGHT, 1.0 / 60.0)
		pet.follow(walker, null, 1.0 / 60.0)
		farm._animals._walk(animal, Vector2.RIGHT * 4, true, 1.0 / 60.0, Vector2.ONE * 8)
	GameClock.paused = paused
	return "" if walker.position.x > 10 and pet.position.x > 9.5 and animal.node.position.x > 10 else "A walker, pet or animal stopped at the rail."
