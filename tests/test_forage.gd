extends RefCounted

const HOST: String = GameState.HOST_PLAYER_ID
const State: GDScript = preload("res://scripts/autoload/GameState.gd")


func test_two_hundred_days_of_open_ground() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	for world_seed: int in [0, 7, 99, 384, 424242]:
		var kept := SurfaceScatter.keep_clear(world_seed)
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var reachable := LayoutSweep._reachable(obstacles)
		var previous: Array[Dictionary] = []
		for day: int in 40:
			var today := Forage.for_day(world_seed, day)
			if today == previous or today != Forage.for_day(world_seed, day):
				return "The daily draw failed for seed %d day %d." % [world_seed, day]
			previous = today
			var problem := _check_day(today, kept, reachable, FarmBorders.open_ground(world_seed))
			if problem != "":
				return "Seed %d day %d. %s" % [world_seed, day, problem]
	return ""


func _check_day(today: Array[Dictionary], kept: Dictionary[Vector2i, bool], reachable: Dictionary[Vector2i, bool], ground: FarmBorders.Taken) -> String:
	var seen: Dictionary[String, Vector2] = {}
	var sides: Array[Vector2] = []
	var ring: int = 0
	var night: int = 0
	var salt: int = 0
	var worth: int = 0
	var original: int = 0
	for find: Dictionary in today:
		var at: Vector2 = find.at
		var cell := Terrain.cell_at(at)
		var spec: Dictionary = Forage.KINDS[find.kind]
		if seen.has(find.id) or seen.values().any(func(other: Vector2) -> bool: return at.distance_to(other) < 6.0):
			return "Duplicate or crowded find %s." % find
		seen[find.id] = at
		if not ground.is_free(at, 0.65, FarmBorders._cells(at, 0.65, 0.0)) or kept.has(cell) or SurfaceScatter._rough_ground(cell):
			return "Bad ground at %s." % at
		if BiomeData.on_road(at) or OuterFill.on_drawn_path(at, 0.65) or Terrain.water_depth_m(at, true) > 0.0:
			return "Wet feet or traffic at %s." % at
		if not reachable.has(cell) and not Terrain.neighbors(cell).any(func(c: Vector2i) -> bool: return reachable.has(c)):
			return "No way to %s." % at
		for home: String in WildAnimals.HOME_SPOTS:
			var spot: Vector3 = WildAnimals.HOME_SPOTS[home]
			for pos: Vector3 in [spot, spot + WildAnimals.FIND_OFFSETS[home]]:
				if at.distance_to(Vector2(pos.x, pos.z)) < 5.0:
					return "Too near an animal at %s." % at
		for foot: Rect2 in ground.boxes:
			if at.distance_to(at.clamp(foot.position, foot.end)) < 5.0:
				return "Too close to %s at %s." % [foot, at]
		if spec.ring != (maxf(absf(at.x), absf(at.y)) >= 80.0) or (spec.night and not spec.ring):
			return "Wrong region for %s." % find
		if spec.ring:
			ring += 1
			var side := Vector2(signf(at.x), 0) if absf(at.x) > absf(at.y) else Vector2(0, signf(at.y))
			if not sides.has(side):
				sides.append(side)
		night += int(spec.night)
		if spec.item == "ice_salt":
			salt += spec.count
		if spec.count > 0:
			worth += TradeRules.value_of(Forage.good(find.kind)) * int(spec.count)
		if seen.size() == 20:
			original = worth
	if today.size() != 33 or ring != 20 or night != 7 or sides.size() != 4 or salt > 1:
		return "Bad daily counts %s." % [[today.size(), ring, night, sides, salt]]
	# 12 stones, 2 packets, 1 ore, 4 shards and 1 salt total 88 CR at face value.
	if original != 88 or original >= 4 * int(GameState.crop("biscuit_reed").base_sell_credits):
		return "Finds worth %d CR should come in below four Biscuit Reeds." % original
	if worth != 148:
		return "Three tins, two stars, a heap and three leaves must add 60 CR."
	return ""


