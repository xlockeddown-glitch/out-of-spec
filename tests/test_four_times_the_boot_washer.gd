extends RefCounted
## "Four Times the Boot Washer" (slice 1132): what grows by 16 and by 64, each wrong answer, each ending,
## saves, a guest at the right place and away from it, the foam on the farm, and both page sizes.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Q := preload("res://scripts/quest/washer_quest.gd")
const ID: String = Q.ID
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
const Beetles := preload("res://tests/test_how_many_beetles.gd")
const Umbrellas := preload("res://tests/test_the_flapping_umbrellas.gd")
var net := preload("res://tests/test_burrow_coop.gd").new()


static func _offer(farm: Node) -> void:
	Offers._before_washer(farm)
	farm.update_quests()
	farm.side_quests()


static func _spot(stage: String) -> Vector2:
	return TryoutCorner.NETTIE_AT if stage == "" else Q.FRONT


static func _stand(farm: Node, who: String, at: Vector2) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(at))


## Walks the quest as far as `stage`, each step from its own place.
static func _reach(farm: Node, who: String, stage: String) -> String:
	_offer(farm)
	for job: Array in [["side_step", "talk"], ["side_step", "open"], ["side_answer", -16.0], ["side_answer", 32.0], ["side_answer", 192.0], ["side_step", "play"]]:
		var now: String = farm.side_state[ID].stage
		if now == stage:
			_stand(farm, who, _spot(now))
			return ""
		_stand(farm, who, _spot(now))
		var reply: Dictionary = farm.call(job[0], ID, job[1])
		if not reply.ok:
			return "Stuck at '%s' on the way to %s: %s" % [now, stage, reply]
	_stand(farm, who, Q.FRONT)
	return "" if farm.side_state[ID].stage == stage else "Ended at %s, not %s." % [farm.side_state[ID].stage, stage]


# --- The sums ---------------------------------------------------------------------

## Counted here by stacking little washers, not by the quest's own powers.
func test_sides_grow_by_16_and_insides_by_64() -> String:
	var t: Dictionary = Q.tune()
	var side: int = 0
	var inside: int = 0
	for x: int in int(t.times):
		for y: int in int(t.times):
			side += 1
			for z: int in int(t.times):
				inside += 1
	if [Q.tiles(), Q.boxes()] != [side, inside]:
		return "Counted %d on a side and %d inside." % [side, inside]
	if [Q.right_for("soap"), Q.right_for("water")] != [side * int(t.soap), inside * int(t.water)]:
		return "The right answers are %d and %d." % [Q.right_for("soap"), Q.right_for("water")]
	# All six walls of a box that is `times` as large have the same share more surface.
	var little := Vector3(BootWasher.LITTLE)
	var big: Vector3 = little * float(t.times)
	var walls: Callable = func(box: Vector3) -> float: return 2.0 * (box.x * box.y + box.y * box.z + box.z * box.x)
	if not is_equal_approx(walls.call(big) / walls.call(little), side) or not is_equal_approx(big.x * big.y * big.z / (little.x * little.y * little.z), inside):
		return "The washers on the farm don't have these sizes."
	return "" if Q.used("soap") > Q.right_for("soap") and Q.used("water") < Q.right_for("water") else "Roz should have too much soap and too little water."


func test_no_wrong_answer_is_right() -> String:
	for stage: String in Q.ASKED:
		var hints: Dictionary[String, bool] = {}
		for wrong: Array in Q.tune()["wrong_" + stage]:
			if absf(wrong[0] - Q.right_for(stage)) <= Q.tune().off or hints.has(Q.hint(stage, wrong[0])) or Q.hint(stage, wrong[0]) == Q.hint(stage, 1.0):
				return "%s %s needs a reason of its own." % [stage, wrong]
			hints[Q.hint(stage, wrong[0])] = true
	return ""


# --- Alone ------------------------------------------------------------------------

func test_every_ending() -> String:
	for pick: String in Q.PICKS:
		var why: String = Solo.new()._with(func(farm: Node, who: String) -> String:
			Offers._before_washer(farm)
			var before: Array = [farm.credits, farm.lab_xp, farm.quest_point_total(who)]
			var stuck: String = _reach(farm, who, "home")
			if stuck != "":
				return stuck
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.pick != pick or Q.card(row).lines != [reply.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, "boots").ok:
				return "Lost the ending %s." % pick
			return "" if before == [farm.credits, farm.lab_xp - 60, farm.quest_point_total(who) - 1] and Q.foam(farm) == 0.0 else "Wrong pay for %s." % pick)
		if why != "":
			return why
	return ""


