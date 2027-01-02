extends RefCounted

const Q := preload("res://scripts/quest/ice_echo_quest.gd")
const ID := Q.ID
const HOST := GameState.HOST_PLAYER_ID
const Offers := preload("res://tests/test_load_offers.gd")
const Art := preload("res://tests/test_frostline_art.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_echo_math() -> String:
	var d := Q.tune()
	var distance: float = d.hole_m * 2
	var speed: float = distance * 1000 / d.hole_ms
	var trip: float = speed * d.flag_ms / 1000
	if distance != 7.6 or d.hole_ms != 2 or speed != 3800 or trip != 38 or Q.speed() != speed or Q.thickness() != trip / 2:
		return "Check both round trips."
	return "" if Q.line("intro").contains("38 m???") else "Pim lost his first answer."

func _solo(body: Callable) -> String:
	return Offers.new()._with(func() -> String:
		var farm := Offers.new()._farm()
		farm.walkers_node = Walkers.new()
		Offers._before_ice_echo(farm)
		farm.side_quests()
		farm._walkers().stand(HOST, ClaimPatch.ground(SecondCase.spot("pim")))
		var out: Variant = body.call(farm)
		farm.walkers_node.free()
		farm.free()
		return out if out is String else "Run stopped early.")

func _stand(farm: Node, who: String, at := Q.flag()) -> void:
	farm.player_places[who] = [Q.ZONE, 0]
	farm._walkers().out.erase(who)
	farm._walkers().on_moon[who] = {"moon": Q.ZONE, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}

func _read(farm: Node) -> bool:
	if not farm.side_step(ID, "talk").ok:
		return false
	_stand(farm, HOST)
	for i: int in 3:
		if not farm.side_read(ID, i).ok or farm.side_state[ID].found != (2 << i) - 1:
			return false
	return farm.side_state[ID].stage == "tapped"

## Packs snow around the pickup by the bucket, taps there and comes back to the flag.
func _second(farm: Node) -> bool:
	_stand(farm, HOST, Q.bucket())
	var ok: bool = farm.side_read(ID, Q.PACKED).ok and farm.side_read(ID, Q.SPOT).ok
	_stand(farm, HOST)
	return ok

func test_gates() -> String:
	return _solo(func(farm: Node) -> String:
		if not farm.quest_state.has(ID):
			return "Missing offer."
		farm.quest_state.erase(ID)
		farm.lab_gates_kept.erase("expedition_permit")
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the permit."
		farm.lab_gates_kept.append("expedition_permit")
		for earlier: String in [PimMapQuest.ID, GalleryQuests.ID]:
			var record: Dictionary = farm.quest_state[earlier]
			farm.quest_state.erase(earlier)
			farm.side_state[earlier] = SideCase.EMPTY.duplicate()
			farm.side_quests()
			if farm.quest_state.has(ID):
				return "Offered before " + earlier
			farm.quest_state[earlier] = record
		return "")

func test_ends_and_limits() -> String:
	for i: int in 3:
		var why := _solo(func(farm: Node) -> String:
			var pick: String = ["ice", "fish", "robot"][i]
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
			if not _read(farm) or not farm.side_answer(ID, 3750 + 50 * i).ok or not farm.side_answer(ID, [18.7, 19, 19.3][i]).ok or not _second(farm) \
					or not farm.side_answer(ID, Q.BOTH).ok:
				return "Stopped before " + pick
			var result: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not result.ok or row.pick != pick or row.stage != "mapped" or result.line != Q.line("end_" + pick) \
					or Q.card(row, true).lines != [result.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Wrong ending for " + pick
			return "" if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] == before else "Wrong pay.")
		if why != "":
			return why
	return ""

func test_each_wrong_answer() -> String:
	return _solo(func(farm: Node) -> String:
		if not _read(farm):
			return "No readings."
		for question: Array in [[3800, {1900.0: "one_way", 3749.0: "divide", 3851.0: "divide"}],
				[19, {38.0: "whole", 18.69: "halve", 19.31: "halve"}], [Q.BOTH, {Q.SLOW: "same", Q.TWO: "once"}]]:
			if question[0] == Q.BOTH and not _second(farm):
				return "No second spot."
			for value: float in question[1]:
				var time := GameClock.elapsed_days
				var hint := Q.line(question[1][value])
				var reply: Dictionary = farm.side_answer(ID, value)
				if reply.ok or reply.line != hint or hint not in Q.card(farm.side_state[ID], true).lines \
						or farm.side_answer(ID, value).ok or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
					return "Wrong hint or cost for " + str(value)
			if not farm.side_answer(ID, question[0]).ok:
				return "Correction failed."
		return "")

func test_place_and_order() -> String:
	return _solo(func(farm: Node) -> String:
		farm._walkers().stand(HOST, Vector3.ZERO)
		if farm.side_step(ID, "talk").ok:
			return "Called Pim from across the farm."
		farm.side_state[ID].stage = "asked"
		_stand(farm, HOST)
		farm.player_places[HOST][1] = 1
		if farm.side_read(ID, 0).ok:
			return "Read below the hatch."
		_stand(farm, HOST)
		if farm.side_read(ID, 1).ok or not farm.side_read(ID, 0).ok or farm.side_read(ID, 2).ok or farm.side_answer(ID, 3800).ok:
			return "Skipped the tag or a tap."
		farm._walkers().on_moon[HOST].pose[0] += Q.tune().reach_m + 0.1
		return "Tapped out of reach." if farm.side_read(ID, 1).ok else "")

func test_resume_and_old_save() -> String:
	return _solo(func(farm: Node) -> String:
		if not _read(farm) or not farm.side_answer(ID, 3800).ok:
			return "No speed to save."
		var saved := Offers.new()._saved(farm)
		var copy := Offers.new()._farm()
		copy.walkers_node = Walkers.new()
		var why: String = copy.farm_from_dict(saved.duplicate(true))
		if why == "":
			_stand(copy, HOST)
			if copy.side_state[ID] != farm.side_state[ID] or not copy.side_answer(ID, 19).ok:
				why = "Lost the speed."
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		if why == "":
			why = copy.farm_from_dict(saved)
			if why == "" and copy.side_state.get(ID) != SideCase.EMPTY:
				why = "Old save did not get an empty row."
		copy.walkers_node.free()
		copy.free()
		return why)

func test_guest_to_last_choice() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		GameClock.elapsed_days = 5.0
		Offers._before_ice_echo(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		net._walk(who, SecondCase.spot("pim"))
		for task: Array in [[&"side_step", "talk", "asked"], [&"side_read", 0, "asked"], [&"side_read", 1, "asked"],
				[&"side_read", 2, "tapped"], [&"side_answer", 3800.0, "speed"], [&"side_answer", 19.0, "thick"],
				[&"side_read", Q.PACKED, "thick"], [&"side_read", Q.SPOT, "thick"], [&"side_answer", Q.BOTH, "why"], [&"side_choose", "robot", "mapped"]]:
			if task[0] != &"side_step":
				_stand(farm, who, Q.bucket() if task[2] == "thick" and task[0] == &"side_read" else Q.flag())
			var place: Array = farm.player_places.get(who, [ZonePresence.FARM, 0])
			var before: Dictionary = farm.side_state[ID].duplicate()
			for away: String in ["wrong", "travel", "camp"]:
				match away:
					"wrong": farm.player_places[who] = [Q.ZONE if task[0] == &"side_step" else ZonePresence.FARM, 0]
					"travel": farm._in_transit[who] = place
					"camp":
						farm._campers[who] = true
						farm._beds().in_bed.append(who)
				var denied: Variant = farm.callv(task[0], [ID, task[1], who]) if away == "camp" \
					else net._ask(guest, task[0], [ID, task[1]])
				farm._beds().in_bed.erase(who)
				farm._campers.erase(who)
				farm._in_transit.erase(who)
				farm.player_places[who] = place
				if not denied is Dictionary or denied.ok or farm.side_state[ID] != before:
					return "Played during %s at %s." % [away, task]
			var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
			var row: Dictionary = farm.side_state[ID]
			if not reply is Dictionary or not reply.ok or row.by != who or row.stage != task[2] or row == before:
				return "Guest failed at %s with %s." % [task, reply]
			if task[2] == "speed":
				_stand(farm, HOST)
				var time := GameClock.elapsed_days
				if farm.side_answer(ID, 3800).ok or GameClock.elapsed_days != time or farm.side_state[ID] != row:
					return "A late speed counted as a thickness."
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		return "" if net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID] \
			and copy.side_state[ID].pick == "robot" and QuestEngine.is_done(copy, ID)) else "Guest missed the map.")