func _with_farm(check: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	var problem: String = check.call(farm, Forage.for_day(farm.world_seed, 3))
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held
	return problem


func _stand(farm: State, at: Vector2) -> void:
	farm.walkers_node.stand(HOST, Vector3(at.x, 0, at.y))


func test_reach_cover_and_one_payment() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var find: Dictionary = today.front()
		var item: String = Forage.good(find.kind)
		var before: int = TradeRules.stock(farm, item)
		var calls: Array[bool] = []
		farm.forage_changed.connect(func() -> void: calls.append(true))
		if farm.take_forage(find.id, 3, HOST) == "":
			return "Picked it up from the tractor."
		_stand(farm, find.at + Vector2.RIGHT * 3.51)
		if farm.take_forage(find.id, 3, HOST) == "":
			return "Reached too far."
		_stand(farm, find.at + Vector2.RIGHT * 3.5)
		if farm.take_forage(find.id, 2, HOST) == "" or farm.take_forage("bogus", 3, HOST) == "":
			return "Took a stale or unknown find."
		var cell := Terrain.cell_at(find.at)
		farm.structures[cell - Vector2i.ONE] = {"kind": "shed", "rot": 0}
		if farm.take_forage(find.id, 3, HOST) == "" or today != Forage.for_day(farm.world_seed, 3):
			return "A shed moved a find or allowed a pickup through its floor."
		farm.structures.clear()
		farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
		if farm.take_forage(find.id, 3, HOST) == "":
			return "Took a find under a planting."
		farm.plantings.clear()
		if not calls.is_empty() or not farm.forage_taken.is_empty() or TradeRules.stock(farm, item) != before:
			return "Refusal changed the farm."
		if farm.take_forage(find.id, 3, HOST) != "" or farm.take_forage(find.id, 3, HOST) != "Someone already picked it up.":
			return "The first press should work and the second say it is gone."
		if calls.size() != 1 or farm.forage_taken_today() != [find.id] or TradeRules.stock(farm, item) != before + 1 or farm.skill_xp("scavenging", HOST) != 4:
			return "Expected exactly one item, payment and signal."
		return "")


func test_a_well_pad_covers_finds_and_moves_knock_stones() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var find: Dictionary = today.front()
		var at: Vector2 = find.at
		var cell0 := Terrain.cell_at(at) - Vector2i.ONE
		var redraws: Array[String] = []
		farm.forage_changed.connect(func() -> void: redraws.append("forage"))
		farm.old_shapes_changed.connect(func() -> void: redraws.append("sand"))
		farm.well_state = {"stage": "set", "cell0": [cell0.x, cell0.y]}
		farm.well_changed.emit()
		if "forage" not in redraws or "sand" not in redraws:
			return "Putting up a rig must refresh today's visible finds."
		redraws.clear()
		farm.well_state.stage = "bolted"
		farm.well_changed.emit()
		if not redraws.is_empty():
			return "Bolting down the same pad should not redraw the finds."
		_stand(farm, at)
		if OldShapes.open(farm, at) or farm.take_forage(find.id, 3, HOST) == "":
			return "The rig should cover sand and forage on its pad."
		farm.well_state = WellRig.clean()
		var stone := KnockStones.place(farm, 0, 3)
		if not stone.is_finite():
			return "Need a stone to build over."
		cell0 = Terrain.cell_at(stone) - Vector2i.ONE
		farm.well_state = {"stage": "set", "cell0": [cell0.x, cell0.y]}
		var moved := KnockStones.place(farm, 0, 3)
		if moved.is_finite() and WellRig.on_pad(farm.well_state, Terrain.cell_at(moved)):
			return "A knock stone stayed on the well pad."
		return ""
	)


func test_frost_waits_for_dusk() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var flower: Dictionary = ZoneDepth.find_in({"finds": today}, "salt_0")
		_stand(farm, flower.at)
		if farm.take_forage(flower.id, 3, HOST) == "" or not farm.forage_taken_today().is_empty():
			return "Took frost in daylight."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 19.5)
		if farm.take_forage(flower.id, 3, HOST) != "" or farm.walk_collectibles.get("ice_salt") != 1:
			return "No salt at dusk."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 4.5)
		var other: Dictionary = ZoneDepth.find_in({"finds": today}, "frost_3")
		_stand(farm, other.at)
		if farm.take_forage(other.id, 3, HOST) == "":
			return "A flower survived dawn."
		return "")


