extends RefCounted

const Lots := preload("res://scripts/world/empty_lots.gd")
const ORIGINAL: Array[String] = ["west_lot", "south_lot"]
const SEEDS: Array[int] = [0, 1, 7, 42, 99, 357, 765, 1234, 424242]


## Waits for a published pose, a lot check or a finished build.
func _until_ready(tree: SceneTree, ready: Callable) -> bool:
	var deadline: SceneTreeTimer = tree.create_timer(2.0)
	while deadline.time_left > 0.0:
		if bool(ready.call()):
			return true
		await tree.physics_frame
	return false

func test_clear_ground() -> String:
	var lanes := BigScatter.lane_cells().duplicate()
	lanes.merge(BigScatter.branch_cells())
	for world_seed: int in SEEDS:
		for cell: Vector2i in Lots.cells():
			var why := Structures.bare_ground_problem(cell, world_seed)
			if why != Lots.keep_text(cell) or lanes.has(cell):
				return "Seed %d at %s has a lane or obstruction %s" % [world_seed, cell, why]
			if Structures.problem(cell, "fence", 0, {}, {}, [], {}, world_seed, [], 99) != Lots.keep_text(cell):
				return "Fence allowed at %s" % cell
			if GameState.dig_problem(cell) != Lots.keep_text(cell) or StonePieces.problem(cell, StonePieces.PAD, {}, [], {}, world_seed) != Lots.keep_text(cell):
				return "Digging or paving allowed at %s" % cell
	for box: Rect2 in Lots.footprints().values():
		var low := INF
		var high := -INF
		for x: int in 33:
			for z: int in 33:
				var at := box.position + Vector2(x, z) * box.size / 32.0
				if DrawnPaths.on_drawn_path(at, 0.25): return "Footpath at %s" % at
				var height := Terrain.height(at, {}, true)
				low = minf(low, height)
				high = maxf(high, height)
		# The circus tank is round and its wall goes into the ground: test_circus_tank checks the height along it.
		# The east house sits on a raised base. Check its full depth in test_more_lots.
		var limit := 1.3 if box == Lots.ground("east_lot") else (INF if box == CircusFront.footprint() else 0.4)
		if high - low > limit: return "Ground too uneven at %s" % box
		for key: String in NpcRounds.ids():
			var points := NpcRounds.route_points(key)
			for i: int in points.size():
				var to: Dictionary = points[(i + 1) % points.size()]
				if points[i].zone == NpcRounds.FARM and to.zone == NpcRounds.FARM:
					for k: int in 1001:
						if box.grow(0.5).has_point(points[i].at.lerp(to.at, k / 1000.0)):
							return key + " walks through a lot."
	return ""

const Hill := preload("res://tests/test_hill_breathes.gd")
const Net := preload("res://tests/test_claim_coop.gd")
const Lot := preload("res://scripts/quest/lot_quest.gd")
const Jobs := preload("res://tests/test_hand_work.gd")
const HOST := GameState.HOST_PLAYER_ID

func _offer(farm: Node, id: String = "west_lot") -> void:
	if id == "south_lot": Hill.Offers._before_south(farm)
	else: Hill.Offers._before_west(farm)
	farm.side_quests()

func _save(farm: Node, stage: String) -> String:
	var copy: Node = Hill.Offers.new()._farm()
	var why: String = copy.farm_from_dict(Hill.Offers.new()._saved(farm))
	if copy.side_state != farm.side_state: why += " Lost progress at " + stage
	copy.free()
	return why

func test_letters_choice_and_footing() -> String:
	for id: String in ORIGINAL:
		var why: String = Hill.First.new()._with_farm(_play.bind(id))
		if why != "": return why
	return ""

func _play(farm: Node, walkers: Node, id: String) -> String:
	var rule := SideCase.rules(id) as SideCase.LotQuest
	var names := rule.picks("")
	Hill._stand(walkers, HOST, Lots.mailbox(id))
	if farm.side_choose(id, names[0]).ok: return "Ungated letters."
	_offer(farm, id)
	if rule.card(farm.side_state[id], false).choices.keys() != ["later", names[0], names[1]]:
		return "Wrong letters."
	for task: Array in [["choose", names[0], "picked"], ["step", "talk", "picked"], ["step", "play", "pegs"]]:
		var reply := SideCase.act(farm, HOST, id, task[0], task[1])
		if not reply.ok or farm.side_state[id].stage != task[2]: return str([task, reply])
		var issue := _save(farm, task[2])
		if issue != "": return issue
	if farm.side_step(id, "serve").ok or farm.side_choose(id, names[0]).ok or farm.side_state[id].pick != names[1]:
		return "Changed the pick after starting work."
	if id == "south_lot":
		var ditch := _cross(farm)
		return ditch if ditch != "" else _deliver(farm, walkers, id)
	var marks := rule.readings(farm)
	var bad := float(marks.find(marks.back()) + 1)
	var before: float = GameClock.elapsed_days
	for press: int in 2:
		if farm.side_answer(id, bad).line != rule.HINT: return "Missing hint."
	if not is_equal_approx(GameClock.elapsed_days - before, 60.0 / 1440): return "Charged twice."
	if rule.HINT not in rule.card(farm.side_state[id], false).lines: return "Lost hint."
	var why := _save(farm, "hint")
	if why != "": return why
	for n: int in 3:
		if marks[n] != marks.back() and not farm.side_answer(id, float(n + 1)).ok: return "Right peg refused."
	return _deliver(farm, walkers, id)