func test_pim_at_the_ship_and_in_the_log() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var held := CoopWalkers.out.duplicate(true)
	var helper := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	var pins := QuestPin.path
	QuestPin.path = "user://test_ice_echo_pin.cfg"
	QuestPin.reset()
	# Exercise the real target and use handlers without starting the rest of the farm.
	var main := Node.new()
	tree.root.add_child(main)
	main.set_script(preload("res://scripts/main_farm.gd"))
	var problem := await helper._with_state(func() -> String:
		GameClock.elapsed_days = 5.0
		Offers._before_ice_echo(GameState)
		GameState.side_quests()
		preload("res://tests/test_breakfast.gd").offer(GameState)
		CoopWalkers.stand(GameState.local_player_id, ClaimPatch.ground(SecondCase.spot("pim")))
		if main._second_target().get("second") != "ice_map":
			return "Pim did not offer his map."
		main._use_second(main._second_target())
		var page := main.get_child(-1) as SideCardUI
		if page == null or page.quest != ID or not page._actions.get_child(0) is Q.Sketch:
			return "No map at the ship."
		page.free()
		GameState.breakfast_stage = "offered"
		if main._second_target().get("second") != "breakfast":
			return "Pim lost the log."
		main._use_second(main._second_target())
		var log_page := tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		var key := helper._find_button(log_page, Q.line("verb"))
		if key == null or key not in log_page._stops:
			return "The log hides the map."
		var tall := key.size.y * key.get_global_transform_with_canvas().get_scale().y * key.get_viewport().get_screen_transform().get_scale().y
		if tall < 47.9:
			return "The map button is %.0f pixels tall." % tall
		QuestPin.pin(ID)
		if main._second_target().get("second") != "ice_map":
			return "Pinning the quest did not put the map first."
		key.pressed.emit()
		var pages := tree.root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Q.Page)
		page = pages[0] if pages.size() == 1 else null
		if page == null or not RoverController.input_blocked:
			return "The map did not open from the log."
		page._hold_until = 0
		page._stops.back().pressed.emit()
		page._shell.note.text = "Still here."
		GameState.side_changed.emit()
		var ok: bool = GameState.side_state[ID].stage == "asked" and page._shell.note.text == "Still here."
		page.free()
		if main._second_target().get("second") != "breakfast":
			return "Pim's log did not come back after the map."
		BreakfastUI.open_for(main)
		log_page = tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		if log_page == null or log_page._map.visible:
			return "The log still offers the map."
		log_page.free()
		return "" if ok and not RoverController.input_blocked else "Lost the message or the controls.")
	DirAccess.remove_absolute(QuestPin.path)
	QuestPin.path = pins
	QuestPin.reset()
	main.set_script(null)
	main.free()
	CoopWalkers.out = held
	return problem