func test_save_old_broken_and_next_day() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var find: Dictionary = today.front()
		_stand(farm, find.at)
		if farm.take_forage(find.id, 3, HOST) != "":
			return "Could not pick up before saving."
		var book := farm.farm_to_dict()
		farm.forage_taken = {}
		if farm.farm_from_dict(book) != "" or farm.forage_taken_today() != [find.id]:
			return "Reload lost the find."
		var old := book.duplicate(true)
		old.erase("forage_taken")
		if farm.farm_from_dict(old) != "" or not farm.forage_taken.is_empty():
			return "An older book inherited a find."
		for bad: Variant in [1, {"day": -1, "ids": []}, {"day": 3}, {"day": 3, "ids": "bad"},
				{"day": 3, "ids": ["missing"]}, {"day": 3, "ids": [find.id, find.id]}, {"day": 3, "ids": [5]}]:
			old.forage_taken = bad
			if not farm.farm_from_dict(old).contains("forage_taken"):
				return "Accepted a broken record %s." % [bad]
		old.forage_taken = {"day": 0, "ids": [find.id]}
		if farm.farm_from_dict(old) != "" or not farm.forage_taken.is_empty() or farm.farm_from_dict(book) != "":
			return "Day zero or a valid reload failed."
		GameClock.elapsed_days += 1.0
		if not farm.forage_taken_today().is_empty() or not farm.farm_to_dict().forage_taken.is_empty():
			return "Yesterday's find stayed taken."
		if farm.farm_from_dict(book) != "" or not farm.forage_taken.is_empty():
			return "Load kept yesterday's record."
		var next := Forage.for_day(farm.world_seed, 4)
		_stand(farm, next.front().at)
		if farm.take_forage(find.id, 4, HOST) != "" or farm.forage_taken_today() != [find.id]:
			return "Could not take the new day's stone."
		return "")


func test_scavenging_training_matches_the_finds() -> String:
	# Everything that pays the skill, on the ground or not, has one row.
	var pays: Dictionary[String, int] = {}
	for source: Dictionary in DataManager.get_records(&"skills", "xp_sources"):
		if source.skill == "scavenging":
			pays[source.id] = int(source.xp)
	for kind: String in Forage.KINDS:
		if pays.get("forage_" + kind) != Forage.KINDS[kind].xp:
			return "Wrong XP for %s." % kind
	# In order of the XP they pay. All are available immediately but two bigger ones (slice 1187).
	var last_xp: int = 0
	for row: Dictionary in DataManager.get_record(&"skills", "scavenging", "skills").training:
		if pays.get(row.source) != int(row.xp) or row.min_level != (30 if row.source in ["far_gear", "far_scrap"] else 1) or row.xp < last_xp:
			return "Wrong training row %s." % row
		last_xp = int(row.xp)
		pays.erase(row.source)
	return "" if pays.is_empty() else "No training row for %s." % [pays.keys()]


const World: GDScript = preload("res://tests/test_claim_world.gd")