func test_wrong_numbers_say_why_and_cost_an_hour_once() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		for stage: String in Q.ASKED:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, stage)
			if stuck != "":
				return stuck
			for case: Array in Q.tune()["wrong_" + stage] + [[7.0, stage + "_other"]]:
				var clock: float = GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, float(case[0]))
				if reply.ok or reply.line != Q.line(case[1], Q._numbers()) or reply.line not in Q.card(farm.side_state[ID]).lines or farm.side_state[ID].stage != stage:
					return "%s %s: %s." % [stage, case, reply]
				if farm.side_answer(ID, float(case[0])).ok or not is_equal_approx(GameClock.elapsed_days - clock, SideCase.WRONG_DAYS):
					return "%s %s should cost one hour, once." % [stage, case]
			# What a friend sent for the stage before changes nothing and costs nothing.
			var held: Array = [farm.side_state[ID].duplicate(), GameClock.elapsed_days]
			for late: float in [-16.0, 0.0, -32.0] + ([32.0] if stage == "water" else []):
				if farm.side_answer(ID, late).ok or [farm.side_state[ID], GameClock.elapsed_days] != held:
					return "%s at %s should change nothing." % [late, stage]
			if not farm.side_answer(ID, Q.right_for(stage) + 0.4).ok:
				return "The right %s was refused." % stage
		return "")


func test_steps_only_in_their_turn() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		for stage: String in ["", "plug", "tiles", "soap", "water", "fill", "home"]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, stage)
			if stuck != "":
				return stuck
			_stand(farm, who, _spot(stage))
			var clock: float = GameClock.elapsed_days
			for arg: String in ["talk", "open", "serve", "play"]:
				if Q.STEPS.get(stage, [""])[0] != arg and farm.side_step(ID, arg).ok:
					return "'%s' took the step %s." % [stage, arg]
			if stage != "home" and farm.side_choose(ID, "boots").ok:
				return "'%s' took a choice." % stage
			if stage not in Q.ASKED and (farm.side_answer(ID, 15.0).ok or farm.side_answer(ID, 32.0).ok):
				return "'%s' took a number." % stage
			if farm.side_state[ID].stage != stage or GameClock.elapsed_days != clock:
				return "'%s' changed or cost time: %s." % [stage, farm.side_state[ID]]
		return "")


# --- Saves ------------------------------------------------------------------------

func test_every_stage_is_saved() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		for case: Array in [["plug", 0.0], ["tiles", 0.0], ["soap", 128.0], ["water", 48.0], ["fill", 0.0], ["home", 0.0]]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var stuck: String = _reach(farm, who, case[0])
			if case[1] > 0.0:
				farm.side_answer(ID, case[1])
			var before: Dictionary = farm.side_state[ID].duplicate()
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			if stuck + why != "" or farm.side_state[ID] != before or farm.side_state[ID].stage != case[0]:
				return "Lost %s by a reload: %s %s %s." % [case, stuck, why, farm.side_state[ID]]
		return "")


func test_an_older_save_gets_a_clean_row_and_no_washer_before_the_offer() -> String:
	return Solo.new()._with(func(farm: Node, _who: String) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		saved.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.side_state.get(ID) != SideCase.EMPTY or Q.is_up(farm):
			return "An older save needs a clean row and a clean yard. " + why
		_offer(farm)
		return "" if Q.is_up(farm) and Q.foam(farm) == 1.0 else "The offer brings the washer.")


func test_it_comes_after_the_umbrellas() -> String:
	return Solo.new()._with(func(farm: Node, who: String) -> String:
		var stuck: String = Umbrellas._reach(farm, who, "home")
		if stuck != "" or farm.quest_state.has(ID):
			return stuck + " The washer came too early."
		farm.side_choose(Umbrellas.ID, "lamps")
		farm.update_quests()
		if not farm.quest_state.has(ID) or TryoutCorner.page_for(farm) != ID:
			return "The washer should come after the umbrellas."
		farm.side_step(ID, "talk")
		return "" if TryoutCorner.page_for(farm) == "" and TryoutCorner.small_talk(farm) == Q.line("wait_talk") else "Nettie should send people on to the washer.")