func test_clear_walk_and_board() -> String:
	return Art.Look.with_fresh_models(func() -> String:
		var scene := Art.new()
		var hub := scene._open(Art.FROSTLINE) as MoonHub
		var saved: Dictionary = GameState.side_state[ID]
		GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "asked"}, true)
		var why := _check_walk(hub)
		GameState.side_state[ID] = saved
		scene._drop(hub)
		return why) as String

func _check_walk(hub: MoonHub) -> String:
	var map := hub.get_node("IceMap") as Node3D
	var at := Q.flag()
	hub.walker.position = at
	if MoonPlans.has_plans(Q.ZONE) or map.position != at or not map.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "Check all deck layouts and solids."
	var spots := hub._spots().values() + [Camp.position(Q.ZONE), MoonHub.SHELTER_AT, SuitPatches.AT, FrostlineClock.AT, GlowQuest.AT]
	for click: Clickable in hub.find_children("*", "Clickable", true, false):
		# A bubble is somewhere else every day; test_ice_bubbles.gd keeps it out of this one's own reach.
		if click not in [hub.ice_click, hub.bucket_click] and not click.name.begins_with("LumpClick"):
			spots.append(hub.to_local(click.global_position))
	for goal: Vector3 in spots:
		goal.y = 0
		if at.distance_to(goal) <= PhobosHub.REACH_M + Q.tune().reach_m:
			return "Shared reach with " + str(goal)
		for start: Vector3 in [BeltHub.DOCK_ARRIVE_AT, BeltHub.BELT_SPOTS.Hatch + PhobosHub.HATCH_ARRIVE_OFFSET]:
			for part: MeshInstance3D in map.find_children("*", "MeshInstance3D", false, false):
				var box := (map.transform * part.transform * part.get_aabb()).grow(ZoneTrailsOpen.BODY_M)
				if box.intersects_segment(start, goal) != null:
					return "Blocked walk to " + str(goal)
	if hub._nearby_pick() != hub.ice_click:
		return "Missing flag prompt."
	var row: Dictionary = GameState.side_state[ID]
	var quests := GameState.quest_state.duplicate(true)
	row.stage = ""
	for offered: bool in [false, true]:
		GameState.quest_state.erase(ID)
		if offered:
			GameState.quest_state[ID] = {"stage": 0}
		hub.ice_click.activate()
		if hub._hint.text != Q.line("idle_ask" if offered else "idle"):
			GameState.quest_state = quests
			return "The flag said: " + hub._hint.text
	GameState.quest_state = quests
	hub.walker.position = at + Vector3(Q.tune().reach_m + 0.5, 0, 0)
	hub.ice_click.activate()
	if hub._hint.text != Q.line("near"):
		return "The flag answered from too far away: " + hub._hint.text
	# The bucket has its own prompt. It only opens the quest once Pim has asked for a second spot.
	for stage: String in ["", "tapped", "thick"]:
		row.stage = stage
		for near: bool in [false, true]:
			hub.walker.position = Q.bucket() + Vector3(0 if near else 2.5, 0, 0)
			if (hub._nearby_pick() == hub.bucket_click) != near:
				return "The bucket's prompt is wrong in stage '%s'." % stage
			hub.bucket_click.activate()
			var card := hub.get_child(-1) as SideCardUI
			if (card != null) != (near and stage == "thick"):
				return "The bucket opened a page in stage '%s', near: %s." % [stage, near]
			if card != null:
				if card.find_children("*", "HandWork", true, false).is_empty() and card._actions.get_child_count() == 0:
					return "There is nothing to do by the bucket."
				card.free()
			elif hub._hint.text != Q.line("bucket" if near else "go"):
				return "The bucket said: " + hub._hint.text
	hub.walker.position = at
	row.stage = "asked"
	hub.ice_click.activate()
	var page := hub.get_child(-1) as SideCardUI
	if page == null or page.quest != ID or page._shown[1] != &"side_read":
		return "The flag did not open the readings."
	page.free()
	var seen := []
	for pick: String in Q.PICKS:
		GameState.side_state[ID].merge({"stage": "mapped", "pick": pick}, true)
		GameState.side_changed.emit()
		if map.picture != pick or map.board.mesh in seen or not map.board.visible:
			return "Missing drawing for " + pick
		seen.append(map.board.mesh)
	return ""