func _deliver(farm: Node, walkers: Node, id: String) -> String:
	var why := _save(farm, "level")
	if why != "": return why
	if farm.side_step(id, "talk").ok: return "Picked up the parcel at home."
	Hill._stand(walkers, HOST, Lots.ROWS[id].errand)
	if not farm.side_step(id, "talk").ok: return "Parcel refused."
	why = _save(farm, "carrying")
	if why != "": return why
	Hill._stand(walkers, HOST, Lots.mailbox(id))
	if not farm.side_step(id, "serve").ok: return "Delivery refused."
	var row: Dictionary = farm.side_state[id]
	if row.stage != "waiting" or Lots.due(farm, id, row): return "LotHouse due without sleep."
	GameClock.elapsed_days -= 2
	if Lots.due(farm, id, row): return "Clock turned back."
	GameClock.elapsed_days += 5
	if not Lots.due(farm, id, row): return "Missed a morning."
	return _save(farm, "waiting")

## Alone: the tape on a peg, then both planks, in that order and no other.
func _cross(farm: Node) -> String:
	const ID := "south_lot"
	var row: Dictionary = farm.side_state[ID]
	for early: int in [0, 1, 9, Lot.READ, Lot.LONG, Lot.SHORT]:
		if farm.side_read(ID, early).ok: return "Did %d before measuring." % early
	if farm.side_answer(ID, 1.0).ok: return "The south lot still asks for a peg."
	var page := (SideCase.rules(ID) as SideCase.LotQuest).card(row, false)
	if page.choices.keys() != [Lot.PEG] or page.lines != [_word("ditch")]: return "Alone, the page says %s." % [page]
	if not farm.side_read(ID, Lot.PEG).ok: return "Could not hook the tape on a peg."
	if farm.side_read(ID, Lot.SHORT).ok: return "The short plank went first."
	for thing: int in [Lot.LONG, Lot.SHORT]:
		if farm.side_state[ID].stage != "pegs": return "Left the ditch early."
		var why := _save(farm, "plank %d" % thing)
		if why != "": return why
		if not farm.side_read(ID, thing).ok: return "Plank %d refused." % thing
	return "" if farm.side_state[ID].stage == "level" else "The cart is not over."

func _word(key: String) -> String:
	return DataManager.get_value(&"side_quests", "quests/south_lot/" + key)

## The width on the page is the one the planks have to cover. Too short says so, too far drops the plank.
func test_planks_cover_the_ditch() -> String:
	var held: Dictionary = GameState.side_state
	var world_seed: int = GameState.world_seed
	GameState.side_state = SideCase.clean()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var rule := SideCase.rules("south_lot") as SideCase.LotQuest
	var widths := {}
	var why := ""
	for try_seed: int in 60:
		GameState.world_seed = try_seed
		var wide := Lot.ditch_cm(GameState)
		widths[wide] = true
		for second: int in 2:
			var row: Dictionary = SideCase.EMPTY.merged({"stage": "pegs", "pick": "ida", "wait_until": 1.0,
				"found": 1 << Lot.PEG | (1 << Lot.LONG) * second}, true)
			var page := rule.card(row, false)
			var job: Dictionary = page.bench
			if not page.lines[0].contains("%d cm wide" % wide) or not page.lines[1].contains("%d cm long" % job.top):
				why = "The page says %s." % [page.lines]
			if job.from < wide + 20 or job.to > job.top - 20 or job.to - job.from < 20: why = "No room to stop: %s." % [job]
			if job.read != Lot.LONG + second: why = "The wrong plank goes over."
			if try_seed: continue
			var card := Jobs.Page.new()
			card.quest = "south_lot"
			card.describe = func(_row: Dictionary) -> Dictionary: return page
			root.add_child(card)
			var work := Jobs.of(card)
			var mode := MinigameSettings.mode()
			MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
			for stop: Array in [[wide - 5.0, "low"], [job.to + 4.0, "high"]]:
				while work.value < stop[0]: work.tick(0.02, true)
				work.tick(0.02, false)
				if card._shell.note.text != PlayerText.glue(_word(stop[1])) or work._done:
					why = "Let go at %s, and the page says '%s'." % [stop[0], card._shell.note.text]
			if work.value != 0.0: why = "The plank stays in the ditch."
			while work.value < wide + 30.0: work.tick(0.02, true)
			work.tick(0.02, false)
			if not work._done: why = "A plank that reaches far enough does not count."
			MinigameSettings.set_mode(mode)
			card.free()
	if why == "" and widths.size() < 5: why = "Every farm has the same ditch."
	GameState.world_seed = world_seed
	GameState.side_state = held
	return why