func test_odd_find_follows_the_ground_and_the_game_setting() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var mode := MinigameSettings.mode()
	GameState.local_player_id = HOST
	GameState.forage_taken = {}
	GameState.stone = 0
	var find: Dictionary = {}
	for day: int in range(1, 500):
		if not ForageBar.lucky(GameState.world_seed, day, "stone_0"):
			continue
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		var stone := ZoneDepth.find_in(Forage.current(GameState.world_seed), "stone_0")
		var dug := GameState.dug.duplicate()
		dug[Terrain.cell_at(stone.at)] = 1
		if not GameState.forage_covered(stone.at) and Terrain.height(stone.at, dug) < ForageView._ground(stone.at).y:
			find = stone
			break
	if find.is_empty():
		world._put_back(saved)
		return "No odd stone on diggable ground."
	var view := ForageView.new()
	GameState.get_tree().root.add_child(view)
	CoopWalkers.stand(HOST, ForageView._ground(find.at))
	MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
	var problem := ""
	if not view._hints.has(find.id) or "quick game" not in view.target().get("verb", ""):
		problem = "No game at the odd find."
	else:
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		if "game" in view.target().verb:
			problem = "Games off still offered a game."
		var hint: MeshInstance3D = view._hints[find.id]
		var before := hint.position.y
		GameState.dug[Terrain.cell_at(find.at)] = 1
		view.refresh()
		if hint.position.y >= before or not is_equal_approx(hint.position.y, ForageView._ground(find.at).y + 1.45):
			problem = "The stars stayed above the old ground."
	view.free()
	MinigameSettings.set_mode(mode)
	world._put_back(saved)
	return problem


func test_real_e_and_the_farm_camera() -> String:
	var world: World = World.new()
	var saved: Dictionary = world._saved()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12.0)
	GameState.forage_taken = {}
	GameState.old_shapes = {}
	GameState.well_state = WellRig.clean()
	GameState.well_changed.emit()
	var farm: Node = await world._open_farm()
	var problem: String = await _at_farm(world, farm, farm._forage)
	if problem == "":
		problem = await _guest_well_pad(world, farm, farm._forage, farm._sand)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return problem


## The host set up and bolted the rig between updates. Try each kind of find at the pad center.
func _guest_well_pad(world: World, farm: Node, view: ForageView, sand: OldShapesView) -> String:
	if not sand.left.has(0) or not sand.patches[0].visible:
		return "Need a visible sand patch to build over."
	var find: Dictionary = view.left.front()
	for at: Vector2 in [find.at, sand.left[0]]:
		await world._stand(at)
		var drawn := _drawn(view)
		var before: Dictionary = farm.verb_target()
		if not before.has("forage" if at == find.at else "shape"):
			return "No find prompt before the rig at %s: %s." % [at, before]
		var rig: Dictionary = preload("res://tests/test_well_site.gd")._state("bolted")
		var cell0 := Terrain.cell_at(at) - Vector2i.ONE
		rig.cell0 = [cell0.x, cell0.y]
		rig.site = [at.x, at.y]
		var fields := {"well_state": rig, "barrel_state": {}}
		var update := FarmSync.part(fields, FarmSync.marks_of(fields), {})
		FarmCommands.guest = true
		var problem := FarmSync.update_part(update)
		var after: Dictionary = farm.verb_target()
		FarmCommands.guest = false
		if problem != "":
			return "Could not sync the bolted rig: " + problem
		if at == find.at and (view.left.has(find) or _drawn(view) != drawn - 1):
			return "The guest still sees forage under the rig."
		if at != find.at and (sand.left.has(0) or sand.patches[0].visible):
			return "The guest still sees sand under the rig."
		if after.get("well") != "rig" or after.get("action") != &"interact":
			return "The rig should have E at %s, got %s." % [at, after]
		GameState.well_state = WellRig.clean()
		GameState.well_changed.emit()
	return ""


