extends RefCounted
## What the tests of the four Field Day quests share (slice 1264).

const PhonePages := preload("res://tests/test_phone_readable.gd")
const Solo := preload("res://tests/test_loud_case.gd")
const Offers := Solo.Offers
const Ground := preload("res://tests/test_groundfall_ui.gd")
const Fit := preload("res://tests/test_which_winter.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390)]
## A step of a page that is played by hand, in seconds.
const STEP := 0.02

var root: Window
var page: SideCardUI
var _mouse := preload("res://tests/test_side_card_ui.gd").new()
var _touch := preload("res://tests/test_press_once.gd").new()


static func at_camp(farm: Node, who: String, where: String) -> void:
	farm._walkers().stand(who, ClaimPatch.ground(GroundfallCamp.stand_at(where)))


## A friend who stands beside `where` on the real farm, or who has left the game.
static func friend(where: String) -> void:
	CoopSession.players.erase("someone")
	GameState._walkers().out.erase("someone")
	if where != "":
		CoopSession.players.append("someone")
		at_camp(GameState, "someone", where)
		# Nobody sends word for this friend, so the farm would soon think that they had left.
		GameState._walkers()._heard_at["someone"] = Time.get_ticks_msec() + 600000


static func solo(body: Callable) -> String:
	return Solo.new()._with(body)


## A wrong answer: an hour, its own words, no way to pay for it twice.
static func miss(farm: Node, Q: GDScript, value: float, hint: String) -> String:
	var id: String = Q.ID
	var stage: String = farm.side_state[id].stage
	var time := GameClock.elapsed_days
	var reply: Dictionary = farm.side_answer(id, value)
	var row: Dictionary = farm.side_state[id]
	if reply.ok or row.stage != stage or reply.line != hint or hint == "" or hint.contains("{") or hint not in Q.card_of(farm, row).lines \
			or Q.card_of(farm, row).choices.has(value) or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
		return "Wrong hint or cost for %s at %s: %s" % [value, stage, reply]
	time = GameClock.elapsed_days
	if farm.side_answer(id, value).ok or GameClock.elapsed_days != time:
		return "The same wrong answer %s cost a second hour." % value
	return ""


## Nothing in `acts` may change anything now.
static func refused(farm: Node, id: String, acts: Array) -> String:
	var row: Dictionary = farm.side_state[id].duplicate()
	var time := GameClock.elapsed_days
	for act: Variant in acts:
		var reply: Dictionary = farm.side_choose(id, act) if act is String else farm.side_answer(id, act)
		if reply.ok or farm.side_state[id] != row or GameClock.elapsed_days != time:
			return "%s changed something at '%s'." % [act, row.stage]
	return ""


## Saves, loads and compares the quest's row.
static func again(farm: Node, who: String, id: String) -> String:
	var before: Dictionary = farm.side_state[id].duplicate()
	var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	at_camp(farm, who, FieldDay.GIVERS[id])
	return why if why != "" else "" if farm.side_state[id] == before else "Lost the row on reload: %s" % farm.side_state[id]


## Loads a book in which the quest's row was damaged.
static func damaged(farm: Node, who: String, id: String, row: Dictionary) -> String:
	var saved: Dictionary = farm.farm_to_dict()
	saved.side_state[id] = SideCase.EMPTY.merged(row, true)
	var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(saved)))
	at_camp(farm, who, FieldDay.GIVERS[id])
	return why


static func old_book(farm: Node, id: String) -> String:
	var saved: Dictionary = farm.farm_to_dict()
	saved.side_state.erase(id)
	saved.quest_state.erase(id)
	saved.quests_known.erase(id)
	var why: String = farm.farm_from_dict(saved)
	return why if farm.side_state.get(id) == SideCase.EMPTY else "An older book needs a clean row."


static func gate(before_it: Callable, before: Callable, id: String) -> String:
	return solo(func(farm: Node, _who: String) -> String:
		before_it.call(farm)
		farm.side_quests()
		if farm.quest_state.has(id):
			return "Offered too soon."
		before.call(farm)
		farm.side_quests()
		return "" if farm.quest_state.has(id) else "Never offered.")


