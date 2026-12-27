extends RefCounted

const Deposits: GDScript = preload("res://tests/test_crawl_deposits.gd")
const Water: GDScript = preload("res://tests/test_crawl_water_look.gd")
const Book: GDScript = preload("res://tests/test_notebook.gd")
const Catches: GDScript = preload("res://tests/test_pucker_fishing.gd")
const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = GameState.HOST_PLAYER_ID
const AREAS: Array[String] = [VallesCrawl.ID, PolarCrawl.ID, OlympusCrawl.ID]
const KINDS: Dictionary = {
	"gallery_pool": ["hush_minnow", "lamp_darter", "humming_loach"],
	"seep_pool": ["seep_minnow", "ledge_loach", "echo_perch"],
	"drill_well": ["core_shrimp", "slow_char", "long_sleep_eel"],
	"vent_pool": ["vent_guppy", "kettle_carp", "soot_catfish"],
}


func test_no_pool_closes_a_route_at_any_stage() -> String:
	for id: String in AREAS:
		var area: WalkArea = WalkArea.get_area(id)
		if area.fishing_spots.size() != 1 or area.fishing_spots[0].id != Fishing.spot_for_area(id):
			return "Missing pool in " + id
		var cell: Vector2i = area.fishing_spots[0].cell
		var stages: Array[WalkAreaState] = Deposits.stages(area)
		if area.char_at(cell) != WalkArea.FLOOR or not stages[1].reachable(area.spawn_cell).has(cell):
			return "No plain floor after the first obstacle in " + id
		for state: WalkAreaState in stages:
			var before: Dictionary = state.reachable(area.spawn_cell)
			before.erase(cell)
			var blocked := Deposits.Blocked.new(area, state.to_dict())
			blocked.excluded = cell
			if blocked.reachable(area.spawn_cell) != before:
				return "%s at %s cuts off a route." % [id, cell]
		var used: Array[Vector2i] = [area.spawn_cell, area.hatch_cell]
		used.append_array(area.air_refills)
		for target: Array in area.targets():
			used.append(target[2])
		for group: Array in [area.nodes, area.pieces, area.doors, area.ladders, area.plates, area.valves, area.refills, area.pair_switches]:
			for part: Dictionary in group:
				used.append(part.cell)
		for door: Dictionary in SideRooms.doors_of(id, true):
			used.append(SideRooms.end_in(door, id).cell)
		for animal: Dictionary in Meetings.CAVES.values():
			if animal.area == id:
				used.append_array(animal.cells)
		for other: Vector2i in used:
			if cell.distance_to(other) < 2.0:
				return "%s crowds %s." % [id, other]
	return ""


func test_sixty_days_of_meetings_and_deposits() -> String:
	var sites: Dictionary = {
		VallesCrawl.ID: [Vector2i(4, 8), Vector2i(13, 8), Vector2i(12, 4), Vector2i(7, 1)],
		PolarCrawl.ID: [Vector2i(7, 5), Vector2i(12, 5), Vector2i(19, 11), Vector2i(10, 11)],
		OlympusCrawl.ID: [Vector2i(10, 4), Vector2i(5, 4), Vector2i(3, 5), Vector2i(8, 5)],
	}
	var pools: Dictionary = {}
	for id: String in AREAS:
		var area: WalkArea = WalkArea.get_area(id)
		var state := WalkAreaState.new(area)
		if area.nodes.size() != 4:
			return "Changed deposit count in " + id
		for i: int in 4:
			var node: Dictionary = area.nodes[i]
			var interval: int = [1, 2, 3, 3][i] if id == PolarCrawl.ID else [1, 1, 2, 3][i]
			for day: int in 60:
				var ready: bool = HandMining.available(state, node, day)
				if node.cell != sites[id][i] or ready != (day % interval == 0):
					return "%s changed on day %d." % [node.id, day]
				if ready:
					state.node_taken_days[node.id] = day
	for id: String in AREAS:
		pools[id] = WalkArea.get_area(id).fishing_spots.pop_back()
	var before: Array = []
	for day: int in 60:
		before.append(Meetings.cave_for_day(712, day))
	for id: String in AREAS:
		WalkArea.get_area(id).fishing_spots.append(pools[id])
	for day: int in 60:
		if Meetings.cave_for_day(712, day) != before[day]:
			return "A pool moved a meeting on day %d." % day
	return ""


