extends RefCounted

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/tank_quest.gd")
const ID := Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_the_box() -> String:
	var t: Dictionary = DataManager.get_value(&"side_quests", "camp_tank")
	var mean_cm: float = (t.near_cm + t.far_cm) / 2.0
	var lift_cm: float = t.far_cm - t.near_cm
	if t.length_m != 2.0 or t.near_cm != 44 or t.far_cm != 56 or mean_cm != t.monday_cm or t.slip_cm != 0.5:
		return "Check Monday and today's readings."
	if Q.depth() != mean_cm or Q.rise() != lift_cm or not Q.line("ready").contains(SP811.integer(lift_cm) + " cm"):
		return "The lift must cover the whole difference."
	return "" if Q.line("level").contains(SP811.integer(mean_cm) + " cm") else "The depths should agree."

func test_both_gates() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_hill(farm)
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the hill."
		Offers._before_peas(farm)
		farm.groundfall_state = {}
		farm.side_quests()
		return "Offered without the camp." if farm.quest_state.has(ID) else "")

func _dip(farm: Node, who: String) -> bool:
	Offers._before_peas(farm)
	farm.side_quests()
	farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at("ferro")))
	return farm.side_step(ID, "talk").ok and farm.side_step(ID, "open").ok and farm.side_step(ID, "play").ok

func _crank(farm: Node, moves: Array) -> bool:
	for move: float in moves:
		farm.side_answer(ID, move)  # Down from the ground does nothing.
	return is_equal_approx(Q.lift(farm.side_state[ID]), Q.rise())

func test_all_patches_and_both_edges() -> String:
	for run: Array in [["leave", 50.0, [Q.UP, Q.UP, Q.UP, Q.DOWN, Q.DOWN, Q.DOWN]],
			["paint", 49.5, [Q.UP, Q.DOWN, Q.DOWN, Q.DOWN, Q.UP, Q.UP]], ["badge", 50.5, [Q.DOWN, Q.UP, Q.UP, Q.DOWN, Q.UP, Q.DOWN, Q.DOWN]]]:
		var why := Solo.new()._with(func(farm: Node, who: String) -> String:
			var before := [farm.credits, farm.lab_xp, farm.quest_point_total(who), GameClock.elapsed_days]
			if not _dip(farm, who) or not farm.side_answer(ID, run[1]).ok or not farm.side_answer(ID, Q.LEAN).ok:
				return "Could not explain the readings."
			if farm.side_step(ID, "serve").ok or farm.side_answer(ID, 12.0).ok or farm.side_choose(ID, run[0]).ok:
				return "Only the jack lifts the leg."
			if not _crank(farm, run[2]) or farm.side_state[ID].stage != "why" or not farm.side_answer(ID, Q.AGREE).ok \
					or farm.side_state[ID].stage != "jacked":
				return "The tank stayed tilted."
			var reply: Dictionary = farm.side_choose(ID, run[0])
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != run[0] or row.stage != "chosen" or Q.card(row).lines != [reply.line] \
					or reply.line != Q.line("end_" + run[0]) or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "leave").ok:
				return "Lost the ending for " + run[0]
			if before != [farm.credits, farm.lab_xp - 80, farm.quest_point_total(who) - 1, GameClock.elapsed_days]:
				return "Check the time and pay for " + run[0]
			return "")
		if why != "":
			return why
	return ""

func test_every_miss_and_retry() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dip(farm, who):
			return "Missing dipstick."
		for group: Array in [["dipped", {49.49: "average", 50.51: "average"}, 50.0],
				["mean", {Q.HOLE: "ground", Q.TAP: "shut"}, Q.LEAN]]:
			var before: Dictionary = farm.side_state[ID].duplicate()
			var late: Dictionary = farm.side_answer(ID, 50.0 if group[0] == "mean" else Q.LEAN)
			if late.ok or farm.side_state[ID] != before or (group[0] != "mean" and late.line != Q.line("negative")):
				return "Charged a late answer at " + group[0]
			for value: float in group[1]:
				var time := GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, value)
				var row: Dictionary = farm.side_state[ID]
				if reply.ok or row.stage != group[0] or reply.line != Q.line(group[1][value]) or reply.line not in Q.card(row).lines \
						or farm.side_answer(ID, value).ok or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
					return "Wrong hint or retry for %s: %s" % [value, reply]
			if not farm.side_answer(ID, group[2]).ok or farm.side_state[ID].found & Q.HINT:
				return "Could not correct " + group[0]
		return "")