## One holds the far end and the other reads. Whoever holds can't read it, and left alone can still go on.
func test_two_players_measure_the_ditch() -> String:
	var net := Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		const ID := "south_lot"
		_offer(farm, ID)
		var who: String = guest.commands.state.local_player_id
		var copy: Node = guest.commands.state
		farm.side_state[ID].merge({"stage": "pegs", "pick": "ida", "wait_until": 1.0, "by": HOST}, true)
		for walker: String in [HOST, who]: net._walk(walker, Lots.mailbox(ID))
		net._host_sync.send_farm()
		var same := func() -> bool: return copy.side_state[ID] == farm.side_state[ID]
		if not net._both(same): return "The guest has an old page."
		var rule := SideCase.rules(ID) as SideCase.LotQuest
		if rule.card(farm.side_state[ID], false).choices.keys() != [Lot.HELD]: return "With two players nobody is asked to hold the tape."
		if farm.side_read(ID, Lot.PEG).ok: return "Hooked the tape on a peg with a friend standing there."
		var hold: Variant = net._ask(guest, &"side_read", [ID, Lot.HELD])
		if not hold is Dictionary or not hold.ok or farm.side_state[ID].by != who: return "The guest can't hold the tape: %s" % [hold]
		if not net._both(same): return "The guest does not see the tape."
		var alone: Variant = net._ask(guest, &"side_read", [ID, Lot.READ])
		if not alone is Dictionary or alone.ok: return "The guest holds one end and reads the other."
		var row: Dictionary = farm.side_state[ID]
		if rule.card(row, false).choices.keys() != [Lot.READ]: return "The friend is not asked to read."
		if rule.card(row.merged({"by": GameState.local_player_id}, true), false).choices.keys() != [Lot.PEG]: return "The holder is stuck without the friend."
		var before := row.duplicate()
		if not farm.side_read(ID, Lot.READ).ok: return "The friend can't read the tape."
		farm.side_state[ID] = before
		net._host_sync.send_farm()
		net._both(same)
		for thing: int in [Lot.PEG, Lot.LONG, Lot.SHORT]:
			var reply: Variant = net._ask(guest, &"side_read", [ID, thing])
			if not reply is Dictionary or not reply.ok: return "The guest is refused at %d: %s" % [thing, reply]
			if not net._both(same): return "The guest does not see plank %d." % thing
		return "" if copy.side_state[ID].stage == "level" else "The guest's planks did not get the cart over.")

## Saves from when the south lot had pegs: with none, one or two wrong pegs, and after the right one.
func test_south_save_from_before_the_ditch() -> String:
	return Hill.First.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		const ID := "south_lot"
		_offer(farm, ID)
		for old: Dictionary in [{}, {"found": 2, "value": 1.0}, {"found": 10, "value": 3.0}, {"stage": "level", "found": 4, "value": 1.0}]:
			Hill._stand(walkers, HOST, Lots.mailbox(ID))
			farm.side_state[ID] = SideCase.EMPTY.merged({"stage": "pegs", "pick": "ida", "wait_until": 1.0}, true).merged(old, true)
			var why := _save(farm, str(old))
			if why == "" and farm.side_state[ID].stage == "pegs": why = _cross(farm)
			if why == "": why = _deliver(farm, walkers, ID)
			if why != "": return "%s: %s" % [old, why]
		for bad: Dictionary in [{"stage": "picked", "found": 16}, {"found": 1}, {"found": 512}]:
			if SideCase.problem({ID: {"stage": "pegs", "pick": "ida", "wait_until": 1.0}.merged(bad, true)}, 0.0) == "": return "Accepted %s." % bad
		if SideCase.problem({"west_lot": {"stage": "pegs", "pick": "juna", "wait_until": 1.0, "found": 16}}, 0.0) == "": return "West has a ditch."
		return "")

## The ditch is there while the cart has to get over it. Each plank lies across it once it has been pushed over.
func test_ditch_and_planks_on_the_lot() -> String:
	var held: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	var lots := Lots.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(lots)
	var why := ""
	for look: Array in [["picked", 0, -1], ["pegs", 0, 0], ["pegs", 1 << Lot.PEG | 1 << Lot.LONG, 1], ["level", 4, 2], ["waiting", 496, 2], ["home", 496, -1]]:
		GameState.side_state.south_lot.merge({"stage": look[0], "found": look[1], "pick": "ida"}, true)
		lots.refresh()
		var ditch := lots.get_node_or_null("south_lot/Ditch") as Node3D
		var planks := -1 if ditch == null or not ditch.visible else 0
		if planks == 0:
			for plank: Node3D in ditch.get_children(): planks += int(plank.visible)
			var box := ditch.transform * (ditch as MeshInstance3D).get_aabb()
			if not Lots.ground("south_lot").encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)): why = "The ditch extends past the lot."
		if planks != look[2]: why = "At %s the lot shows %d planks." % [look, planks]
	lots.free()
	GameState.side_state = held
	return why

func test_one_wrong_peg() -> String:
	var farm: Node = Hill.Offers.new()._farm()
	for world_seed: int in 120:
		farm.world_seed = world_seed
		var seen: Array[int] = []
		for id: String in ["west_lot"]:
			var rule := SideCase.rules(id) as SideCase.LotQuest
			var marks := rule.readings(farm)
			for i: int in 3:
				if rule.judge(farm, {}, float(i + 1)).right: seen.append(i)
			if marks.count(marks.back()) != 3:
				farm.free()
				return "Ambiguous readings."
		if seen.size() != 1:
			farm.free()
			return "Wrong peg count."
	farm.free()
	return ""