## Every task as a guest, over the real connection: [action, argument, the stage after it]. An argument with the
## day in it is made when it is needed. Each is refused from
## anywhere else first.
static func guest_plays(net: RefCounted, Q: GDScript, before: Callable, tasks: Array) -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var id: String = Q.ID
		var giver: String = FieldDay.GIVERS[id]
		before.call(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		for task: Array in tasks:
			var args := [id, task[1].call() if task[1] is Callable else task[1]]
			var was: Dictionary = farm.side_state[id].duplicate()
			for away: String in ["home", "ferro", "transit", "camp"]:
				net._walk(who, Vector2.ZERO if away == "home" else GroundfallCamp.stand_at("ferro" if away == "ferro" else giver))
				if away == "transit":
					farm._in_transit[who] = 1
				if away == "camp":
					farm._campers[who] = true
					farm._beds().in_bed.append(who)
				var bad: Variant = farm.callv(task[0], args + [who]) if away == "camp" else net._ask(guest, task[0], args)
				farm._in_transit.erase(who)
				farm._campers.erase(who)
				farm._beds().in_bed.erase(who)
				if not bad is Dictionary or bad.ok or farm.side_state[id] != was:
					return "Accepted %s from %s." % [task, away]
			net._walk(who, GroundfallCamp.stand_at(giver))
			var reply: Variant = net._ask(guest, task[0], args)
			var row: Dictionary = farm.side_state[id]
			if not (reply is Dictionary and reply.ok) or row.by != who or row.stage != task[2] or row == was:
				return "The host missed %s: %s" % [task, reply]
			if not net._both(func() -> bool: return guest.commands.state.side_state[id] == row):
				return "The guest missed %s." % [task]
		return "" if farm.side_state[id].pick != "" and QuestEngine.is_done(farm, id) else "Lost the guest's choice.")


static func ready(before: Callable, id: String) -> void:
	GameState.side_state = SideCase.clean()
	Offers._before_bolt(GameState)
	before.call(GameState)
	GameState.side_quests()
	assert(GameState.quest_state.has(id))


# --- On the farm --------------------------------------------------------------------------

func camp_page(world: RefCounted, who: String) -> GroundfallUI:
	await world._stand(GroundfallCamp.stand_at(who))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return Ground.new()._screen(world)


## From the giver's own page into the quest with a controller, and back in on a later day.
func way_in(world: RefCounted, farm: Node, Q: GDScript) -> String:
	var id: String = Q.ID
	var giver: String = FieldDay.GIVERS[id]
	var camp: GroundfallUI = await camp_page(world, "ferro")
	if not camp or camp.button_for(id) != null or camp.button_for(SorryBoltQuest.ID) == null:
		return "Ferro keeps his own quests, and only those."
	camp.close()
	await world._frames(2)
	camp = await camp_page(world, giver)
	if not camp or camp.button_for(id) == null:
		return "%s needs a button." % giver
	camp.button_for(id).pressed.emit()
	await world._frames(4)
	page = farm.get_child(-1) as SideCardUI
	if not page or page.quest != id:
		return "Could not open the page."
	_mouse.root = world._tree().root
	_mouse._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN)
	_mouse._press(KEY_ENTER, JOY_BUTTON_A)
	await world._frames(3)
	if GameState.side_state[id].stage != "asked":
		return "Could not start with a controller."
	page._close.pressed.emit()
	await world._frames(2)
	if RoverController.input_blocked:
		return "The camp kept the controls."
	# Every game of the day at once, on a phone as well, and the way back into each of them.
	for quest: String in FieldDay.GIVERS:
		GameState.side_state[quest].merge({"stage": "chosen", "pick": _pick_of(quest), "value": 20.0 if quest == SlideQuest.ID else 0.0, "found": 0}, true)
		GameState.quest_state[quest] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": GameClock.get_day_index()}
	GameState.side_changed.emit()
	for size: Vector2i in SIZES:
		world._tree().root.size = size
		world._tree().root.content_scale_size = GameSettings.units_for(size)
		camp = await camp_page(world, giver)
		await world._frames(4)
		for quest: String in FieldDay.GIVERS:
			var button: Button = camp.button_for(quest) if camp else null
			if (button != null) != (FieldDay.GIVERS[quest] == giver):
				return "%s has the wrong buttons at %s." % [giver, size]
			if button != null:
				if button.text != PlayerText.glue(FieldDay.words_of(quest, "again")):
					return "The button for %s still asks for help." % quest
				button.grab_focus()
				await world._frames(3)
				if not world._tree().root.get_visible_rect().grow(0.5).encloses(button.get_global_rect()):
					return "%s is out of sight at %s: %s" % [quest, size, button.get_global_rect()]
		camp.close()
		await world._frames(2)
	return ""


static func _pick_of(quest: String) -> String:
	return {RopeScaleQuest.ID: "bell", SlideQuest.ID: "straw", SnailTrailQuest.ID: "comet", CatchStickQuest.ID: "snail"}[quest]