## Cranking is free, the water runs the other way after too much, and one player can do it all.
func test_the_jack_alone() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dip(farm, who) or not farm.side_answer(ID, 50.0).ok or not farm.side_answer(ID, Q.LEAN).ok:
			return "Could not reach the jack."
		var time := GameClock.elapsed_days
		var ground: Dictionary = farm.side_answer(ID, Q.DOWN)
		if ground.ok or ground.line != Q.line("stuck") or not farm.side_answer(ID, Q.AGREE).ok or farm.side_state[ID].stage != "why":
			return "The leg was still in the ground."
		for turn: Array in [[Q.UP, 5.0, "46.5", "53.5"], [Q.UP, 10.0, "49", "51"], [Q.UP, 15.0, "51.5", "48.5"], [Q.UP, 20.0, "54", "46"]]:
			var reply: Dictionary = farm.side_answer(ID, turn[0])
			var row: Dictionary = farm.side_state[ID]
			var said: String = Q.readings("reads", row)
			if not reply.ok or row.value != turn[1] or turn[2] + " cm" not in said or turn[3] + " cm" not in said or said not in Q.card(row).lines:
				return "Wrong readings at %s: %s" % [turn, said]
			if not farm.side_answer(ID, Q.AGREE).ok or farm.side_state[ID].stage != "why":
				return "Agreed at %s cm." % turn[1]
		if farm.side_answer(ID, Q.UP).ok or not _crank(farm, [Q.DOWN, Q.DOWN, Q.DOWN, Q.DOWN, Q.DOWN, Q.DOWN, Q.DOWN, Q.DOWN]):
			return "Could not come back down."
		if farm.side_state[ID].keys().size() != SideCase.EMPTY.size() or GameClock.elapsed_days != time:
			return "The jack cost time."
		return "" if farm.side_answer(ID, Q.AGREE).ok and farm.side_state[ID].stage == "jacked" else "Could not finish alone.")

## An older book can wait for the sum, hold its hint, or wait for the one turn of the jack.
func test_books_from_before_the_jack() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dip(farm, who):
			return "Missing dipstick."
		for old: Array in [[0, Q.LEAN], [Q.HINT, 6.0], [Q.HINT, 13.0], [Q.READY, 12.0]]:
			farm.side_state[ID].merge({"stage": "why", "found": old[0], "value": old[1]}, true)
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at("ferro")))
			var page := Q.card(farm.side_state[ID])
			if why != "" or page.choices.is_empty() or page.cost or Q.lift(farm.side_state[ID]) != 0.0:
				return "Lost the old page %s. %s" % [old, why]
			if old[0] == Q.READY:
				if farm.side_answer(ID, Q.UP).ok or not farm.side_step(ID, "serve").ok:
					return "The old turn of the jack is gone."
			elif not _crank(farm, [Q.UP, Q.UP, Q.UP, Q.DOWN, Q.DOWN, Q.DOWN]) or not farm.side_answer(ID, Q.AGREE).ok:
				return "Could not crank from %s." % [old]
			if farm.side_state[ID].stage != "jacked":
				return "Could not finish from %s." % [old]
		return "")

## One is under the leg and cannot see the glass. The other one sees it and calls.
func test_two_at_the_tank() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var held := CoopSession.players.duplicate()
		CoopSession.players.append("pal")
		var why := _two(farm, who)
		CoopSession.players.assign(held)
		return why)