func test_guest_race_and_join() -> String:
	var net := Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var other: Node = net._join()
		if not other: return "Missing second guest."
		CoopSession.players.assign(net._host_end.players)
		_offer(farm)
		for end: Node in [guest, other]:
			net._walk(end.commands.state.local_player_id, Lots.mailbox("west_lot"))
		for link: Dictionary in net._host_end._links.values():
			link.tokens = float(CoopSession.BURST)
		var a: Array = net._request(guest, &"side_choose", ["west_lot", "juna"])
		var b: Array = net._request(other, &"side_choose", ["west_lot", "oswin"])
		if not net._both(func() -> bool: return a and b): return "No reply."
		if a[0].ok == b[0].ok or (b[0] if a[0].ok else a[0]).line != SideCase.LotQuest.CHANGED:
			return "Both choices stood or the loser heard nothing."
		var row: Dictionary = farm.side_state.west_lot
		if row.pick != ("juna" if a[0].ok else "oswin"): return "Wrong choice won."
		row.stage = "home"
		farm.side_quests()
		var late: Node = net._join()
		if not late or late.commands.state.side_state != farm.side_state: return "Missed the house."
		return "")

func test_all_four_houses() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var lots := Lots.new()
	root.add_child(lots)
	var why := ""
	for id: String in ORIGINAL:
		for pick: String in Lots.ROWS[id].people:
			lots._build(id, pick)
			var home := lots.get_node(id + "/Home") as Lots.LotHouse
			var person: Dictionary = Lots.ROWS[id].people[pick]
			if home.owner_figure.npc_id != pick or home.owner_figure.get_node("NameTag").words != person.name \
					or not home.has_node(person.porch) or not home.has_node(person.house.to_pascal_case()) \
					or home.find_children("*", "StaticBody3D", true, false).size() != 2:
				why = "Wrong owner, porch or solids for " + pick
			var model := home.get_node_or_null(person.house.to_pascal_case()) as MeshInstance3D
			var lit := false
			if model:
				for index: int in model.mesh.get_surface_count():
					if model.get_surface_override_material(index) == home.window: lit = true
			if not lit: why = "No window for " + pick
			home.free()
	lots.free()
	return why

func test_old_book_and_bad_rows() -> String:
	if SideCase.filled({}).west_lot != SideCase.EMPTY: return "Old book lost its blank row."
	for bad: Dictionary in [{"stage": "picked", "pick": "juna", "wait_until": 1.0, "found": 2},
			{"stage": "pegs", "pick": "juna", "wait_until": 1.0, "found": 4, "value": 3.0},
			{"stage": "home"}, {"stage": "pegs", "pick": "ida", "wait_until": 1.0},
			{"stage": "waiting", "pick": "juna", "wait_until": 1.5}, {"stage": "pegs", "pick": "juna", "found": 14}]:
		if SideCase.problem({"west_lot": bad}, 0.0) == "": return "Accepted " + str(bad)
	return ""

func test_guest_card_after_refusal_and_lost_answer() -> String:
	var keys := preload("res://tests/test_side_card_ui.gd").new()
	return await keys._run(_guest_card.bind(keys))

func _guest_card(keys: RefCounted, id: String = "west_lot") -> String:
	keys.page.free()
	var rule := SideCase.rules(id) as SideCase.LotQuest
	var row: Dictionary = GameState.side_state[id]
	row.merge({"stage": "pegs", "pick": rule.picks("").front(), "wait_until": 1.0}, true)
	var page := SideCardUI.new()
	keys.page = page
	page.quest = id
	page.describe = rule.card.bind(false)
	keys.root.add_child(page)
	var calls: Array[float] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		calls.append(args[1])
		await keys.root.get_tree().process_frame
		if calls.size() == 1: return {"ok": false, "line": "Come closer."}
		return null
	for frame: int in 4: await keys.root.get_tree().process_frame
	var peg := page._actions.get_child(0) as Button
	peg.grab_focus()
	for press: int in 2:
		page._hold_until = 0
		keys._press(KEY_ENTER)
		await keys.root.get_tree().process_frame
		await keys.root.get_tree().process_frame
		if press == 0 and not peg.has_focus(): return "A refusal moved focus."
	if calls != [1.0, 1.0] or not page._again.has_focus(): return "Lost reply moved to a paid choice."
	for button: Button in page._actions.get_children():
		if not button.disabled: return "A missing reply left a peg live."
	return ""

func test_mail_by_tractor_and_house_after_sleep() -> String:
	var old := GameSettings.text_size()
	GameSettings.set_text_size(1.25)
	var why: String = await Hill.Ground.new()._on_the_farm(_screen, _offer.bind(GameState))
	GameSettings.set_text_size(old)
	return why

