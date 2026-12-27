extends RefCounted

const Lots := preload("res://scripts/world/empty_lots.gd")
const Old := preload("res://tests/test_empty_lots.gd")
const Hill := Old.Hill
const EAST := "east_lot"
const FAR := "far_south_lot"
const IDS: Array[String] = [EAST, FAR]

func test_ground() -> String:
	var layout := LayoutSweep.lane_context()
	var lanes: Dictionary[Vector2i, bool] = layout.lane
	var targets: Dictionary[String, Vector2] = layout.targets
	for key: String in ["notice_board", "bram_bay"]:
		targets[key] = StationLayout.site_at(key)
	var posts: Array[Vector2] = []
	for road: StringName in RoadLamps.lamp_ids():
		posts.append_array(DrawnPosts.lamps(road))
	for sign: Dictionary in ExitSignposts.signs():
		posts.append(DrawnPosts.exit_sign(sign))
	for id: String in IDS:
		var box := Lots.ground(id)
		var clearance: Dictionary[Vector2i, String] = {}
		LayoutSweep._box(clearance, box.get_center(), box.size * 0.5, id)
		for cell: Vector2i in clearance:
			if lanes.has(cell): return "No turning room by %s at %s" % [id, cell]
		for label: String in targets:
			if box.grow(1.5).has_point(targets[label]): return "Blocked approach to " + label
		for post: Vector2 in posts:
			if box.grow(0.6).has_point(post): return "Post by %s at %s" % [id, post]
		for pick: String in Lots.ROWS[id].people:
			for shape: Rect2 in Lots.house_shapes(id, pick):
				if not box.encloses(shape): return "Digging next door can reach " + pick
		if StationLayout.site_at(id) != Lots.mailbox(id) or StationLayout.site_at(Lots.ROWS[id].place) != Lots.ROWS[id].errand:
			return "Wrong directions for " + id
		for world_seed: int in Old.SEEDS:
			for x: int in int(box.size.x / Terrain.CELL_M):
				for z: int in int(box.size.y / Terrain.CELL_M):
					var cell := Terrain.cell_at(box.position) + Vector2i(x, z)
					var why := Structures.bare_ground_problem(cell, world_seed)
					if not Lots.cells().has(cell) or why != Lots.KEEP:
						return "Seed %d at %s on %s was not reserved: %s" % [world_seed, cell, id, why]
			if box.grow(3).has_point(MapFillNear.telescope(world_seed)): return "Scope inside the lot."
	return ""

func test_old_book_opens_in_order() -> String:
	return Hill.Offers.new()._with(func() -> String:
		var setup := Hill.Offers.new()
		var farm := setup._farm()
		Hill.Offers._before_south(farm)
		farm.side_quests()
		var why := ""
		if farm.quest_state.has(EAST) or farm.quest_state.has(FAR): why = "Offered too soon."
		Hill.Offers._before_east(farm)
		farm.quests_known.assign(QuestEngine.all_ids())
		var save := setup._saved(farm)
		for id: String in IDS:
			save.side_state.erase(id)
			save.quests_known.erase(id)
		var loaded := setup._farm()
		why += loaded.farm_from_dict(save)
		loaded.update_quests_on_load()
		if loaded.side_state[EAST] != SideCase.EMPTY or not loaded.quest_state.has(EAST) or loaded.quest_state.has(FAR):
			why += "Missing east offer or both lots open on reload."
		Hill.Offers._done(loaded, EAST)
		loaded.side_quests()
		if not loaded.quest_state.has(FAR): why += "No far south offer."
		loaded.free()
		farm.free()
		return why)

func test_every_seed_has_one_match() -> String:
	var farm := Hill.Offers.new()._farm()
	var why := ""
	for id: String in IDS:
		var rule := SideCase.rules(id) as SideCase.LotQuest
		var positions := {}
		for world_seed: int in 200:
			farm.world_seed = world_seed
			var marks := rule.readings(farm)
			var matches := 0
			for i: int in 3:
				var right: bool = rule.judge(farm, {}, i + 1.0).right
				if right != (absi(marks[i] - marks[3]) <= (0 if id == EAST else 2)):
					why = "The numbers disagree with the answer."
				if right:
					positions[i] = true
					matches += 1
			if matches != 1: why = "%s seed %d gave %d matches." % [id, world_seed, matches]
		if positions.size() != 3: why = "Some positions never win."
	farm.free()
	return why