# Five perfect catches in an hour, at full length. Sell the five highest offers
# after applying the same daily discounts as the phone, without an order.
func _hour(spot: String, level: int) -> int:
	var offers: Array[int] = []
	for id: String in Fishing.eligible(spot, level):
		for sold: int in 5:
			offers.append(Fishing.price(id, Fishing.value_of(id, 1.0, 10), sold, "", false))
	offers.sort()
	offers.reverse()
	var total: int = 0
	for offer: int in offers.slice(0, 5):
		total += offer
	return total


func test_bites_and_best_hour_at_every_unlock() -> String:
	# A single existing pool that beats the maximum suffices at each gate.
	var gates: Dictionary = {
		"seep_pool": [[15, 123, 434], [18, 316, 434], [26, 618, 670]],
		"drill_well": [[28, 189, 670], [32, 459, 841], [42, 771, 841]],
		"vent_pool": [[38, 259, 841], [44, 544, 841], [52, 964, 1021]],
	}
	for spot: String in gates:
		var expected: Array[String] = []
		for row: Array in gates[spot]:
			var level: int = row[0]
			if Fishing.eligible(spot, level - 1) != expected:
				return "Early bite at " + spot
			expected.append(KINDS[spot][expected.size()])
			if Fishing.eligible(spot, level) != expected:
				return "Wrong bites at %s level %d." % [spot, level]
			var old: String = "frost_hole" if level == 52 else "aquifer_pool"
			var pay: int = _hour(spot, level)
			var prior: int = _hour(old, level)
			if pay > prior or [pay, prior] != row.slice(1):
				return "%s at %d pays %d CR against %d CR." % [spot, level, pay, prior]
		if Fishing.eligible(spot, 99) != expected:
			return "Unexpected fish at " + spot
	return ""


func test_deep_fish_never_count_in_the_original_log() -> String:
	var farm: State = Catches.new()._farm()
	var problem: String = ""
	for id: StringName in Fishing.page_ids("deep"):
		Fishing.record_catch(farm, ME, Catches.new()._fish(id))
	if Fishing.species_ids().size() != 55 or Fishing.species_found(farm, ME) != 0 or Fishing.log_lines(farm, ME).size() != 55:
		problem = "Deep water changed the 55 original places."
	var count: int = 0
	for id: StringName in Fishing.species_ids():
		var got: Dictionary = Catches.new()._fish(id)
		Fishing.record_catch(farm, ME, got)
		var sources: Array[String] = Fishing.xp_sources_for(farm, ME, got, Fishing.species(id).spots[0], true)
		count += 1
		if ("fish_log_half" in sources) != (count == 20) or ("fish_log_most" in sources) != (count == 30) or ("fish_log_complete" in sources) != (count == 55):
			problem = "A catch log milestone moved at %d." % count
	if not farm.fish_paid[ME].has("fish_grand_slam"):
		problem = "The old grand slam is out of reach."
	farm.free()
	return problem