func _at_farm(world: World, farm: Node, view: ForageView) -> String:
	if view.left.size() != 20 or farm.verb_target().has("forage"):
		return "Wrong daylight count or a prompt in the rover."
	var find: Dictionary = view.left.front()
	var cell := Terrain.cell_at(find.at)
	GameState.structures[cell] = {"kind": "fence", "rot": 0, "wear": 0}
	GameState.structures_changed.emit()
	var hidden: bool = not view.left.has(find) and _drawn(view) == 19
	GameState.structures.erase(cell)
	GameState.structures_changed.emit()
	if not hidden or not view.left.has(find):
		return "Cover did not hide and uncover the same find."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 22.0)
	await world._frames()
	if view.left.size() != 27 or _drawn(view) != 27:
		return "Dusk did not bring the flowers."
	var triangles: int = 0
	var draws: int = 0
	var extra: int = 0
	for shape: String in view._groups:
		var group: MultiMesh = view._groups[shape]
		if shape in ["tin", "list", "star"]:
			extra += group.mesh.get_faces().size() / 3 * group.visible_instance_count
		draws += group.mesh.get_surface_count()
		triangles += group.mesh.get_faces().size() / 3 * group.visible_instance_count
		if group.mesh.surface_get_material(0).emission_enabled:
			return "Glowing forage."
	if not view._groups.has("star") or view._groups.star.visible_instance_count != 2:
		return "The stars need their own drawing."
	if draws != 9 or triangles >= 8000 or extra >= 2200 or view.is_processing():
		return "Forage cost %d draws and %d triangles or has a process loop." % [draws, triangles]
	print("  Forage at dusk uses %d draws and %d triangles." % [draws, triangles])
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 5.0)
	await world._frames()
	if _drawn(view) != 23:
		return "Frost did not melt."
	await world._stand(find.at + Vector2.RIGHT)
	await world._frames(4)
	var label: VerbPrompt = farm._verb_prompt
	var name: String = Forage.KINDS[find.kind].name
	if not label.visible or label.text != "[E] Pick up " + name.to_lower() or farm.verb_target().get("forage") != find:
		return "Missing prompt at %s. Got %s." % [find, label.text]
	var why: String = await _beside_others(world, farm, find)
	if why != "":
		return why
	var before := TradeRules.stock(GameState, Forage.good(find.kind))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	if view.left.has(find) or _drawn(view) != 22 or GameState.forage_taken_today() != [find.id] or farm.verb_target().has("forage"):
		return "E left the find or its prompt."
	if TradeRules.stock(GameState, Forage.good(find.kind)) != before + 1:
		return "E gave no item."
	var hen: Vector3 = farm._animals._groups["dome_hen"].spot_pos
	await world._stand(Vector2(hen.x, hen.z))
	if world._verb(farm) != WildAnimals.VERB_FEED:
		return "Lost the animal prompt to %s." % world._verb(farm)
	GameClock.elapsed_days = 4.0
	GameClock.day_started.emit(5)
	return "" if view.day == 5 and _drawn(view) == 23 else "No fresh finds on the next day."


## A person, a prop or the pool nearer than the find keeps E, even with no room for the find.
func _beside_others(world: World, farm: Node, find: Dictionary) -> String:
	var me: Vector2 = find.at + Vector2.RIGHT
	var figure: Node3D = farm._npc_view.figure("bram")
	var home: Vector3 = figure.global_position
	var shown: bool = figure.visible
	var why: String = ""
	figure.visible = true
	for gap: float in [0.5, 1.6]:
		figure.global_position = Vector3(me.x + gap, home.y, me.y)
		var talks: bool = farm._npc_target().get("npc", "") == "bram"
		var near: bool = gap < 1
		if not talks or (farm._npc_chosen() == "bram") != near or farm.verb_target().has("forage") == near:
			why = "Bram %.1f m away, find 1 m away: %s, %s." % [gap, farm._npc_target(), farm.verb_target()]
			break
	figure.global_position = home
	figure.visible = shown
	if why != "":
		return why
	var view: ForageView = farm._forage
	var prop := Inspectable.new()
	prop.prop_id = "crate"
	view.add_child(prop)
	prop.global_position = ForageView._ground(me + Vector2.RIGHT * 0.5)
	if farm.verb_target().get("prop") != prop:
		why = "A find hid a nearer prop."
	prop.global_position.x += 1
	if farm.verb_target().get("forage") != find:
		why = "A farther prop hid a find."
	# A prop behind a nearer rover no longer competes for E.
	var parked: Vector3 = farm._rover.global_position
	await world._park(farm, me + Vector2.UP * 2.0)
	for tick: int in 2:
		await world._tree().physics_frame
	prop.global_position = ForageView._ground(me + Vector2.RIGHT * 2.4)
	_packet(view, me + Vector2.LEFT * 3)
	if not farm._rover_nearer_than(2.4) or farm._prop_target().get("prop") != prop or not farm.verb_target().has("forage"):
		why = "A prop behind the rover blocked a packet."
	# A locked tractor offers no ride, so it does not push the prop or a person out of the comparison.
	var job: int = GameState.tractor_job
	GameState.tractor_job = 0
	if not farm._rover_nearer_than(2.4) or farm.verb_target().get("prop") != prop:
		why = "A locked tractor let a farther find take E from a nearer prop."
	figure.visible = true
	figure.global_position = Vector3(me.x + 1.5, home.y, me.y)
	if farm.verb_target().get("npc", "") != "bram":
		why = "A locked tractor let a farther find take E from a nearer person."
	figure.global_position = home
	figure.visible = shown
	GameState.tractor_job = job
	await world._park(farm, Vector2(parked.x, parked.z))
	prop.free()
	if why != "":
		return why
	why = await _full_pack(world, farm, view, me, figure, home, shown)
	if why != "":
		return why
	why = await _other_targets(world, farm, view)
	view.refresh()
	await world._stand(me)
	return why