func _two(farm: Node, who: String, observer: String = "") -> String:
	if not _dip(farm, who) or not farm.side_answer(ID, 50.0).ok or not farm.side_answer(ID, Q.LEAN).ok:
		return "Could not reach the jack."
	if Q.friend_here(farm, who):
		return "A friend who is somewhere else cannot call."
	if observer != "":
		farm._walkers().stand(observer, ClaimPatch.ground(GroundfallCamp.stand_at("ferro")))
	farm._walkers().stand("pal", ClaimPatch.ground(GroundfallCamp.stand_at("ferro")))
	if not Q.friend_here(farm, who) or not Q.friend_here(farm, "pal"):
		return "They stand side by side."
	# [who, move, who is under the leg afterward, the call that is heard]
	for turn: Array in [[who, Q.UP, who, 0], ["pal", Q.CALL_UP, who, Q.CALLED_UP], [who, Q.UP, who, 0], [who, Q.UP, who, 0],
			["pal", Q.CALL_UP, who, Q.CALLED_UP], ["pal", Q.CALL_DOWN, who, Q.CALLED_DOWN], ["pal", Q.AGREE, who, Q.CALLED_DOWN],
			[who, Q.DOWN, who, 0], [who, Q.AGREE, who, 0], ["pal", Q.SWAP, "pal", 0], [who, Q.CALL_DOWN, "pal", Q.CALLED_DOWN],
			["pal", Q.DOWN, "pal", 0], ["pal", Q.DOWN, "pal", 0]]:
		var reply: Dictionary = farm.side_answer(ID, turn[1], turn[0])
		var row: Dictionary = farm.side_state[ID]
		if observer != "" and Q.under_leg(row, observer):
			return "A third player was counted under the leg after %s." % [turn]
		if not reply.ok or row.stage != "why" or not Q.under_leg(row, turn[2]) or Q.under_leg(row, "pal" if turn[2] == who else who) \
				or row.found & Q.CALLS != turn[3]:
			return "Mixed up the places at %s: %s %s" % [turn, reply, row]
	return "" if farm.side_answer(ID, Q.AGREE, who).ok and farm.side_state[ID].stage == "jacked" else "They agreed, but the tank is not level."

func test_a_third_player_is_not_under_the_leg() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var held := CoopSession.players.duplicate()
		CoopSession.players.append("pal")
		CoopSession.players.append("kip")
		var why := _two(farm, who, "kip")
		CoopSession.players.assign(held)
		return why)

func test_saved_hint() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		if not _dip(farm, who) or farm.side_answer(ID, 44.0).ok:
			return "Could not leave a hint."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var before: Dictionary = farm.side_state[ID].duplicate()
		var why: String = farm.farm_from_dict(saved.duplicate(true))
		farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at("ferro")))
		if why != "" or farm.side_state[ID] != before or not farm.side_answer(ID, 50.0).ok:
			return "Lost progress on reload. " + why
		return "")

func test_old_book() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		Offers._before_peas(farm)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(saved)
		return why if farm.side_state.get(ID) == SideCase.EMPTY else "An older book needs a clean row.")