func test_page_and_completion_reward_once_per_player() -> String:
	var farm: State = Catches.new()._farm()
	var problems: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 712
	var credits: int = farm.credits
	for player: String in [ME, "player_2"]:
		if not Notebook.sections(Notebook.DEEP, farm, player).is_empty():
			problems.append("The hidden page was visible to " + player)
		for spot: String in KINDS:
			for id: String in KINDS[spot]:
				var got: Dictionary = Fishing.reel(farm, player, {"ok": true, "species": id, "spot": spot}, 700, rng)
				if not got.ok or Fishing.can_be_ordered(farm, player, id):
					problems.append("Missing catch or unwanted order for " + id)
				var sections: Array[Dictionary] = Notebook.sections(Notebook.DEEP, farm, player)
				var n: int = Fishing.fish_items(farm, player).size()
				if Notebook.tally(sections) != [n, 12] or sections[0].title != "Deep water":
					problems.append("Wrong tally at " + id)
					continue
				for row: Dictionary in sections[0].rows:
					var species: Dictionary = Fishing.species(row.id)
					if row.found and not row.text.ends_with(species.card):
						problems.append("Missing words for " + row.id)
					if not row.found and (row.name != "???" or row.text != Fishing.spot_name(species.spots[0])):
						problems.append("Wrong hint for " + row.id)
				if (farm.fish_paid.get(player, {}).has("fish_deep_complete")) != (n == 12):
					problems.append("Wrong award at " + id)
		Fishing.reel(farm, player, {"ok": true, "species": "soot_catfish", "spot": "vent_pool"}, 700, rng)
		if farm.action_xp("fish_deep_complete", player) != 60 or farm.credits != credits:
			problems.append("Deep water must pay exactly 60 XP once for " + player)
		if farm.fish_paid.get(player, {}).keys() != ["fish_deep_complete"]:
			problems.append("Deep water paid an old milestone.")
	farm.free()
	return "\n".join(problems)


func test_completion_reward_with_a_full_bag() -> String:
	var farm: State = Catches.new()._farm()
	var rng := RandomNumberGenerator.new()
	rng.seed = 712
	var ids: Array[StringName] = Fishing.page_ids("deep")
	for id: StringName in ids.slice(0, ids.size() - 1):
		Fishing.reel(farm, ME, {"ok": true, "species": id, "spot": Fishing.species(id).spots[0]}, 700, rng)
	var last: StringName = ids.back()
	var bag: Array = []
	for i: int in Fishing.BAG_CAP:
		bag.append([500.0, 99.0, 10, i])
	farm.fish_bags.get_or_add(ME, {})[String(last)] = bag
	Fishing.reel(farm, ME, {"ok": true, "species": last, "spot": Fishing.species(last).spots[0]}, 700, rng)
	var problem: String = ""
	if (farm.fish_bags[ME][String(last)] as Array).size() != Fishing.BAG_CAP or Fishing.log_entry(farm, ME, String(last)).is_empty():
		problem = "The full bag changed size or the catch was not logged."
	elif farm.action_xp("fish_deep_complete", ME) != 60:
		problem = "A full bag lost the page reward."
	farm.free()
	return problem


func test_tab_appears_while_a_tab_has_focus() -> String:
	var helper: Book = Book.new()
	return await helper._on_a_new_farm(func() -> String:
		var root: Window = helper._tree().root
		var book := NotebookUI.open_at(root, Notebook.REGISTER)
		var problem: String = ""
		book._tab_buttons[Notebook.REGISTER].grab_focus()
		# What a guest gets when the host's fish_paid arrives with the book open.
		GameState.fish_paid.get_or_add(ME, {})["deep_seen"] = true
		GameState.fish_paid_changed.emit()
		await helper._tree().process_frame
		if not book._tab_buttons.has(Notebook.DEEP):
			problem = "The Deep water tab did not appear."
		elif not book._tab_buttons[Notebook.REGISTER].has_focus():
			problem = "The tab focus was lost."
		book.free()
		return problem)