func test_page_fits_and_draws_the_right_echo() -> String:
	for size: Vector2i in [Vector2i(844, 390), Vector2i(1280, 720)]:
		var why := await _page_at(size)
		if why != "":
			return "%s: %s" % [size, why]
	return ""

func _page_at(size: Vector2i) -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var saved := SaveGame.snapshot()
	var held := [root.size, root.content_scale_size, root.content_scale_aspect, Controls.last_device, GameState.player_places.duplicate(true)]
	root.size = size
	GameSettings.fill(root)
	GameClock.elapsed_days = 5.25
	Offers._before_ice_echo(GameState)
	GameState.side_quests()
	GameState.player_places[GameState.local_player_id] = [Q.ZONE, 0]
	var keys := preload("res://tests/test_frostline_clock.gd").new()
	var short: float = Q.tune().hole_ms / Q.tune().flag_ms
	var why := ""
	# Stage, readings taken, at the flag, how far apart the two bumps are drawn (0 = not drawn), and by the bucket.
	for shot: Array in [["", 0, false, 0.0], ["asked", 0, false, 0.0], ["asked", 0, true, 0.0], ["asked", 1, true, 0.0],
			["asked", 3, true, short], ["tapped", 7, true, short], ["speed", 7, true, 1.0], ["thick", 7, true, 0.0], ["thick", 7, false, 0.0], ["thick", 7, true, 0.0, true], ["thick", 39, true, 0.0, true],
			["thick", 71, true, 0.0, true], ["thick", 127, true, 0.0, true], ["thick", 31, true, 0.0],
			["why", 7, true, 0.0], ["mapped", 7, true, 0.0]]:
		GameState.side_state[ID].merge({"stage": shot[0], "found": shot[1], "pick": "ice" if shot[0] == "mapped" else ""}, true)
		Q.open(root, shot[2], shot.size() > 4)
		var page := keys._page(root) as Q.Page
		var fit := "no page"
		if page != null:
			fit = await keys._fits(page)
			if fit == "" and page.trace.visible != (shot[3] > 0):
				fit = "The echo drawing should be %s." % ("shown" if shot[3] > 0 else "hidden")
			if fit == "" and shot[3] > 0 and not is_equal_approx(page.trace.gap, shot[3]):
				fit = "The echo is drawn %.2f apart." % page.trace.gap
			page.free()
		if fit != "":
			why = "Stage '%s' with %d read: %s" % [shot[0], shot[1], fit]
			break
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	Controls.last_device = held[3]
	GameState.player_places = held[4]
	return why + SaveGame.restore(saved)