func _screen(world: RefCounted, farm: Node) -> String:
	var tree: SceneTree = world._tree()
	var lots: Lots = farm._lots
	var id := "west_lot"
	var site: Node3D = lots.get_node(id)
	var box := Lots.mailbox(id)
	var center: Vector2 = Lots.ROWS[id].center
	var cell := Terrain.cell_at(center)
	var where := Vector3i(cell.x, 0, cell.y)
	var keys := preload("res://tests/test_side_card_ui.gd").new()
	keys.root = world._tree().root
	await world._stand(box)
	if farm.verb_target().get("lot") != id: return "No mailbox on foot."
	await world._park(farm, box + Vector2.DOWN * 2)
	var target: Dictionary = farm.verb_target()
	if target.get("lot") != id or not target.has_all(["at", "verb", "action"]):
		return "No prompt beside the tractor " + str(target)
	keys._press(KEY_E)
	await world._frames(4)
	var card := Hill._card(lots)
	if not card: return "E didn't open the card."
	var safe := card._actions.get_child(0) as Button
	if safe.text != "Decide later" or not safe.has_focus() or card._actions.get_child_count() != 3:
		return "Unsafe first focus."
	var ring := safe.get_theme_stylebox("focus") as StyleBoxFlat
	if not ring or ring.shadow_size or ring.bg_color.a: return "Focus can tint the letters."
	if not keys.root.get_visible_rect().encloses(card._shell.panel.get_global_rect()):
		return "Card clipped at large type."
	card._busy = true
	keys._press(KEY_ESCAPE)
	await world._frames()
	if is_instance_valid(card): return "A pending answer trapped the player."
	var row: Dictionary = GameState.side_state[id]
	row.merge({"stage": "waiting", "pick": "juna", "wait_until": float(GameClock.get_day_index())}, true)
	await world._park(farm, center)
	await world._stand(box + Vector2.DOWN * 4)
	GameState.side_changed.emit()
	if site.has_node("Home") or not lots.pending.is_empty(): return "Built before sleep."
	GameState.structures[cell] = {"kind": "fence", "rot": 0}
	GameClock.skip_to_next_morning()  # The lot hears day_started just as it does after sleep.
	if GameClock.get_day_index() <= int(row.wait_until): return "The next morning did not begin."
	if "string" in lots._describe(row, id, false).lines[0]: return "The builders still refer to the string."
	if site.has_node("Home") or not GameState.structures.has(cell) or lots.pending.has(id) \
			or "Pick it up" not in lots._describe(row, id, false).notice: return "Moved an old fence."
	if GameState.remove_structure(where) != "": return "Cannot clear a fence."
	GameState.dug[cell] = 1
	lots.refresh()
	if not GameState.dug.has(cell) or lots.pending.has(id) or "Fill" not in lots._describe(row, id, false).notice:
		return "Dug ground was cleared or ignored."
	if GameState.fill(where) != "": return "Cannot fill a hole."
	# A blocked check waits 0.25s (empty_lots retry). One or eight physics frames
	# finish before that, and before the rover's live pose is published.
	lots.retry = 10.0
	if not await _until_ready(tree, func() -> bool: return Lots.parked(GameState, id) != ""):
		return "The rover was not on the lot in time."
	lots.retry = 0.0
	# physics_frame is emitted before the check. The retry changes when the check runs.
	if not await _until_ready(tree, func() -> bool: return lots.retry > 0.0):
		return "The lot did not check for the parked rover in time."
	if site.has_node("Home") or row.stage != "waiting" or Lots.parked(GameState, id) == "": return "Built over a rover."
	# Keep someone inside while the rover leaves.
	lots.retry = 10.0
	await world._stand(center + Vector2.LEFT * 3)
	await world._park(farm, box + Vector2.DOWN * 6)
	var ground: Rect2 = Lots.ground(id).grow(Walker.FREE_M)
	if not await _until_ready(tree, func() -> bool: return Lots.parked(GameState, id) == "" and lots._walker_in(ground)):
		return "The walker was not on the lot in time."
	lots.retry = 0.0
	if not await _until_ready(tree, func() -> bool: return lots.retry > 0.0):
		return "The lot did not check for the walker in time."
	if site.has_node("Home") or row.stage != "waiting": return "Built over a walker."
	await world._stand(box + Vector2.DOWN * 3)
	lots.retry = 0.0
	if not await _until_ready(tree, func() -> bool: return site.has_node("Home")):
		return "The builders did not finish after the lot cleared."
	if row.stage != "home" or not site.has_node("Home/juna") or site.has_node("Home/oswin"):
		return "Wrong neighbor after clearing " + str(row)
	if not QuestEngine.is_done(GameState, id) or GameState.quest_points.get(HOST, {}).get(id) != 1:
		return "No quest point."
	var home := site.get_node("Home") as Lots.LotHouse
	var at: Vector3 = home.owner_figure.global_position
	await world._stand(Vector2(at.x, at.z) + Vector2.ONE * 0.6)
	var said: Array[String] = []
	for day: int in 3:
		var talk: Dictionary = farm.verb_target()
		if talk.get("verb") != "Talk to Juna Tack" or talk.said in said: return "No daily greeting."
		said.append(talk.said)
		GameClock.elapsed_days += 1
	var camera: Camera3D = farm._world_camera
	var screen := camera.unproject_position(at + Vector3.UP)
	var ray := PhysicsRayQueryParameters3D.create(camera.project_ray_origin(screen), at + Vector3.UP, 1)
	if not lots.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return "Hidden behind the house."
	return _save(GameState, "home")

# Slice 765: the lots open early, by the quests' own gates.
func test_offered_by_level_and_order() -> String:
	return Hill.Offers.new()._with(func() -> String:
		var farm: Node = Hill.Offers.new()._farm()
		Hill.Offers._before_west(farm)
		farm.lab_xp = farm.xp_for_level(4)
		farm.side_quests()
		var why := ""
		if farm.quest_state.has("west_lot") or farm.quest_state.has("south_lot"): why = "Offered at level 4."
		farm.lab_xp = farm.xp_for_level(5)
		farm.side_quests()
		if why == "" and (not farm.quest_state.has("west_lot") or farm.quest_state.has("south_lot")):
			why = "West lot not alone at level 5."
		if why == "":
			Hill.Offers._done(farm, "west_lot")
			farm.side_quests()
			if not farm.quest_state.has("south_lot"): why = "South lot waits after west is done."
		farm.free()
		return why)

func test_host_refuses_before_the_gates() -> String:
	return Hill.First.new()._with_farm(_gated)