func test_old_save_discovery_new_fish_and_bad_save() -> String:
	var farm: State = Catches.new()._farm()
	var copy: State = Catches.new()._farm()
	var problems: Array[String] = []
	Fishing.record_catch(farm, ME, Catches.new()._fish("tilapia"))
	var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if copy.farm_from_dict(old) != "" or copy.fish_log != farm.fish_log or Fishing.knows_deep_water(copy, ME):
		problems.append("The old log changed.")
	var walkers: Node = Catches.Walkers.new()
	walkers.start(CoopSession, farm, null)
	for id: String in AREAS:
		farm.fish_paid.clear()
		var area: WalkArea = WalkArea.get_area(id)
		var at: Vector3 = area.cell_to_world(area.fishing_spots[0].cell)
		walkers.enter_area(ME, id, [at.x, 0.0, at.z, 0.0, 0.0])
		walkers.leave_area(ME)
		if copy.farm_from_dict(farm.farm_to_dict()) != "" or not Fishing.knows_deep_water(copy, ME) or Fishing.knows_deep_water(copy, "player_2"):
			problems.append("A visit did not stay personal in " + id)
	walkers.free()
	for id: StringName in Fishing.page_ids("deep"):
		Fishing.reel(farm, ME, {"ok": true, "species": id, "spot": Fishing.species(id).spots[0]}, 700)
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	for field: String in ["fish_bags", "fish_log", "fish_paid"]:
		saved[field] = JSON.parse_string(JSON.stringify(saved[field]))
	var why: String = copy.farm_from_dict(saved)
	if why != "" or Fishing.fish_items(copy, ME).size() != 13 or copy.fish_paid != farm.fish_paid:
		problems.append("Lost deep fish or payment. " + why)
	Fishing.reel(copy, ME, {"ok": true, "species": "core_shrimp", "spot": "drill_well"}, 700)
	if copy.action_xp("fish_deep_complete", ME) != 60:
		problems.append("Loading reset the page award.")
	for key: String in ["deep_seen", "fish_deep_complete"]:
		saved.fish_paid[ME][key] = "yes"
		if copy.farm_dict_problem(saved) == "":
			problems.append("Accepted a bad flag for " + key)
		saved.fish_paid[ME][key] = true
	saved.fish_log[ME]["unknown_fish"] = saved.fish_log[ME].tilapia
	if copy.farm_dict_problem(saved) == "":
		problems.append("Accepted an unknown species.")
	farm.free()
	copy.free()
	return "\n".join(problems)


func test_sell_cook_and_mount_each_kind() -> String:
	return await Book.new()._on_a_new_farm(func() -> String:
		GameState.player_skill_xp[ME] = {"cooking": GameState.xp_for_level(40), "decorating": GameState.xp_for_level(40)}
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		GameState.credits = 5000
		for id: StringName in Fishing.page_ids("deep"):
			for i: int in 3:
				Fishing.record_catch(GameState, ME, Catches.new()._fish(id))
			var uid: String = "f%d" % GameState.fish_next_id
			if not GameState.sell_fish(id, uid, 1, ME).ok:
				return "Cannot sell " + String(id)
			GameState.harvest_bin.append({"crop_id": "biscuit_reed", "in_spec": true})
			if not preload("res://tests/helpers/cook.gd").cook(GameState, "fish_fry", ME).ok or GameState.buy_decor("decor_trophy_mount", ME) != "":
				return "Cannot prepare " + String(id)
			var left: Array[Dictionary] = Fishing.fish_items(GameState, ME)
			if left.size() != 1 or GameState.mount_trophy(left[0].id, "decor_trophy_mount", Vector3i.ZERO, 0, ME) != "":
				return "Cannot mount " + String(id)
			GameState.house_state.pieces.clear()
		return "")