## A full stack leaves the prompt free for another find or a person.
func _full_pack(world: World, farm: Node, view: ForageView, me: Vector2, figure: Node3D, home: Vector3, shown: bool) -> String:
	var saved: Dictionary = GameState.walk_collectibles.duplicate()
	await world._stand(me)
	_packet(view, me + Vector2.RIGHT)
	GameState.walk_collectibles.seed_stock = WalkAreaState.COUNT_MAX
	var why: String = ""
	view.left.append({"at": me + Vector2.RIGHT * 2, "id": "list_0", "kind": "list"})
	if view.target().get("forage", {}).get("kind") != "list":
		why = "A full stack hid the next usable find."
	GameState.walk_collectibles.seed_stock -= 1
	if view.target().get("forage", {}).get("kind") != "packet":
		why = "Making room while standing still left the farther prompt."
	GameState.walk_collectibles.seed_stock += 1
	_packet(view, me + Vector2.RIGHT)
	if farm.verb_target().get("forage") != view.left[0]:
		why = "A lone full stack lost its no-room prompt."
	view.left.append({"at": me + Vector2.RIGHT * 2, "id": "packet_1", "kind": "packet"})
	view._last_at = Vector2.INF
	if view.target().get("forage") != view.left[0]:
		why = "The farther full stack took the prompt."
	figure.visible = true
	figure.global_position = Vector3(me.x + 1.6, home.y, me.y)
	if why == "" and farm.verb_target().get("npc", "") != "bram":
		why = "A full pack kept a find in front of a person."
	figure.global_position = home
	figure.visible = shown
	# Keep the packet closer than either choice. Hide the bay's own look prompt.
	var packet: Dictionary = view.left[0].duplicate()
	var cart_at: Vector3 = farm._walkers._own.global_position + Vector3.RIGHT * 1.6
	var carts := GameState.carts.duplicate()
	GameState.carts[HOST] = {"at": Transform3D(Basis.IDENTITY, cart_at), "used": 0.0}
	if not farm._farm_target().has("no_room") or farm.verb_target().get("cart") != HOST:
		why = "A full stack hid the cart."
	world._tree().root.push_input(world._press(KEY_F))
	if not CoopWalkers.driving.has(HOST) or not view.left.has(packet) or packet.id in GameState.forage_taken_today():
		why = "F should board the cart and leave the full packet on the ground."
	CoopWalkers.park_cart(HOST)
	GameState.carts = carts
	await world._stand(me)
	var bay: BramBay = farm._bram_bay
	var parked := bay.global_position
	var visible := bay.visible
	bay.hide()
	bay.global_position = cart_at
	if not farm._farm_target().has("no_room") or farm.verb_target().get("sheet") != farm._stall:
		why = "A full stack hid Bram's stall."
	world._tree().root.push_input(world._press(KEY_E))
	if not farm._stall.visible or not view.left.has(packet) or packet.id in GameState.forage_taken_today():
		why = "E should open Bram's stall and leave the full packet on the ground."
	farm._stall.close()
	bay.global_position = parked
	bay.visible = visible
	if not farm._sand.left.has(0):
		why = "Need a sand patch beside a full stack."
	else:
		var sand: Vector2 = farm._sand.left[0]
		await world._stand(sand)
		_packet(view, sand)
		if not farm.verb_target().has("shape"):
			why = "A full stack hid the sand patch."
	GameState.walk_collectibles = saved
	_packet(view, me + Vector2.RIGHT)
	return why