func _gated(farm: Node, walkers: Node) -> String:
	Hill.Offers._before_west(farm)
	farm.side_quests()
	if not farm.quest_state.has("west_lot") or farm.quest_state.has("south_lot"): return "Wrong offers."
	Hill._stand(walkers, HOST, Lots.mailbox("south_lot"))
	if farm.side_choose("south_lot", "ida").ok: return "South lot answered before it was offered."
	farm.quest_state.south_lot = farm.quest_state.west_lot.duplicate(true)
	if farm.side_choose("south_lot", "ida").ok: return "South lot answered before west is done."
	Hill._stand(walkers, HOST, Lots.mailbox("west_lot"))
	farm.lab_xp = farm.xp_for_level(4)
	if farm.side_choose("west_lot", "juna").ok: return "West lot answered below its level."
	farm.lab_xp = farm.xp_for_level(5)
	if not farm.side_choose("west_lot", "juna").ok: return "West lot refused at its level."
	Hill.Offers._done(farm, "west_lot")
	farm.side_state.west_lot.merge({"stage": "home", "pick": "juna", "wait_until": 1.0}, true)
	Hill._stand(walkers, HOST, Lots.mailbox("south_lot"))
	farm.quest_state.south_lot = farm.quest_state.west_lot.duplicate(true)
	farm.quest_state.south_lot.done = -1
	if not farm.side_choose("south_lot", "ida").ok: return "South lot refused after west is done."
	return ""

const TextSize := preload("res://tests/test_text_size.gd")
const BAY := Vector2(16, -2)
## Bram's roof, either way round: the bay is turned in the batch branch.
const ROOF_HALF := Vector2(2.8, 2.8)

func test_parcel_is_in_the_open() -> String:
	var spot: Vector2 = Lots.ROWS.west_lot.errand
	if absf(spot.x - BAY.x) < ROOF_HALF.x + 0.6 and absf(spot.y - BAY.y) < ROOF_HALF.y + 0.6:
		return "The parcel %s is under Bram's roof." % spot
	if spot.distance_to(BAY) > 8.0:
		return "The parcel %s is no longer by the bay." % spot
	return ""

func _card(row: Dictionary) -> Dictionary:
	var choices: Dictionary = {}
	for i: int in 3:
		choices["peg" + str(i)] = "Peg number " + str(i)
	return {"title": "Parcel by the bay and a long title that wraps", "lines": ["Read this again, then set the pegs."], "choices": choices,
		"again": "Read again"}

## The farthest left any part of the phone reaches.
func _phone_left(hud: Control) -> float:
	var left: float = hud.get_global_rect().position.x
	for node: Control in hud.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and node.get_global_rect().has_area():
			left = minf(left, node.get_global_rect().position.x)
	return left

func _beside_phone(holder: Node) -> String:
	var root: Window = holder.get_tree().root
	var old_size: Vector2i = root.size
	root.size = Vector2i(1280, 720)
	var held: Dictionary = GameState.side_state
	var lists: Array = GameState.shopping_lists.duplicate()
	GameState.side_state = SideCase.clean()
	GameState.side_state.west_lot.stage = "level"
	GameState.shopping_lists.assign(["bread"])
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	holder.add_child(farm)
	for i: int in 6:
		await holder.get_tree().process_frame
	var hud: FieldPhoneHUD = farm.get(&"_hud")
	var problem: String = ""
	for kind: String in ["card", "paper"]:
		if kind == "card":
			SideCardUI.open_for(farm, "west_lot", _card)
		else:
			SideCardUI.open_list(farm)
		for i: int in 4:
			await holder.get_tree().process_frame
		var page: SideCardUI = null
		for node: Node in farm.get_children():
			if node is SideCardUI:
				page = node
		if page == null:
			problem = "No %s opened." % kind
			break
		var wide: float = root.get_visible_rect().size.x
		var panel: Rect2 = page._shell.panel.get_global_rect()
		if panel.end.x > _phone_left(hud) - 16.0:
			problem = "The %s ends at %s, the phone starts at %s." % [kind, panel.end.x, _phone_left(hud)]
		# Put the phone away with the card open: it takes the whole width again.
		GameSettings.toggle_phone()
		for i: int in 4:
			await holder.get_tree().process_frame
		panel = page._shell.panel.get_global_rect()
		if problem == "" and absf(panel.get_center().x - wide / 2.0) > 2.0:
			problem = "The %s is not centred with the phone put away: %s of %s." % [kind, panel, wide]
		if problem == "" and panel.size.x < minf(1040.0 if kind == "card" else 620.0, wide - 32.0) - 1.0:
			problem = "The %s stays narrow with the phone put away: %s." % [kind, panel.size.x]
		GameSettings.toggle_phone()
		page.free()
		if problem != "":
			break
	if GameSettings.put_away():
		GameSettings.toggle_phone()
	farm.free()
	GameState.side_state = held
	GameState.shopping_lists.assign(lists)
	root.size = old_size
	return problem

func test_cards_stay_beside_the_phone() -> String:
	for size: float in [1.0, 1.25]:
		var said: String = await TextSize.new()._on_a_farm(size, _beside_phone)
		if said != "":
			return "At %s: %s" % [size, said]
	return ""