func test_keys_and_card_fit_at_both_text_limits() -> String:
	var helper: Book = Book.new()
	return await helper._on_a_new_farm(func() -> String:
		var root: Window = helper._tree().root
		var prior: float = root.content_scale_factor
		var problems: Array[String] = []
		var book := NotebookUI.open_at(root, Notebook.REGISTER)
		if book._tab_buttons.has(Notebook.DEEP):
			problems.append("Tab visible before discovery.")
		Fishing.record_catch(GameState, ME, Catches.new()._fish("seep_minnow"))
		book._refresh()
		for event: InputEvent in InputMap.action_get_events(NotebookUI.PAGE_ON):
			if event is InputEventKey:
				var key := event.duplicate() as InputEventKey
				key.pressed = true
				book._unhandled_input(key)
				break
		if book.current_page() != Notebook.DEEP or book._rows.size() != 12 or not book._tab_buttons[Notebook.DEEP].has_focus():
			problems.append("Cannot turn to Deep water by key.")
		for full: bool in [false, true]:
			if full:
				for id: StringName in Fishing.page_ids("deep"):
					Fishing.record_catch(GameState, ME, Catches.new()._fish(id))
				book._refresh()
			for scale: float in [GameSettings.TEXT_SIZES.front(), GameSettings.TEXT_SIZES.back()]:
				root.content_scale_factor = scale
				await helper._tree().process_frame
				helper._check_rows(book, "Deep water", problems)
				if book._stamp.visible != full:
					problems.append("Wrong page stamp.")
				for tab: Button in book._tab_buttons.values():
					if not book._paper.get_global_rect().encloses(tab.get_global_rect()):
						problems.append("Tab runs off paper: " + tab.text)
		helper._tap_key(KEY_ESCAPE)
		if book.visible:
			problems.append("Escape did not close the page.")
		book.free()
		root.content_scale_factor = prior
		return "\n".join(problems))


func test_prompts_effects_and_fishing_through_hazards() -> String:
	var reduced: bool = GameSettings.reduced_effects()
	var problem: String = Water.new()._in(AREAS, _at_pool)
	GameSettings.set_reduced_effects(reduced)
	return problem


func _at_pool(scene: WalkAreaScene, area: WalkArea) -> String:
	GameState.fishing_poles[ME] = {"kind": "spare"}
	var pool: Dictionary = area.fishing_spots[0]
	var at: Vector3 = area.cell_to_world(pool.cell)
	var player: Node3D = scene.walker
	# Walk the prompt overlap with and without the pool.
	for x: int in range(-5, 6):
		for z: int in range(-5, 6):
			player.position = at + Vector3(x, 0, z) * 0.5
			area.fishing_spots.clear()
			var old: Dictionary = scene.nearest_target()
			area.fishing_spots.append(pool)
			if not old.is_empty() and old.get("hint") != scene.nearest_target().get("hint"):
				return "Lost " + str(old.hint)
	player.position = at + (Vector3.FORWARD if area.id != VallesCrawl.ID else Vector3.BACK) * 2.0
	if not str(scene.nearest_target().get("hint", "")).contains(Fishing.spot_name(pool.id)):
		return "No fishing prompt beside the pool."
	var basin: MeshInstance3D = scene._ripple_pool
	if basin == null or basin.mesh.get_surface_count() != 1 or (basin.mesh.get_aabb().end.y > 0.3) != (area.id == OlympusCrawl.ID):
		return "Wrong pool pieces."
	for still: bool in [false, true]:
		GameSettings.set_reduced_effects(still)
		var prior: float = basin.get_blend_shape_value(0)
		scene._process(0.3)
		if (basin.get_blend_shape_value(0) == prior) != still:
			return "Wrong motion with reduced effects %s." % still
	GameState.player_skill_xp[ME] = {"fishing": GameState.xp_for_level(55)}
	GameState._fish_last_bite.erase(ME)
	scene._unhandled_input(Water.ClaimWorld.new()._press(KEY_E))
	if not GameState._fish_bites.has(ME):
		return "E did not cast."
	scene.change_scene = func(_path: String) -> void: pass
	if area.id == VallesCrawl.ID:
		scene.leave()
	else:
		scene.tick_hazards(10000.0)
	if not scene._leaving or GameState._fish_bites.has(ME):
		return "A line stayed out on leaving."
	return ""