# Put a packet in the prompt list at the chosen distance, even on reserved ground.
func _packet(view: ForageView, at: Vector2) -> void:
	view.left.assign([{"at": at, "id": "packet_0", "kind": "packet"}])
	view._last_at = Vector2.INF


func _other_targets(world: World, farm: Node, view: ForageView) -> String:
	var pump := Vector2(FarmFuel.PUMP_SPOT.x, FarmFuel.PUMP_SPOT.z)
	for gap: float in [5.0, 0.5]:
		var at: Vector2 = pump + Vector2.UP * gap
		await world._stand(at)
		_packet(view, at + Vector2.LEFT)
		var chosen: Dictionary = farm.verb_target()
		if FarmPumpUI.verb_target().is_empty() or view.target().is_empty() \
				or (not chosen.has("forage") if gap > 1 else chosen.get("verb") != FarmPumpUI.VERB):
			return "Wrong prompt by the pump at %s meters: %s." % [gap, chosen]
	var pool: Dictionary = FrostDressing.pool_near(Vector2.ZERO, INF)
	if pool.is_empty():
		return "No pool to test."
	var shape: Vector4 = pool.shape
	var edge: Vector2 = Vector2(shape.x, shape.y) + Vector2.RIGHT * (shape.z + 0.5)
	await world._stand(edge)
	_packet(view, edge + Vector2.RIGHT)
	if view.target().is_empty() or not farm._frost_pool_chosen():
		return "A packet hid the nearer pool."
	_packet(view, edge)
	var saved: Dictionary = GameState.walk_collectibles.duplicate()
	GameState.walk_collectibles.seed_stock = WalkAreaState.COUNT_MAX
	var blocked: bool = not farm._frost_pool_chosen()
	GameState.walk_collectibles = saved
	if blocked or not farm.verb_target().has("forage"):
		return "Filling or emptying the pack left the wrong prompt."
	GameState.claim_state.met = true
	await world._stand(ClaimCase.PUDDLE_AT)
	_packet(view, ClaimCase.PUDDLE_AT + Vector2.RIGHT)
	var scoop: bool = not view.target().is_empty() and farm._claim_chosen() == "scoop"
	GameState.claim_state.met = false
	return "" if scoop else "A packet hid the nearer quest spot."


func _drawn(view: ForageView) -> int:
	var total: int = 0
	for group: MultiMesh in view._groups.values():
		total += group.visible_instance_count
	return total


func test_full_pack_leaves_the_find_and_all_kinds_pay() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var packet: Dictionary = ZoneDepth.find_in({"finds": today}, "packet_0")
		_stand(farm, packet.at)
		farm.walk_collectibles["seed_stock"] = WalkAreaState.COUNT_MAX
		if farm.take_forage(packet.id, 3, HOST) == "" or farm.walk_collectibles.seed_stock != WalkAreaState.COUNT_MAX:
			return "A full bag overflowed."
		if not farm.forage_taken_today().is_empty() or farm.skill_xp("scavenging", HOST) != 0:
			return "A full bag cost a find or gave XP."
		farm.walk_collectibles.clear()
		for find: Dictionary in today:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0 if find.kind == "dew" else 1.0)
			_stand(farm, find.at)
			var spec: Dictionary = Forage.KINDS[find.kind]
			var good := Forage.good(find.kind)
			var count := TradeRules.stock(farm, good)
			var xp := farm.skill_xp("scavenging", HOST)
			if farm.take_forage(find.id, 3, HOST) != "" or TradeRules.stock(farm, good) != count + spec.count:
				return "Wrong reward for %s." % find.id
			if farm.skill_xp("scavenging", HOST) != xp + spec.xp:
				return "Wrong XP for %s." % find.id
		return "" if farm.forage_taken_today().size() == 33 else "Missing finds across the two windows.")