# Reading a found list for half a second crashed the game: the card looked up a quest it never had.
func test_found_list_can_be_read_for_a_while() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var lists: Array = GameState.shopping_lists.duplicate()
	GameState.shopping_lists.assign(["bread"])
	var holder := Node.new()
	tree.root.add_child(holder)
	SideCardUI.open_list(holder)
	var page: SideCardUI = null
	if holder.get_child_count() > 0:
		page = holder.get_child(0) as SideCardUI
	var problem: String = "No list opened." if page == null else ""
	if page != null:
		var until: int = Time.get_ticks_msec() + 700
		while Time.get_ticks_msec() < until:
			await tree.process_frame
		if not is_instance_valid(page) or page.is_queued_for_deletion():
			problem = "The list closed by itself."
		elif page.is_processing() or page._look > 0.0:
			problem = "The list keeps looking for a quest it does not have."
	holder.free()
	GameState.shopping_lists.assign(lists)
	return problem

# Slice 765 review: a finished house always comes back, and the first move-in follows the gates.
func test_house_returns_on_reload() -> String:
	return await Hill.Ground.new()._on_the_farm(_returns, _offer.bind(GameState))

func test_garden_gives_way_to_player_work() -> String:
	var held: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	var lots := Lots.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(lots)
	var why := ""
	for id: String in Lots.ROWS:
		var site := lots.get_node(id)
		var garden := site.get_node_or_null("Garden") as MeshInstance3D
		if not garden or not garden.visible or garden.mesh.get_surface_count() != 1:
			why = "Missing or unbatched garden at " + id
			break
		var bounds := garden.transform * garden.get_aabb()
		if not Lots.ground(id).encloses(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)):
			why = "Scenery outside " + id
		var mail := Lots.mailbox(id)
		for vertex: Vector3 in garden.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var at := garden.transform * vertex
			if Vector2(at.x, at.z).distance_to(mail) < HillQuests.OFFER_M:
				why = "The garden crowds the mailbox at " + id
				break
		if not site.find_children("*", "CollisionObject3D", true, false).is_empty():
			why = "The empty lot blocks the way at " + id
		var cell := Terrain.cell_at(Lots.ground(id).position)
		var soil := Vector3i(cell.x, 0, cell.y)
		# A long wall can reach the lot from the next cell.
		var width := Structures.footprint_size("wind_wall_long", 0).x
		var origin := cell - Vector2i(width - 1, 0)
		for edit: Array in [[GameState.structures, origin, {"kind": "wind_wall_long", "rot": 0}],
				[GameState.dug, cell, 1], [GameState.stone_pieces, cell, StonePieces.PAD],
				[GameState.tilled_cells, soil, true], [GameState.plantings, soil, {"crop_id": "carrot"}]]:
			var work: Dictionary = edit[0]
			if work.has(edit[1]):
				why = "Expected clear ground beside " + id
				break
			work[edit[1]] = edit[2]
			lots.refresh()
			lots._process(RoadLamps.POLL_S)
			if garden.visible or not site.get_node("Mailbox").visible or work.get(edit[1]) != edit[2]:
				why = "The garden covered player work or the mailbox disappeared at " + id
			work.erase(edit[1])
			lots.refresh()
			if not garden.visible: why = "The garden did not return at " + id
	lots.free()
	GameState.side_state = held
	return why

func _settle(world: RefCounted, lots: Lots, frames: int = 8) -> void:
	lots.retry = 0
	for i: int in frames: await world._tree().physics_frame

## Drop the house as a fresh load does, then let the lot look at the save again.
func _reload(world: RefCounted, lots: Lots, id: String, frames: int = 8) -> void:
	var site: Node3D = lots.get_node(id)
	if site.has_node("Home"): site.get_node("Home").free()
	lots.refresh()
	await _settle(world, lots, frames)

