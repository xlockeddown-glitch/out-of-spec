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

# The title already warns what a wrong answer costs, so the lines under it don't say it again.
func test_the_cost_is_said_once() -> String:
	for id: String in Lots.ROWS:
		var rule := SideCase.rules(id) as SideCase.LotQuest
		var card: Dictionary = rule.card({"stage": "pegs", "pick": rule.picks("")[0], "found": 0}, true)
		# Nothing on the south lot can be answered wrong, so it must not warn.
		if (SideCase.words("cost") in SideCase.titled(card.title, card).replace("\u00a0", " ")) != (id != "south_lot"):
			return "Wrong warning in the title of %s." % id
		for line: String in card.lines:
			if "mistake" in line.to_lower():
				return "%s warns twice: %s" % [id, line]
	return ""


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
	var garden := site.get_node_or_null("Garden") as MeshInstance3D
	if not garden or not garden.visible: return "No garden on the open lot."
	var signed := garden.mesh
	await world._park(farm, center)
	lots._process(RoadLamps.POLL_S)
	if garden.visible: return "The garden covered a parked rover."
	await world._park(farm, center + Vector2(0, 10))
	lots._process(RoadLamps.POLL_S)
	if not garden.visible: return "The garden stayed hidden after the rover left."
	await world._stand(Lots.mailbox(id))
	if farm.verb_target().get("lot") != id: return "No mailbox."
	if not GameState.side_choose(id, pick).ok: return "Choice refused."
	if not garden.visible or farm.verb_target().get("lot") != id: return "Choosing a neighbor took the garden or the prompt."
	if garden.mesh == signed: return "The sign still says the lot is open."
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
			var due_line: String = Lots.talk_line(id, person.lines, int(GameState.side_state[id].wait_until))
			if not String(target.said).begins_with(due_line.get_slice("{", 0)): return "The visitor said another day's line."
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

## What `made` gives on a farm with no lots, as every farm was before them.
func _without_lots(made: Callable) -> Variant:
	var kept: Dictionary[Vector2i, bool] = Lots.cells().duplicate()
	Lots._cells.clear()
	Lots._cells[Vector2i(9999, 9999)] = true
	OrePocket.reset()
	var out: Variant = made.call()
	Lots._cells.assign(kept)
	OrePocket.reset()
	return out