## The steps say "Tell Pim", so he takes both answers at the ship and not only by radio.
func test_pim_hears_both_answers_at_the_ship() -> String:
	return _solo(func(farm: Node) -> String:
		if not _read(farm):
			return "Could not tap the ice."
		var ship: Vector3 = ClaimPatch.ground(SecondCase.spot("pim"))
		for answer: float in [Q.speed(), Q.thickness()]:
			_stand(farm, HOST)
			if not farm.side_answer(ID, answer).ok:
				return "Could not work out %s." % answer
		if not _second(farm):
			return "Could not tap by the bucket."
		_home(farm, ship + Vector3(9.0, 0.0, 9.0))
		if farm.side_answer(ID, Q.BOTH).ok:
			return "Told Pim from too far away."
		_home(farm, ship)
		var card: Dictionary = Q.card(farm.side_state[ID], false)
		if not card.in_person or not card.cost or not farm.side_answer(ID, Q.BOTH).ok:
			return "Pim would not hear why."
		return "" if farm.side_choose(ID, Q.PICKS[0]).ok else "Pim would not take the picture.")

func _home(farm: Node, at: Vector3) -> void:
	farm.player_places[HOST] = [ZonePresence.FARM, 0]
	farm._walkers().on_moon.erase(HOST)
	farm._walkers().stand(HOST, at)


## Somebody was in the middle of the quest before Pim had a second spot. Each row can still be finished.
func test_a_save_from_before_the_bucket_can_be_finished() -> String:
	for old: Array in [["asked", 0], ["asked", 1], ["asked", 3], ["tapped", 7], ["tapped", 15], ["speed", 7], ["speed", 15],
			["thick", 7], ["thick", 15], ["why", 7]]:
		var why := _solo(func(farm: Node) -> String:
			farm.side_state[ID].merge({"stage": old[0], "found": old[1], "value": 1900.0 if old[1] == 15 else 0.0, "by": HOST}, true)
			var copy := Offers.new()._farm()
			copy.walkers_node = Walkers.new()
			var out: String = copy.farm_from_dict(Offers.new()._saved(farm))
			if out == "":
				_stand(copy, HOST)
				var row: Dictionary = copy.side_state[ID]
				for i: int in 3:
					if row.stage == "asked" and not copy.side_state[ID].found & 1 << i:
						copy.side_read(ID, i)
				for right: float in [Q.speed(), Q.thickness()]:
					if copy.side_state[ID].stage in ["tapped", "speed"]:
						copy.side_answer(ID, right)
				if copy.side_state[ID].stage == "thick" and not (_second(copy) and copy.side_answer(ID, Q.BOTH).ok):
					out = "Stuck by the bucket."
				elif not copy.side_choose(ID, "fish").ok or not QuestEngine.is_done(copy, ID):
					out = "Stuck at %s." % copy.side_state[ID].stage
			copy.walkers_node.free()
			copy.free()
			return out)
		if why != "":
			return "%s: %s" % [old, why]
	return ""