func _returns(world: RefCounted, farm: Node) -> String:
	var lots: Lots = farm._lots
	var id := "west_lot"
	var site: Node3D = lots.get_node(id)
	var center: Vector2 = Lots.ROWS[id].center
	# A book from before the east and far south lots has no scenery fields.
	GameState.side_state = SideCase.filled({id: {"stage": "home", "pick": "juna", "wait_until": 1.0}})
	var row: Dictionary = GameState.side_state[id]
	GameState.farm_loaded.emit()
	var garden := site.get_node_or_null("Garden") as MeshInstance3D
	if not garden or garden.visible: return "The garden showed while a saved house was pending."
	await _reload(world, lots, id)
	if not site.has_node("Home/TealTall") or garden.visible: return "The saved house lost its style or kept the garden."
	await world._park(farm, center + Vector2(0, 5.2))
	if Lots.parked(GameState, id, Lots.ground(id).grow(1.5)) == "": return "The rover is not by the lot."
	await _reload(world, lots, id)
	if not site.has_node("Home"): return "A rover beside the lot held the house back."
	await world._park(farm, center + Vector2(40, 40))
	await world._stand(center + Vector2(3.5, 3.0))
	await _reload(world, lots, id)
	if not site.has_node("Home"): return "A player beside the house held it back."
	# A friend chatting beside the owner never hides the house from a guest.
	var talk := center + Vector2(1.9, 3.1)
	CoopWalkers.out["player_1"] = [talk.x, Terrain.height(talk, GameState.dug), talk.y, 0.0, 0.0]
	FarmCommands.guest = true
	await _reload(world, lots, id)
	FarmCommands.guest = false
	CoopWalkers.out.erase("player_1")
	if not site.has_node("Home"): return "A friend at the talking spot hid the house."
	# This screen's walker waits only for the real shapes, grown by the walker's size.
	await world._stand(center + Vector2(0, 1.4))
	await _reload(world, lots, id)
	if not site.has_node("Home"): return "A walker just outside the wall held the house back."
	await world._stand(center + Vector2(0, 0.7))
	await _reload(world, lots, id, 1)
	if site.has_node("Home") or not lots.pending.has(id): return "Built the house into a wall around a walker."
	# Someone standing in the house's own room: it waits and says why, then comes.
	await world._stand(center + Vector2(0, -1))
	await _reload(world, lots, id, 1)
	if site.has_node("Home") or not lots.pending.has(id): return "Built the house around a player."
	var spot := center + Vector2(0, -1)
	CoopWalkers.out["player_1"] = [spot.x, Terrain.height(spot, GameState.dug), spot.y, 0.0, 0.0]
	if lots._describe(row, id, false).notice != "Step clear of the new house.": return "No reason given."
	await world._stand(center + Vector2(3.5, 3.0))
	await _settle(world, lots)
	if not site.has_node("Home") or lots._describe(row, id, false).get("notice", "") != "":
		return "The house did not come once the room was free."
	# The first move-in also waits for an animal on the lot.
	await world._stand(center + Vector2(40, 40))
	var pet := Node3D.new()
	farm.add_child(pet)
	pet.global_position = ClaimPatch.ground(center)
	var herd := WildAnimals.new()
	herd._groups = {"test": {"animals": [{"node": pet}]}}
	lots.animals = herd
	var blocked: bool = not lots._clear(id)
	pet.global_position = ClaimPatch.ground(center + Vector2(40, 40))
	var freed: bool = lots._clear(id)
	lots.animals = null
	herd.free()
	pet.free()
	if not blocked: return "An animal in the lot did not hold the move-in."
	if not freed: return "The lot stayed blocked after the animal left."
	await world._stand(center + Vector2(3.5, 3.0))
	# A guest never starts the move, but sees the house that stands.
	FarmCommands.guest = true
	await _reload(world, lots, id)
	if not site.has_node("Home") or garden.visible: return "A joining guest has a garden instead of the house."
	FarmCommands.guest = false
	GameState.new_farm()
	await world._frames(3)
	if site.has_node("Home") or not site.get_child(0).visible or not garden.visible: return "A new farm kept the house."
	GameState.side_state[id].stage = "level"
	GameState.side_changed.emit()
	var parcel := site.get_node_or_null("Parcel") as Node3D
	if not parcel or not parcel.visible: return "No parcel while levelling."
	GameState.new_farm()
	await world._frames(3)
	if parcel.visible: return "A new farm kept the parcel."
	return ""

func test_south_waits_for_west() -> String:
	return await Hill.Ground.new()._on_the_farm(_south_waits, _offer.bind(GameState))

func _south_waits(world: RefCounted, farm: Node) -> String:
	var lots: Lots = farm._lots
	var row: Dictionary = GameState.side_state.south_lot
	row.merge({"stage": "waiting", "pick": "ida", "wait_until": 1.0}, true)
	GameState.quest_state.south_lot = GameState.quest_state.west_lot.duplicate(true)
	GameState.quest_state.south_lot.done = -1
	GameClock.elapsed_days += 3
	lots.refresh()
	await _settle(world, lots)
	if Lots.due(GameState, "south_lot", row) or lots.pending.has("south_lot") or lots.get_node("south_lot").has_node("Home"):
		return "South lot moved in while west is unfinished."
	Hill.Offers._done(GameState, "west_lot")
	GameState.side_changed.emit()
	await _settle(world, lots)
	return "" if lots.get_node("south_lot").has_node("Home") else "South lot stayed empty once west was done."

class FakeFarm extends Node:
	var structures: Dictionary = {}
	var stone_pieces: Dictionary = {}
	var dug: Dictionary = {}

func test_stone_and_wide_shed_block_the_lot() -> String:
	var farm := FakeFarm.new()
	var id := "west_lot"
	var cell := Terrain.cell_at(Lots.ground(id).position)
	var why := ""
	if Lots.obstruction(farm, id) != "": why = "Empty lot is blocked."
	farm.stone_pieces[cell + Vector2i(1, 1)] = true
	if "stone" not in Lots.obstruction(farm, id): why = "A stone on the lot was ignored."
	farm.stone_pieces.clear()
	var wide := ""
	for kind: String in Structures.kinds():
		if wide == "" or Structures.footprint_size(kind, 0).x > Structures.footprint_size(wide, 0).x: wide = kind
	var size := Structures.footprint_size(wide, 0)
	farm.structures[cell - Vector2i(size.x - 1, 0)] = {"kind": wide, "rot": 0}
	if "Pick it up" not in Lots.obstruction(farm, id): why = "A shed rooted outside the lot was ignored."
	farm.free()
	return why

func test_bad_guest_arguments() -> String:
	return Hill.First.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		_offer(farm)
		Hill._stand(walkers, HOST, Lots.mailbox("west_lot"))
		var before: Dictionary = farm.side_state.duplicate(true)
		for action: String in ["choose", "step", "answer"]:
			for arg: Variant in [null, [], {}, 7, 2.5, "", "nobody", NAN, INF, Vector2.ZERO, "talk", 99.0]:
				if SideCase.act(farm, HOST, "west_lot", action, arg).ok: return "Accepted %s %s." % [action, arg]
		if farm.side_state != before: return "A bad argument changed the book."
		var late: Dictionary = SideCase.act(farm, HOST, "west_lot", "choose", "juna")
		return "" if late.ok else "A good choice was refused after the bad ones."
	)