func test_guest_at_ferro_only() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_peas(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		for task: Array in [[&"side_step", "talk", "asked"], [&"side_step", "open", "dry"], [&"side_step", "play", "dipped"],
				[&"side_answer", 50.0, "mean"], [&"side_answer", Q.LEAN, "why"], [&"side_answer", Q.UP, "why", 5.0],
				[&"side_answer", Q.UP, "why", 10.0], [&"side_answer", Q.CALL_UP, "why", 10.0], [&"side_answer", Q.UP, "why", 15.0],
				[&"side_answer", Q.DOWN, "why", 14.0], [&"side_answer", Q.DOWN, "why", 13.0], [&"side_answer", Q.DOWN, "why", 12.0],
				[&"side_answer", Q.AGREE, "jacked", 12.0], [&"side_choose", "badge", "chosen"]]:
			var args := [ID, task[1]]
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["home", "transit", "camp"]:
				net._walk(who, Vector2.ZERO if away == "home" else GroundfallCamp.stand_at("ferro"))
				if away == "transit":
					farm._in_transit[who] = 1
				if away == "camp":
					farm._campers[who] = true
					farm._beds().in_bed.append(who)
				var bad: Variant = farm.callv(task[0], args + [who]) if away == "camp" else net._ask(guest, task[0], args)
				farm._in_transit.erase(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				if not bad is Dictionary or bad.ok or farm.side_state[ID] != before:
					return "Accepted %s from %s." % [task, away]
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[ID]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2] or row == before \
					or (task[0] == &"side_answer" and row.value != task[-1 if task.size() > 3 else 1]):
				return "Host missed %s: %s" % [task, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "Guest missed " + task[2]
		return "" if farm.side_state[ID].pick == "badge" and QuestEngine.is_done(farm, ID) else "Lost the guest's badge.")

func _offer() -> void:
	GameState.side_state = SideCase.clean()
	Offers._before_bolt(GameState)
	GameState.side_quests()

func test_both_pages_in_either_order() -> String:
	for first: String in [ID, SorryBoltQuest.ID]:
		var why: String = await Ground.new()._on_the_farm(_talk.bind(first), _offer)
		if why != "":
			return why
	return ""

func _talk(world: RefCounted, farm: Node, first: String) -> String:
	await world._stand(GroundfallCamp.stand_at("ferro"))
	for id: String in [first, SorryBoltQuest.ID if first == ID else ID, first]:
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		var camp := Ground.new()._screen(world)
		if not camp or not camp.button_for(ID) or not camp.button_for(SorryBoltQuest.ID):
			return "Ferro needs both pages."
		for person: String in ["dov", "ferro"]:
			camp.button_for(person).pressed.emit()
		camp.button_for(id).pressed.emit()
		await world._frames(4)
		var page := farm.get_child(-1) as SideCardUI
		if not page or page.quest != id:
			return "Could not open " + id
		if GameState.side_state[id].stage == "":
			var keys := preload("res://tests/test_side_card_ui.gd").new()
			keys.root = world._tree().root
			if id == first:
				keys._press(KEY_DOWN)
				keys._press(KEY_ENTER)
			else:
				keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
				keys._press(KEY_ENTER, JOY_BUTTON_A)
			await world._frames(3)
		if GameState.side_state[id].stage != "asked":
			return "Could not start " + id
		page._shell.note.text = "Still here."
		GameState.side_state[PimMapQuest.ID].stage = "asked"
		GameState.side_changed.emit()
		if page._shell.note.text != "Still here.":
			return "Pim cleared Ferro's message."
		page._close.pressed.emit()
		await world._frames(2)
	return "The camp kept the controls." if RoverController.input_blocked else ""

func test_tank_clear_in_both_camp_layouts() -> String:
	return await Ground.new()._on_the_farm(_layout, _offer)

func _layout(_world: RefCounted, farm: Node) -> String:
	var camp: GroundfallCamp = farm._groundfall_camp
	var tank := camp.find_child("CampTank", true, false) as MeshInstance3D
	if not tank or not tank.is_visible_in_tree() or tank.get_child(0).text != Q.line("sign"):
		return "Missing tank or sign."
	for choice: String in [VoteCase.STAY, VoteCase.DOWN]:
		GameState.groundfall_state.vote.choice = choice
		camp.refresh()
		var seen := {}
		for sample: Array in [["asked", ""], ["jacked", ""], ["chosen", "leave"], ["chosen", "paint"], ["chosen", "badge"]]:
			GameState.side_state[ID].merge({"stage": sample[0], "pick": sample[1]}, true)
			GameState.side_changed.emit()
			seen[sample[1] if sample[1] else sample[0]] = _shape(tank.mesh)
			for vertex: Vector3 in tank.mesh.get_faces():
				var point := tank.to_global(vertex)
				var at := Vector2(point.x, point.z)
				if not GroundfallCamp.footprint().has_point(at) or DrawnPaths.on_drawn_path(at) \
						or at.distance_to(GroundfallCase.HATCH_AT) < 4.0 or at.distance_to(GroundfallCamp.stand_at("ferro")) < 1.2 \
						or at.distance_to(GroundfallCamp.SHELTER_AT) < 1.75 or at.distance_to(RingCase.RADIO_AT) < 3.8 \
						or at.distance_to(GroundfallCamp.TOOLBOX_AT) < 0.75 or at.distance_to(GroundfallCamp.LINE_AT) < 1.0:
					return "The tank crowds the camp at %s." % at
		if seen.paint.colors == seen.leave.colors:
			return "Missing the new paint."
		if seen.badge.count >= seen.leave.count:
			return "The badge patch stayed on."
		var drop := Q.rise() / 100.0
		if seen.asked.low > -drop or not is_equal_approx(seen.jacked.low, seen.asked.low + drop):
			return "The far foot needs to sink, then come level: %s, %s." % [seen.asked.low, seen.jacked.low]
	return ""

# Vertex colours, their number, and the lowest far-end point that is not the stone.
func _shape(mesh: Mesh) -> Dictionary:
	var shape := {"colors": PackedColorArray(), "count": 0, "low": INF}
	for surface: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		shape.colors.append_array(colors)
		shape.count += points.size()
		for i: int in points.size():
			if points[i].x > 0.5 and colors[i].to_html(false) != "ac9c97":
				shape.low = minf(shape.low, points[i].y)
	return shape

func test_cutaway_and_long_hints_fit() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var held := [root.size, root.content_scale_size, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var why: String = await Ground.new()._on_the_farm(_pages, _offer)
	root.size = held[0]
	root.content_scale_size = held[1]
	Input.emulate_mouse_from_touch = held[2]
	CoopSession.players.erase("pal")
	return why

func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(GroundfallCamp.stand_at("ferro"))
	var mouse := preload("res://tests/test_side_card_ui.gd").new()
	mouse.root = root
	var touch := preload("res://tests/test_press_once.gd").new()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		for sample: Array in [["dipped", 44.0], ["mean", Q.TAP], ["why", 0.0, 0], ["why", 5.0, Q.CRANKED, "", "friend"],
				["why", 10.0, Q.CRANKED | Q.CALLED_UP, "me", "friend"], ["why", 13.0, Q.CRANKED, "me"], ["jacked", 0.0]]:
			GameState.side_state[ID].merge({"stage": sample[0], "value": sample[1], "found": sample[2] if sample.size() > 2 else Q.HINT if sample[1] else 0,
				"by": GameState.local_player_id if sample.size() > 3 and sample[3] == "me" else "pal" if sample.size() > 3 else "", "pick": ""}, true)
			CoopSession.players.erase("pal")
			if sample.size() > 4:
				CoopSession.players.append("pal")
				GameState._walkers().stand("pal", ClaimPatch.ground(GroundfallCamp.stand_at("ferro")))
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var drawing := page._lines.get_parent().get_child(0) as Control
			if drawing.get_script() != preload("res://scripts/ui/tank_section.gd") or page._scroll.get_v_scroll_bar().visible:
				return "The cutaway and hint need to fit together at %s, %s." % [size, sample]
			var why: String = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
			if sample.size() > 3:
				# The one under the leg is whoever cranked last. A call does not move them.
				var blind: bool = sample.size() > 4 and sample[3] == "me"
				if Q.blind(GameState.side_state[ID]) != blind or (" cm" in " ".join(page._said)) == blind:
					return "Only the one under the leg misses the readings: %s" % [sample]
			if sample[1] == 13.0:
				for caption: String in [Q.line("down"), Q.line("agree")]:
					page._hold_until = 0
					for stop: Control in page._stops:
						if stop is Button and stop.text == PlayerText.glue(caption):
							if size.x == 844:
								touch._tap(stop)
							else:
								mouse._click(stop)
							break
					await world._frames(4)
				if GameState.side_state[ID].stage != "jacked":
					return "Could not use the jack at %s." % size
		page.free()
	return ""