# --- A guest ----------------------------------------------------------------------

func test_a_guest_can_do_it_all_and_only_from_the_right_place() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		for job: Array in [[&"side_step", "talk", true], [&"side_step", "open", true], [&"side_answer", -16.0, true], [&"side_answer", 128.0, false], [&"side_answer", 32.0, true],
				[&"side_answer", 48.0, false], [&"side_answer", 192.0, true], [&"side_step", "play", true], [&"side_choose", "foam", true]]:
			var spot: Vector2 = _spot(farm.side_state[ID].stage)
			var fault: String = Umbrellas._refused_elsewhere(net, farm, guest, ID, job, spot)
			if fault != "":
				return fault
			net._walk(who, spot)
			var reply: Variant = net._ask(guest, job[0], [ID, job[1]])
			var row: Dictionary = farm.side_state[ID]
			if not reply is Dictionary or reply.ok != job[2] or row.by != who:
				return "Host missed %s: %s" % [job, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == row):
				return "The guest's copy missed %s." % [job]
		return "" if farm.side_state[ID].pick == "foam" and QuestEngine.is_done(farm, ID) else "Lost the guest's choice.")


# --- On the farm ------------------------------------------------------------------

func _start() -> void:
	GameState.side_state = SideCase.clean()
	_offer(GameState)


func test_the_real_way_through_it_with_e() -> String:
	# The test window is tiny without a screen, so the mouse needs a real size to aim at.
	var root: Window = Engine.get_main_loop().root
	var held: Array = [root.size, root.content_scale_size]
	root.size = Vector2i(1280, 720)
	root.content_scale_size = GameSettings.units_for(root.size)
	var why: String = await Ground.new()._on_the_farm(_by_hand, _start)
	root.size = held[0]
	root.content_scale_size = held[1]
	return why