func test_pim_waits_for_the_second_spot() -> String:
	return _solo(func(farm: Node) -> String:
		if not _read(farm) or not farm.side_answer(ID, Q.speed()).ok:
			return "No speed."
		var told: Dictionary = farm.side_answer(ID, Q.thickness())
		if told.line != Q.line("try") or "twice" in told.line:
			return "Pim said: " + told.line
		if farm.side_answer(ID, Q.BOTH).ok or farm.side_read(ID, Q.PACKED).line != Q.line("go"):
			return "Answered without the second spot."
		_stand(farm, HOST, Q.bucket())
		if farm.side_read(ID, Q.SPOT).ok or farm.side_read(ID, 1).ok or farm.side_answer(ID, Q.BOTH).ok:
			return "Tapped with the pickup lying down."
		var alone := Q.card(farm.side_state[ID], true, true)
		if alone.choices.keys() != [Q.PACKED] or alone.has("bench"):
			return "Alone, the page does not offer to pack snow: %s" % [alone]
		if not farm.side_read(ID, Q.PACKED).ok or not farm.side_read(ID, Q.SPOT).ok:
			return "Could not tap alone."
		var card := Q.card(farm.side_state[ID], true, true)
		if not card.lines[0].contains("28.5 m") or not card.lines[1].contains("57 m"):
			return "The card says: %s" % [card.lines]
		return "" if farm.side_answer(ID, Q.BOTH).ok else "Pim does not listen by the bucket.")

## One holds the pickup, the other taps. Nobody does both, and whoever is left alone can pack snow around it.
func test_a_friend_taps_while_the_other_holds() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		GameClock.elapsed_days = 5.0
		Offers._before_ice_echo(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		farm.side_state[ID].merge({"stage": "thick", "found": Q.READINGS, "by": HOST}, true)
		_stand(farm, HOST, Q.bucket())
		_stand(farm, who, Q.bucket())
		net._host_sync.send_farm()
		var copy: Node = guest.commands.state
		net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID])
		var first := Q.card(farm.side_state[ID], true, true)
		if first.get("bench", {}).get("read") != Q.HELD or not first.choices.is_empty():
			return "With two players the page does not ask for a hand on the pickup."
		var hold: Variant = net._ask(guest, &"side_read", [ID, Q.HELD])
		var tap: Variant = net._ask(guest, &"side_read", [ID, Q.SPOT])
		if not hold is Dictionary or not hold.ok or not tap is Dictionary or tap.ok:
			return "The guest holds: %s, and taps: %s" % [hold, tap]
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.side_state[ID] == farm.side_state[ID]):
			return "The guest does not see who holds the pickup."
		var me: String = GameState.local_player_id
		var row: Dictionary = farm.side_state[ID].duplicate()
		var card := Q.card(row, true, true)
		if card.lines != [Q.line("held")] or card.bench.read != Q.SPOT:
			return "The friend's page says %s." % [card.lines]
		card = Q.card(row.merged({"by": me}, true), true, true)
		if card.lines != [Q.line("holding")] or card.has("bench") or card.choices.keys() != [Q.PACKED]:
			return "The holder's page says %s." % [card.lines]
		return "" if farm.side_read(ID, Q.SPOT).ok and farm.side_state[ID].by == HOST else "The friend could not tap.")

func test_a_friend_who_left_is_not_still_holding() -> String:
	var held := CoopSession.players.duplicate()
	var old: Dictionary = GameState.side_state[ID]
	CoopSession.players.append("pal")
	GameState.side_state[ID] = SideCase.EMPTY.merged({"stage": "thick", "found": Q.READINGS | (1 << Q.HELD), "by": "pal"}, true)
	var root := (Engine.get_main_loop() as SceneTree).root
	Q.open(root, true, true)
	var page := root.get_child(-1) as Q.Page
	var why := ""
	if page == null or page._said != [PlayerText.glue(Q.line("held"))]:
		why = "The page did not show the friend holding the pickup."
	CoopSession.players.assign(held)
	if page != null:
		if page.is_processing():
			page._process(0.5)
		var pack := page._actions.get_child(0) as Button
		if page._said != [PlayerText.glue(Q.line("loose"))] or pack == null or pack.text != PlayerText.glue(Q.line("pack")):
			why = "The open page did not switch to packing snow after the friend left."
		page.free()
	GameState.side_state[ID] = old
	return why

## The player presses when the echo is back. Pressing with the tap itself does not count, and waiting too long does.
func test_the_echo_is_timed_by_hand() -> String:
	for found: int in [1, 3]:
		var job: Dictionary = Q.card(SideCase.EMPTY.merged({"stage": "asked", "found": found}, true), true).bench
		var ms: float = Q.tune().hole_ms if found == 1 else Q.tune().flag_ms
		if job.kind != "run" or job.from != ms or job.read != (1 if found == 1 else 2) or job.top <= ms:
			return "The echo after %s comes at %s." % [found, job.from]
		var seconds: float = ms / (job.rate * job.top)
		if seconds < 0.4 or seconds > 6.0:
			return "The echo takes %.1f s." % seconds
	return ""