## Everything of `part` stays in the camp and off everybody's toes. Flags overhead may go over people.
static func clear_of(part: Node3D, low: bool = true) -> String:
	for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		for vertex: Vector3 in mesh.mesh.get_faces():
			var point := mesh.to_global(vertex)
			var at := Vector2(point.x, point.z)
			if not low and point.y > ClaimPatch.ground(at).y + 2.3:
				continue
			var near: Array = [[GroundfallCase.HATCH_AT, 2.0], [GroundfallCamp.POD_AT, 1.8], [RingCase.RADIO_AT, 0.5]]
			for who: String in GroundfallCase.PEOPLE:
				near.append([GroundfallCamp.stand_at(who), 0.45])
			if not GroundfallCamp.footprint().has_point(at) or DrawnPaths.on_drawn_path(at):
				return "%s is outside the camp or on a path at %s." % [mesh.name, at]
			for spot: Array in near:
				if at.distance_to(spot[0]) < spot[1]:
					return "%s is %.2f m from %s at %s." % [mesh.name, at.distance_to(spot[0]), spot[0], at]
	return ""


# --- A page played by hand ------------------------------------------------------------------

func open(world: RefCounted, farm: Node, Q: GDScript, size: Vector2i) -> void:
	root = world._tree().root
	root.size = size
	root.content_scale_size = GameSettings.units_for(size)
	_mouse.root = root
	_touch._root = root
	SideCardUI.open_for(farm, Q.ID, Q.card)
	page = farm.get_child(-1) as SideCardUI
	await frames(3)


func frames(count: int) -> void:
	for i: int in count:
		await root.get_tree().process_frame


func section() -> Control:
	return page._lines.get_parent().get_child(0) as Control


func show_row(id: String, sample: Array) -> void:
	GameState.side_state[id].merge({"stage": sample[0], "value": float(sample[1]), "found": sample[2], "pick": sample[3],
		"by": sample[4] if sample.size() > 4 else ""}, true)
	GameState.side_changed.emit()
	await frames(5)


## Each sample is the stage, `value`, `found`, the pick, and who did it last.
func all_fit(world: RefCounted, farm: Node, Q: GDScript, script: GDScript, samples: Array, costly: Array) -> String:
	var id: String = Q.ID
	await world._stand(GroundfallCamp.stand_at(FieldDay.GIVERS[id]))
	for size: Vector2i in SIZES:
		await open(world, farm, Q, size)
		for sample: Array in samples:
			await show_row(id, sample)
			var late: String = await PhonePages._until_the_phone_looks([page])
			if late != "":
				return "%s %s: %s" % [size, sample, late]
			if section() == null or section().get_script() != script or page._scroll.get_v_scroll_bar().visible:
				return "The drawing and the words need to fit together at %s, %s (%d px too tall)." % [size, sample,
						roundi(page._scroll.get_v_scroll_bar().max_value - page._scroll.size.y)]
			if page._shell.title.text.contains(PlayerText.glue(SideCase.words("cost"))) != (sample[0] in costly):
				return "The title is wrong about an hour at %s, %s." % [size, sample]
			for stop: Control in section().stops():
				if stop not in page._stops:
					return "No way to %s without a mouse." % stop
			for line: String in Q.card(GameState.side_state[id]).lines:
				if line.contains("{") or line.length() > 140 or Q.card(GameState.side_state[id]).lines.count(line) > 1:
					return "A bad line at %s: %s" % [sample, line]
			var why: String = await Fit.new()._fits(page, false)
			if why != "":
				return "%s %s: %s" % [size, sample, why]
		page.free()
	return ""


## The farm takes nothing from this player for as long as `away` is true.
static func away(is_away: bool) -> void:
	if is_away:
		GameState._in_transit[GameState.local_player_id] = 1
	else:
		GameState._in_transit.erase(GameState.local_player_id)


func find(caption: String) -> Button:
	for stop: Control in page._stops:
		if stop is Button and stop.is_visible_in_tree() and stop.text == PlayerText.glue(caption):
			return stop
	return null


## Presses or lets go of `button` by "mouse", "touch", "keys" or "pad".
func push(button: Control, down: bool, how: String) -> void:
	match how:
		"touch": _touch._touch(button, down)
		"mouse":
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			event.position = button.get_global_rect().get_center()
			event.global_position = event.position
			event.pressed = down
			root.push_input(event, true)
		_:
			if down:
				button.grab_focus()
			var event: InputEvent
			if how == "pad":
				event = InputEventJoypadButton.new()
				event.button_index = JOY_BUTTON_A
			else:
				event = InputEventKey.new()
				event.keycode = KEY_ENTER
				event.physical_keycode = KEY_ENTER
			event.pressed = down
			root.push_input(event)


func press(caption: String, how: String) -> String:
	page._hold_until = 0
	var button := find(caption)
	if button == null:
		return "No button '%s'." % caption
	push(button, true, how)
	push(button, false, how)
	await frames(4)
	return ""


## Lets the drawing go on by `time` seconds in even steps, however fast this machine is.
func run(time: float) -> void:
	var drawing := section()
	drawing.set_process(false)
	page._hold_until = 0
	for i: int in ceili(time / STEP):
		drawing._process(STEP)
	await frames(2)