func test_bad_books() -> String:
	for id: String in IDS:
		var pick: String = Lots.ROWS[id].people.keys().front()
		for bad: Dictionary in [{"pick": "juna"}, {"stage": "picked", "value": 2.0}, {"found": 14},
				{"found": 8, "value": 1.0}, {"stage": "level", "found": 2, "value": 1.0},
				{"stage": "home", "wait_until": 1.5}, {"stage": "home", "value": 4.0}]:
			var row := {"stage": "pegs", "pick": pick, "wait_until": 1.0}.merged(bad, true)
			if SideCase.problem({id: row}, 1.0) == "": return "Accepted " + str(row)
	return ""

func test_dome_and_both_porches() -> String:
	var lots := Lots.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(lots)
	var why := ""
	for pick: String in ["wren", "tobias"]:
		lots._build(EAST, pick)
		var house := lots.get_node("east_lot/Home") as Lots.LotHouse
		if house.owner_figure.npc_id != pick or not house.has_node(Lots.ROWS[EAST].people[pick].porch):
			why = "Wrong owner or porch."
		var model := house.get_node("TealDome") as MeshInstance3D
		var bounds := model.global_transform * model.get_aabb()
		var foot := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
		if not foot.is_equal_approx(Lots.house_shapes(EAST)[0]): why = "Dome and solid differ."
		var lit := false
		for i: int in model.mesh.get_surface_count():
			if model.get_surface_override_material(i) == house.window: lit = true
		if not lit or house.shades.size() != (2 if pick == "tobias" else 0): why = "Missing light or parasols."
		for x: int in 33:
			for z: int in 33:
				var at := foot.position + Vector2(x, z) * 0.1
				var gap := house.global_position.y - Terrain.height(at, {}, true)
				if gap < -0.001 or gap > 0.6: why = "Base does not meet the grade at %s: %s" % [at, gap]
		house.free()
	lots.free()
	return why

func _offer(id: String) -> void:
	if id == EAST: Hill.Offers._before_east(GameState)
	else: Hill.Offers._before_far_south(GameState)
	GameState.side_quests()

func _answer(rule: SideCase.LotQuest, farm: Node, correct: bool) -> float:
	for i: int in 3:
		if rule.judge(farm, {}, i + 1.0).right == correct: return i + 1.0
	return 0.0

func test_guest_race_and_work() -> String:
	for id: String in IDS:
		var net := Old.Net.new()
		var why: String = net._play(_race.bind(net, id))
		if why != "": return why
	return ""

func _race(farm: Node, guest: Node, net: Old.Net, id: String) -> String:
	var other := net._join()
	if not other: return "No second guest."
	CoopSession.players.assign(net._host_end.players)
	if id == EAST: Hill.Offers._before_east(farm)
	else: Hill.Offers._before_far_south(farm)
	farm.side_quests()
	var rule := SideCase.rules(id) as SideCase.LotQuest
	for end: Node in [guest, other]:
		net._walk(end.commands.state.local_player_id, Lots.mailbox(id))
	for link: Dictionary in net._host_end._links.values():
		link.tokens = float(CoopSession.BURST)
	var a := net._request(guest, &"side_choose", [id, rule.picks("")[0]])
	var b := net._request(other, &"side_choose", [id, rule.picks("")[1]])
	if not net._both(func() -> bool: return a and b): return "Missing choice reply."
	if a[0].ok == b[0].ok or (b[0] if a[0].ok else a[0]).line != rule.CHANGED: return "Both choices stood."
	var job := "open" if a[0].ok else "play"
	if not net._ask(guest, &"side_step", [id, job]).ok: return "Guest could not start."
	var before: float = GameClock.elapsed_days
	var wrong := _answer(rule, farm, false)
	for press: int in 2:
		if net._ask(guest, &"side_answer", [id, wrong]).line != rule.hint(): return "Missing hint."
	if not is_equal_approx(GameClock.elapsed_days - before, 60.0 / 1440): return "Wrong charge."
	if rule.hint() not in rule.card(farm.side_state[id], false).lines: return "Hint lost on reopening."
	var issue := Old.new()._save(farm, "hint")
	if issue != "": return issue
	if not net._ask(guest, &"side_answer", [id, _answer(rule, farm, true)]).ok: return "Right answer refused."
	if net._ask(guest, &"side_step", [id, "talk"]).ok: return "Remote parcel."
	net._walk(guest.commands.state.local_player_id, Lots.ROWS[id].errand)
	if not net._ask(guest, &"side_step", [id, "talk"]).ok: return "Guest could not fetch."
	net._walk(guest.commands.state.local_player_id, Lots.mailbox(id))
	if not net._ask(guest, &"side_step", [id, "serve"]).ok: return "Guest could not deliver."
	return "" if farm.side_state[id].stage == "waiting" else "No builders."