func _lot_of(cell: Vector2i) -> String:
	for id: String in Lots.ROWS:
		if Lots.ground(id).has_point((Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M): return id
	return ""

func _bad_ground(cell: Vector2i, world_seed: int) -> String:
	if _lot_of(cell) != "": return "a lot"
	if Fishing.on_bench(cell): return "the rod bench"
	if not Terrain.in_old_land(cell): return "new land"
	if not ReferenceBlock.at(world_seed, cell).is_empty(): return "a block"
	var why := Terrain.dig_problem(cell, {}, world_seed, {}, true)
	return why if why != "" else Structures.site_problem(cell, world_seed)

func test_only_pockets_under_lots_move() -> String:
	var before: Dictionary = _without_lots(func() -> Dictionary:
		var out := {}
		for world_seed: int in range(1, 1501):
			out[world_seed] = OrePocket.cells(world_seed).duplicate()
		return out)
	var lots := {}
	for world_seed: int in before:
		var now := OrePocket.cells(world_seed).duplicate()
		for i: int in OrePocket.COUNT:
			var from: Vector2i = before[world_seed][i]
			var id := _lot_of(from)
			if id == "":
				if now[i] != from: return "Seed %d: a pocket clear of the lots moved." % world_seed
				continue
			lots[id] = true
			var why := _bad_ground(now[i], world_seed)
			if why != "": return "Seed %d: a pocket moved to %s, %s." % [world_seed, now[i], why]
			if now.count(now[i]) != 1 or now[i] in before[world_seed]: return "Seed %d: two pockets in one place." % world_seed
			if OrePocket.moved(world_seed).get(from) != now[i]: return "The move was not kept."
			OrePocket.reset()
			if OrePocket.cells(world_seed) != now: return "Another draw gave another place."
	return "" if lots.size() == Lots.ROWS.size() else "Only tried " + str(lots.keys())

func test_regrown_pockets_keep_off_lots() -> String:
	var none: Dictionary = {}
	var draw := func() -> Dictionary:
		var out := {}
		for world_seed: int in range(1, 201):
			var extra: Array[Vector2i] = []
			for turn: int in 20:
				out[[world_seed, turn]] = OrePocket.replacement(world_seed, Vector2i(3, 4), none, none, extra)
				extra.append(Vector2i(5000 + turn, 0))
		return out
	var before: Dictionary = _without_lots(draw)
	var now: Dictionary = draw.call()
	var lots := {}
	for key: Array in now:
		var id := _lot_of(before[key])
		if id != "":
			lots[id] = true
			var why := _bad_ground(now[key], key[0])
			if why != "" or now[key] in OrePocket.cells(key[0]): return "%s grew at %s: %s" % [key, now[key], why]
		elif now[key] != before[key] and before[key] not in OrePocket.moved(key[0]).values():
			return "%s grew somewhere else for no reason." % [key]
	return "" if lots.size() == Lots.ROWS.size() else "Only tried " + str(lots.keys())

func test_moved_ore_on_farms() -> String:
	var farm := Hill.Offers.new()._farm()
	var why := ""
	var tried := {}
	for world_seed: int in range(1, 1200):
		var moved := OrePocket.moved(world_seed).duplicate()
		if moved.is_empty() or tried.has(_lot_of(moved.keys()[0])): continue
		var from: Vector2i = moved.keys()[0]
		var to: Vector2i = moved[from]
		tried[_lot_of(from)] = true
		farm.set_world_seed(world_seed)
		for part: Dictionary in [farm.dug, farm.stone_pieces, farm.structures, farm.found_pockets, farm.pocket_pending]: part.clear()
		farm.new_pockets.clear()
		# The survey points where the dig works, and it pays once.
		var middle := (Vector2(to) + Vector2.ONE * 0.5) * Terrain.CELL_M
		if OrePocket.nearest(world_seed, farm.found_pockets, middle) != middle: why = "The survey points elsewhere."
		var ore: int = farm.crystal_ore
		if farm.is_live_pocket(from) or farm.dig(Vector3i(to.x, 0, to.y)) != "" or farm.crystal_ore != ore + OrePocket.ORE:
			why = "Seed %d: no ore at %s: %s" % [world_seed, to, farm.dig_problem(to)]
		# A farm that dug it before the lots came.
		farm.dug.clear()
		farm.found_pockets.clear()
		farm.found_pockets[from] = true
		farm.pocket_pending.clear()
		farm.pocket_pending[from] = 99999
		ore = farm.crystal_ore
		RiverSave.settle(farm)
		if farm.is_live_pocket(to) or farm.crystal_ore != ore: why = "A dug pocket came back."
		if RiverSave._settle_lot_pockets(farm) != 0: why = "Settled twice."
		# One grown under a lot keeps its place in the list.
		farm.found_pockets[Vector2i(1, 1)] = true
		farm.found_pockets[Vector2i(1, 2)] = true
		farm.pocket_pending.clear()
		var grown: Array[Vector2i] = [from, Vector2i(30, 30)]
		farm.found_pockets.erase(from)
		farm.new_pockets.assign(grown)
		RiverSave.settle(farm)
		if farm.new_pockets.size() != 2 or farm.new_pockets[1] != grown[1] or _bad_ground(farm.new_pockets[0], world_seed) != "":
			why = "Ore stayed under a lot: %s" % [farm.new_pockets]
		# One grown where the moved pocket now lies makes way, also when the moved one was dug before.
		for dug_before: bool in [false, true]:
			farm.found_pockets.erase(from)
			farm.found_pockets.erase(to)
			if dug_before: farm.found_pockets[from] = true
			grown.assign([to, Vector2i(30, 30)])
			farm.new_pockets.assign(grown)
			RiverSave.settle(farm)
			var now: Vector2i = farm.new_pockets[0]
			if farm.new_pockets.size() != 2 or now == to or farm.found_pockets.has(now) or not farm.is_live_pocket(now) or farm.is_live_pocket(to) == dug_before:
				why = "Two pockets lie at %s: %s" % [to, farm.new_pockets]
		if why != "": break
	farm.free()
	if why == "" and tried.size() != Lots.ROWS.size(): why = "Only tried " + str(tried.keys())
	return why

func test_daily_lines_start_by_seed() -> String:
	var old_seed: int = GameState.world_seed
	var old_day: float = GameClock.elapsed_days
	var lots := Lots.new()
	var why := ""
	for id: String in Lots.ROWS:
		for pick: String in Lots.ROWS[id].people:
			var lines: Array = Lots.ROWS[id].people[pick].lines
			var firsts := {}
			for world_seed: int in range(1, 61):
				GameState.world_seed = world_seed
				var first := Lots.first_line(id, lines.size())
				firsts[first] = true
				GameClock.elapsed_days = 0.5
				var since := GameClock.get_day_index()
				if Lots.talk_line(id, lines, since) != lines[first if id in IDS else 0]: why = "%s's talk forgot the seed." % pick
				GameClock.elapsed_days = 1.5
				if Lots.talk_line(id, lines, since) != lines[((first if id in IDS else 0) + 1) % lines.size()]:
					why = "%s's talk skipped a line." % pick
				if id != FAR: continue
				var row := {"stage": "home", "pick": pick, "wait_until": 1.0, "found": 0, "value": 0.0}
				var seen := {}
				for day: int in lines.size():
					GameClock.elapsed_days = float(day) + 0.5
					var line: String = lots._describe(row, id, false).lines[0]
					FarmCommands.guest = true
					if lots._describe(row, id, false).lines != [line]: why = "A guest reads another entry."
					FarmCommands.guest = false
					seen[line] = true
				if seen.size() != lines.size(): why = "An entry came twice in one round."
				GameClock.elapsed_days = 0.5
				if lots._describe(row, id, false).lines != [lines[posmod(GameClock.get_day_index() - 1 + first, lines.size())]]:
					why = "The page forgot the seed."
			if firsts.size() != (lines.size() if id in IDS else 1): why = "%s starts at %s" % [pick, firsts.keys()]
	lots.free()
	GameState.world_seed = old_seed
	GameClock.elapsed_days = old_day
	return why

func test_no_resident_waits_for_coffee() -> String:
	var casts: Array[String] = []
	for id: String in Lots.ROWS:
		for person: Dictionary in Lots.ROWS[id].people.values():
			if person.has("cast"): casts.append(person.cast)
	var kinds := {}
	for pick: String in Lots.ROWS[EAST].people:
		var cast: String = Lots.ROWS[EAST].people[pick].cast
		for stop: String in CoffeeTruckQueue.PLACES:
			for day: int in 200:
				var before := CoffeeTruckQueue.who(stop, day)
				var now := CoffeeTruckQueue.without(before, cast)
				var clash := before.any(func(one: Dictionary) -> bool: return one.id == cast)
				if not clash:
					if now != before: return "The queue changed for nobody."
					continue
				kinds[now.size() == before.size()] = true
				var families := {}
				var places := {}
				for one: Dictionary in now:
					families[one.id.left(-2)] = true
					places[one.place] = true
					if one not in before and one.id in casts: return "%s became another resident, %s" % [cast, one.id]
					if one.id == cast: return "%s is in two places." % cast
				if families.size() != now.size() or places.size() != now.size(): return "Two of one person."
				if now.size() < before.size() - 1: return "Too many left."
	if kinds.size() != 2: return "Never tried both a stand-in and an empty place."
	var crew := preload("res://tests/test_coffee_people.gd").new()
	return crew._at_stop("market_square", 0.8, _queue_at_home.bind(crew, casts))

func _queue_at_home(view: CoffeeTruckView, _spots: Array[Vector3], crew: RefCounted, casts: Array[String]) -> String:
	var old: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	var day := 10
	while not CoffeeTruckQueue.who("east_post", day).any(func(one: Dictionary) -> bool: return one.id == "cust_elder_b"): day += 1
	crew._move_to(view, "east_post", day)
	var why := "" if view._queue._people.any(func(one: Dictionary) -> bool: return one.id == "cust_elder_b") else "Tobias's double never came."
	GameState.side_state[EAST].merge({"stage": "home", "pick": "tobias", "wait_until": 1.0}, true)
	for i: int in 12: view.sync(0.1)
	var before := CoffeeTruckQueue.who("east_post", day)
	for one: Dictionary in view._queue._people:
		if one.id in casts and not before.any(func(who: Dictionary) -> bool: return who.id == one.id and who.id != "cust_elder_b"):
			why = "%s waits for coffee and is at home." % one.id
	GameState.side_state = old
	return why

func test_page_redrawn_before_the_reply_is_lost() -> String:
	for id: String in ["west_lot", EAST, FAR]:
		var keys := preload("res://tests/test_side_card_ui.gd").new()
		var why: String = await keys._run(_redrawn.bind(keys, id))
		if why != "": return id + " " + why
	return ""

func _redrawn(keys: RefCounted, id: String) -> String:
	keys.page.free()
	var rule := SideCase.rules(id) as SideCase.LotQuest
	var row: Dictionary = GameState.side_state[id]
	row.merge({"stage": "pegs", "pick": rule.picks("").front(), "wait_until": 1.0}, true)
	var page := SideCardUI.new()
	keys.page = page
	page.quest = id
	page.describe = rule.card.bind(false)
	keys.root.add_child(page)
	var tree: SceneTree = keys.root.get_tree()
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
		# The host's book comes first, then the reply is lost.
		row.merge({"stage": "level", "value": _answer(rule, GameState, true)}, true)
		GameState.side_changed.emit()
		await tree.process_frame
		return null
	for frame: int in 4: await tree.process_frame
	page._hold_until = 0
	(page._actions.get_child(0) as Button).pressed.emit()
	for frame: int in 4: await tree.process_frame
	if page._shown.is_empty() or page._shown[0] != "level": return "The page was not redrawn."
	if page._shell.note.text != page._notice: return "Still says: " + page._shell.note.text
	for button: Button in page._actions.get_children():
		if button.disabled or "waiting" in button.text: return "The new page is held."
	return ""