func _by_hand(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	var pages := preload("res://tests/test_side_card_ui.gd").new()
	pages.root = root
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	root.push_input(world._press(KEY_E))
	await world._frames(4)
	var page := farm.get_child(-1) as SideCardUI
	if page == null or page.quest != ID:
		return "E at Nettie should open the washer's page."
	while Time.get_ticks_msec() < page._hold_until:
		await world._frames(1)
	pages._press(KEY_DOWN)
	pages._press(KEY_ENTER)
	await world._frames(3)
	page._close.pressed.emit()
	await world._frames(2)
	var why: String = await _at_washer(world, farm, "Pull the drain plug", "tiles")
	if why != "":
		return why
	await _at_washer(world, farm, "Look at the boot washer", "tiles")
	page = farm.get_child(-1) as SideCardUI
	if page == null or page.quest != ID:
		return "E at the washer should open its page."
	while Time.get_ticks_msec() < page._hold_until:
		await world._frames(1)
	# Two squares with the mouse, one taken away again, then rows with the keyboard.
	var section: Control = page._drawn
	for square: int in [0, 5, 5]:
		_click_at(section, section.middle_of(square))
		await world._frames(1)
	if section.laid.count(true) != 1 or not section.laid[0]:
		return "The mouse laid %s." % [section.laid]
	for i: int in Q.tune().times:
		for stop: Control in page._stops:
			if stop is Button and stop.text == PlayerText.glue(Q.line("lay_row")):
				stop.grab_focus()
		pages._press(KEY_ENTER)
		await world._frames(3)
	if GameState.side_state[ID].stage != "soap":
		return "A covered side did not reach the farm: %s." % [section.laid]
	GameState.side_state[ID].stage = "fill"
	page._close.pressed.emit()
	await world._frames(2)
	return await _at_washer(world, farm, "Fill the washer again", "home")


func _at_washer(world: RefCounted, farm: Node, verb: String, stage: String) -> String:
	await world._stand(Q.FRONT)
	if world._verb(farm) != verb:
		return "At the washer the prompt is '%s', not '%s'." % [world._verb(farm), verb]
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(4)
	return "" if GameState.side_state[ID].stage == stage else "'%s' did nothing." % verb


func test_the_foam_goes_as_the_quest_goes() -> String:
	return await Ground.new()._on_the_farm(_foam, _start)


func _foam(_world: RefCounted, farm: Node) -> String:
	var washer := farm.find_child("BootWasher", true, false) as BootWasher
	if washer == null or not washer.visible:
		return "The washer should be up."
	var count: Callable = func() -> int: return washer.heaps.filter(func(heap: Node3D) -> bool: return heap.visible).size()
	var all: int = BootWasher.HEAPS.size()
	@warning_ignore("integer_division")
	for case: Array in [["", "", all], ["plug", "", all], ["tiles", "", all / 2], ["fill", "", all / 2], ["home", "", 0], ["chosen", "boots", 0], ["chosen", "wheels", 0], ["chosen", "foam", 1]]:
		GameState.side_state[ID].merge({"stage": case[0], "pick": case[1]}, true)
		GameState.side_changed.emit()
		for i: int in 40:
			washer._process(0.1)
		if count.call() != case[2]:
			return "%s shows %d heaps of foam." % [case, count.call()]
		if [washer._boots.visible, washer._wheel.visible, washer._duck.visible] != [case[1] == "boots", case[1] == "wheels", case[1] == "foam"]:
			return "%s shows the wrong thing on the washer." % [case]
	return ""


func test_nothing_is_in_anybodys_way() -> String:
	var things: Array = [["the boot washer", Q.BIG, 1.1], ["the little washer", Q.SMALL, 0.35]]
	return Beetles.in_the_way(things)


func test_every_road_through_the_yard_stays_open() -> String:
	return await Ground.new()._on_the_farm(func(world: RefCounted, farm: Node) -> String:
		var washer := farm.find_child("BootWasher", true, false) as BootWasher
		for i: int in 4:
			await world._tree().physics_frame
		for solid: StaticBody3D in washer._solids:
			if solid.collision_layer != 1:
				return "%s isn't solid." % solid.get_parent().name
		return Beetles.roads_open(washer.get_world_3d().direct_space_state, Vector2(6, -43)), _start)


# --- The page ---------------------------------------------------------------------

func test_pages_fit_at_both_sizes() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [root.size, root.content_scale_size, Input.emulate_mouse_from_touch]
	Input.emulate_mouse_from_touch = true
	var why: String = await Ground.new()._on_the_farm(_pages, _start)
	root.size = held[0]
	root.content_scale_size = held[1]
	Input.emulate_mouse_from_touch = held[2]
	return why


func _pages(world: RefCounted, farm: Node) -> String:
	var root: Window = world._tree().root
	await world._stand(Q.FRONT)
	var touch := preload("res://tests/test_press_once.gd").new()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = size
		root.content_scale_size = GameSettings.units_for(size)
		SideCardUI.open_for(farm, ID, Q.card)
		var page := farm.get_child(-1) as SideCardUI
		var samples: Array = [["", 0.0, 0], ["plug", 0.0, 0], ["fill", 0.0, 0], ["home", 0.0, 0], ["chosen", 0.0, 0]]
		for stage: String in Q.ASKED:
			var longest: float = 7.0
			for wrong: Array in Q.tune()["wrong_" + stage]:
				if Q.hint(stage, wrong[0]).length() > Q.hint(stage, longest).length():
					longest = wrong[0]
			samples.append_array([[stage, 0.0, 0], [stage, longest, 1]])
		for sample: Array in samples + [["tiles", 0.0, 0]]:
			GameState.side_state[ID].merge({"stage": sample[0], "value": sample[1], "found": sample[2], "pick": "foam" if sample[0] == "chosen" else ""}, true)
			GameState.side_changed.emit()
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			var why: String = Beetles.reason_in_view(page) if sample[2] != 0 else ""
			if why == "":
				why = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		while Time.get_ticks_msec() < page._hold_until:  # A page that has just changed takes no press yet.
			await world._frames(1)
		for i: int in Q.tune().times:
			for stop: Control in page._stops:
				if stop is Button and stop.text == PlayerText.glue(Q.line("lay_row")):
					touch._tap(stop)
					break
			await world._frames(3)
		if GameState.side_state[ID].stage != "soap":
			return "Four rows at %s covered %s." % [size, page._drawn.laid]
		page.free()
	return ""


## A mouse click on one point of a drawn section.
func _click_at(section: Control, point: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = section.get_global_transform_with_canvas() * point
		event.global_position = event.position
		section.get_viewport().push_input(event, true)