func test_lost_reply_on_both_jobs() -> String:
	for id: String in IDS:
		var keys := preload("res://tests/test_side_card_ui.gd").new()
		var why: String = await keys._run(Old.new()._guest_card.bind(keys, id))
		if why != "": return why
	return ""

func test_both_choices_from_letters_to_reload() -> String:
	for id: String in IDS:
		for pick: String in Lots.ROWS[id].people:
			var why: String = await Hill.Ground.new()._on_the_farm(_build.bind(id, pick), _offer.bind(id))
			if why != "": return pick + " " + why
	return ""

func _build(world: RefCounted, farm: Node, id: String, pick: String) -> String:
	var lots: Lots = farm._lots
	var site: Node3D = lots.get_node(id)
	var center: Vector2 = Lots.ROWS[id].center
	var rule := SideCase.rules(id) as SideCase.LotQuest
	await world._stand(Lots.mailbox(id))
	if farm.verb_target().get("lot") != id: return "No mailbox."
	if not GameState.side_choose(id, pick).ok: return "Choice refused."
	if not GameState.side_step(id, rule.actions(pick).keys().front()).ok: return "Job refused."
	if not GameState.side_answer(id, _answer(rule, GameState, true)).ok: return "Answer refused."
	await world._stand(Lots.ROWS[id].errand)
	if farm.verb_target().get("lot") != id or not GameState.side_step(id, "talk").ok: return "No parcel."
	await world._stand(Lots.mailbox(id))
	if not GameState.side_step(id, "serve").ok: return "Could not deliver."
	var row: Dictionary = GameState.side_state[id]
	if Lots.due(GameState, id, row) or site.has_node("Home"): return "Built before sleep."
	await world._park(farm, center)
	await world._stand(center + Vector2(0, 7))
	GameClock.elapsed_days += 1
	var cell := Terrain.cell_at(center)
	GameState.structures[cell] = {"kind": "wind_wall_long", "rot": 0}
	lots.refresh()
	if lots.pending.has(id) or not GameState.structures.has(cell) or "Pick" not in lots._describe(row, id, false).notice:
		return "Old wall ignored."
	GameState.structures.erase(cell)
	GameState.dug[cell] = 1
	lots.refresh()
	if lots.pending.has(id) or not GameState.dug.has(cell) or "Fill" not in lots._describe(row, id, false).notice:
		return "Hole ignored."
	if GameState.fill(Vector3i(cell.x, 0, cell.y)) != "": return "Cannot fill."
	await Old.new()._settle(world, lots)
	if site.has_node("Home") or "rover" not in lots._describe(row, id, false).notice: return "Parked rover ignored."
	await world._park(farm, center + Vector2(0, 10))
	await Old.new()._settle(world, lots)
	if row.stage != "home" or not site.has_node("Home") or not QuestEngine.is_done(GameState, id):
		return "No building on clear ground."
	var spot := center + (Lots.NEIGHBOR + Vector2(0, 1.2) if id == EAST else Vector2(0, 2.6))
	await world._stand(spot)
	for guest: bool in [false, true]:
		site.get_node("Home").free()
		FarmCommands.guest = guest
		GameState.farm_loaded.emit()
		await Old.new()._settle(world, lots)
		FarmCommands.guest = false
		if not site.has_node("Home") or site.get_node("Home").get_meta("owner_id") != pick:
			return "Building missing on reload."
	await world._frames(3)
	await world._stand(spot)
	await Old.new()._settle(world, lots)
	var person: Dictionary = Lots.ROWS[id].people[pick]
	var seen: Array[String] = []
	for day: int in (3 if id == EAST else 6):
		var target: Dictionary = farm.verb_target()
		if target.get("lot") != id: return "No visitor prompt at %s: %s" % [spot, target]
		var camera: Camera3D = farm._world_camera
		var screen := camera.unproject_position(target.at)
		var ray := PhysicsRayQueryParameters3D.create(camera.project_ray_origin(screen), target.at, 1)
		if not lots.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return "Hidden prompt."
		if id == EAST:
			if target.verb != "Talk to " + person.name: return "Wrong talk prompt."
			seen.append(target.said)
		else:
			lots.open(target)
			await world._frames()
			var page := Hill._card(lots)
			if not page or target.verb != person.verb: return "No page or cup."
			var walker := lots.own_walker.call() as Walker
			if not walker: return "No walker."
			if pick == "nook" and not walker.model.is_seated(): return "Still standing."
			if pick == "tea" and not site.get_node("Home/Cup").visible: return "No tea."
			var line: String = page._said.front()
			page.free()
			if RoverController.input_blocked or walker.model.is_seated(): return "Still seated or blocked."
			FarmCommands.guest = true
			var same: bool = PlayerText.glue(lots._describe(row, id, false).lines.front()) == line
			FarmCommands.guest = false
			if not same: return "Guest got a different page."
			seen.append(line)
		if seen.count(seen.back()) > 1: return "Repeated a day."
		GameClock.elapsed_days += 1
	if id == EAST and ("Juna Tack" not in " ".join(seen) or "postcard" not in " ".join(seen)):
		return "Missing neighbor or postcard."
	return Old.new()._save(GameState, "home")

func test_cards_beside_phone() -> String:
	for size: float in [1.0, 1.25]:
		var why: String = await Old.TextSize.new()._on_a_farm(size, _cards)
		if why != "": return str(size) + " " + why
	return ""

func _cards(holder: Node) -> String:
	var root := holder.get_tree().root
	var old_size := root.size
	root.size = Vector2i(1280, 720)
	var old_rows: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	var farm := (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	holder.add_child(farm)
	var away := GameSettings.put_away()
	var why := ""
	for id: String in IDS:
		var rule := SideCase.rules(id) as SideCase.LotQuest
		var row: Dictionary = GameState.side_state[id]
		var page := SideCardUI.new()
		page.quest = id
		page.describe = rule.card.bind(false)
		farm.add_child(page)
		for stage: String in ["", "picked", "pegs", "level"]:
			row.stage = stage
			if stage != "": row.pick = rule.picks("").back()
			GameState.side_changed.emit()
			for put_away: bool in [false, true]:
				if GameSettings.put_away() != put_away: GameSettings.toggle_phone()
				for frame: int in 5: await holder.get_tree().process_frame
				var panel := page._shell.panel.get_global_rect()
				if not root.get_visible_rect().encloses(panel): why = "Clipped " + stage
				if not put_away and panel.end.x > Old.new()._phone_left(farm.get("_hud")) - 16:
					why = "Under phone " + stage
				if stage == "":
					if not page._actions.get_child(0).has_focus(): why = "Unsafe letters."
				elif not page._again.has_focus():
					why = "Unsafe focus " + stage
				if stage == "pegs":
					if not page._gauge or page._actions.get_child_count() != 3: why = "Missing job."
					if id == EAST and page._gauge.lean <= 0: why = "Door starts upright."
					if id == FAR and page._gauge.reading.target != rule.readings(GameState).back(): why = "Wrong meter."
			if stage == "level" and id == EAST:
				GameSettings.bus().reduced_effects_changed.emit(true)
				if page._gauge.lean != 0: why = "Door is still leaning."
				GameSettings.bus().reduced_effects_changed.emit(GameSettings.reduced_effects())
		page.free()
	if GameSettings.put_away() != away: GameSettings.toggle_phone()
	farm.free()
	GameState.side_state = old_rows
	root.size = old_size
	return why
