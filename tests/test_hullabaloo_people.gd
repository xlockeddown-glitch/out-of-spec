extends "res://tests/test_hullabaloo_run_coop.gd"
## Slice 430 part 2: Fizz and Otto in Ta-Dah, ConversationUI story lines, CurioBenchUI quest
## gadgets, ReturnsMountain quest shelf, slam cards, keyboard/mouse/pad, and co-op sync.

const Town := preload("res://tests/test_hullabaloo_town.gd")
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")

signal _host_wait(reply: Variant)

var _helper: StateHelper = StateHelper.new()


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body` on a town with the local player on Hullabaloo, then puts the game state back.
func _kept(body: Callable) -> String:
	var caller := GameState.bunting_caller
	var seen := GameState.bunting_welcome_seen
	GameState.bunting_caller = ""
	GameState.bunting_welcome_seen = false
	var problem: String = await _helper._with_state(func() -> String:
		GameState.player_places[GameState.local_player_id] = [Shuttle.HULLABALOO, 0]
		return await body.call())
	GameState.bunting_caller = caller
	GameState.bunting_welcome_seen = seen
	return problem


func _run_hub(body: Callable) -> String:
	var caller := GameState.bunting_caller
	var problem: String = await Town.new()._on(func(hub: HullabalooHub, left: Array[String]) -> String:
		return await body.call(hub, left))
	GameState.bunting_caller = caller
	return problem


func _press_conv_first(conv: ConversationUI) -> void:
	if not conv._stops.is_empty():
		conv._stops[0].grab_focus()
		conv._stops[0].pressed.emit()


func _conv_text(conv: Node) -> String:
	var all := PackedStringArray()
	for node: Control in conv.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and (node is Label or node is Button):
			all.append(str(node.get(&"text")))
	return "\n".join(all)


func _bench_button(bench: CurioBenchUI, key: String) -> Button:
	for button: Button in bench.find_children("*", "Button", true, false):
		if button.get_meta(&"station_key", "") == key and button.is_visible_in_tree():
			return button
	return null


## Presses a bench button and lets the answer arrive. "" or why it could not be pressed.
func _bench_press(bench: CurioBenchUI, key: String) -> String:
	var btn := _bench_button(bench, key)
	if btn == null:
		return "No '%s' button on the bench. It shows: %s" % [key, _conv_text(bench).replace("\n", " | ").left(300)]
	if btn.disabled:
		return "The '%s' button is dead." % key
	btn.grab_focus()
	btn.pressed.emit()
	await _frames(2)
	return ""


## Each step is a button key to press, or [number, kind] to type. "" or the first thing that went wrong.
func _bench_steps(bench: CurioBenchUI, steps: Array) -> String:
	for step: Variant in steps:
		if step is Array:
			_bench_type(bench, float(step[0]), str(step[1]))
			await _frames(1)
			continue
		var problem: String = await _bench_press(bench, str(step))
		if problem != "":
			return problem
	return ""


func _bench_type(bench: CurioBenchUI, value: float, kind: String) -> void:
	var places: int = int(CurioCase.kind(kind).decimals) + int(kind == CurioCase.SCALE)
	for ch: String in SP811.number(value, places):
		var ev := InputEventKey.new()
		ev.pressed = true
		match ch:
			SP811.MINUS:
				ev.keycode = KEY_MINUS
			".":
				ev.keycode = KEY_PERIOD
			_:
				ev.keycode = KEY_0 + int(ch)
		bench.get_viewport().push_input(ev)


func test_fizz_and_otto_reachable_and_not_overlapping_in_town() -> String:
	return await _run_hub(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var cells: Dictionary[Vector2, bool] = await Town.new()._walkable(hub)
		for id: String in [Hullabaloo.FIZZ, Hullabaloo.OTTO]:
			var click: Clickable = hub.person_clicks.get(id)
			var fig: NpcFigure = hub.people.get(id)
			if click == null or fig == null or click.verb != NpcTalk.verb(id):
				return "%s missing figure or Talk verb." % id
			var spot_name: String = "Fizz" if id == Hullabaloo.FIZZ else "Otto"
			var flat: Vector2 = HullabalooHub.FIZZ_AT if id == Hullabaloo.FIZZ else HullabalooHub.OTTO_AT
			var near_count: int = 0
			for offset: Vector2 in [Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0),
					Vector2(0.8, 0.8), Vector2(-0.8, 0.8), Vector2(0.8, -0.8), Vector2(-0.8, -0.8)]:
				var cell: Vector2 = ((flat + offset) / Town.CELL_M).round() * Town.CELL_M
				if cells.has(cell):
					near_count += 1
			if near_count < 6:
				return "%s is blocked or inside a prop (%d free cells round them)." % [id, near_count]
			# Mood refresh covers all three.
			GameState.npc_moods[id] = { "mood": "delighted" if id == Hullabaloo.FIZZ else "pleased", "strength": 10, "reason": "Test", "fired": {} }
			GameState.npc_moods_changed.emit()
			if fig.mood() == "neutral":
				return "%s did not refresh mood." % id
		# Otto and Bench clickables must not overlap, and from Bench both are in reach.
		var otto_click: Clickable = hub.person_clicks[Hullabaloo.OTTO]
		var bench_click: Clickable = hub.place_clicks["Bench"]
		if otto_click.global_position.distance_to(bench_click.global_position) < 2.0:
			return "Otto and Bench clickables are too close."
		hub.walker.global_position = hub._spots()["Bench"]
		if not hub._in_reach("Bench") or not hub._in_reach("Otto"):
			return "From the bench, the walker must reach both Bench and Otto."
		return "")


func test_ottos_card_shows_once_and_never_over_screens() -> String:
	var path: String = GameSettings.path
	GameSettings.path = "user://test_hullabaloo_people_cards.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var problem: String = await _run_hub(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var otto_card: Dictionary = DataManager.get_record(&"slam_cards", Hullabaloo.OTTO, "cards")
		var fizz_card: Dictionary = DataManager.get_record(&"slam_cards", Hullabaloo.FIZZ, "cards")
		var big_loud: Dictionary = DataManager.get_record(&"slam_cards", "big_loud", "cards")
		if otto_card.get("later", false) or fizz_card.get("later", false) or big_loud.get("later", false):
			return "Card flags wrong: otto=%s fizz=%s big_loud=%s" % [otto_card, fizz_card, big_loud]
		hub.walker.global_position = HullabalooTown.spot(HullabalooHub.OTTO_AT + Vector2(4.0, 0.0))
		hub._process(0.05)
		if not hub.slam_card.visible or hub.slam_card._headline.text != "OTTO":
			return "Otto's slam card did not show."
		hub.slam_card._process(3.0)
		hub._hailed_people[Hullabaloo.OTTO] = false
		hub.walker.global_position = HullabalooTown.spot(HullabalooHub.OTTO_AT + Vector2(4.0, 0.0))
		hub._process(0.05)
		if hub.slam_card.visible:
			return "Otto's slam card showed twice."
		return "")
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = path
	GameSettings.reset()
	return problem


func test_bunting_welcomes_the_first_caller_once() -> String:
	return await _run_hub(func(hub: HullabalooHub, _left: Array[String]) -> String:
		GameState.hullabaloo_state = { "stage": "landed", "clock_done": false }
		hub.walker.global_position = hub._spots()["Bunting"]
		var welcome: String = PlayerText.glue(HullabalooCase.line("bunting_landed"))
		for visit: int in 2:
			hub.bunting_click.clicked.emit()
			await _frames(3)
			var conv := _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if conv == null:
				return "Bunting did not open."
			var shown: String = _conv_text(conv)
			conv.free()
			if not GameState.talked_today(Hullabaloo.BUNTING):
				return "The welcome missed the daily hello."
			if GameState.hullabaloo_stage != "met_bunting" or shown.count(welcome) != 1 - visit or "Otto" not in welcome:
				return "Wrong welcome on visit %d: %s" % [visit + 1, shown]
		return "")


func test_bunting_refusals_close_the_talk_and_the_second_caller_can_try_again() -> String:
	return await _kept(func() -> String:
		var held_remote := FarmCommands.remote
		var held_waiting := FarmCommands._waiting
		var me: String = GameState.local_player_id
		GameState._talked_on.erase(me)
		GameState.hullabaloo_state = { "stage": "landed", "clock_done": false }
		var notes: Array[String] = []
		var hear := func(line: String) -> void: notes.append(line)
		GameState.phone_message.connect(hear)
		var problems: Array[String] = []
		for why: String in [CurioCase.line("not_here"), FarmCommands.WAITING_TEXT, "Not connected to the host.",
				FarmCommands.MAYBE_DONE_TEXT, HullabalooCase.line("not_ready")]:
			# The host has left town, or the guest is still waiting for news from there.
			FarmCommands.guest = why != CurioCase.line("not_here")
			GameState.player_places[me] = [Shuttle.HULLABALOO if FarmCommands.guest else ZonePresence.FARM, 0]
			FarmCommands._waiting = why == FarmCommands.WAITING_TEXT
			FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return await _host_wait
			if why == "Not connected to the host.":
				FarmCommands.remote = Callable()
			notes.clear()
			var conv := ConversationUI.new()
			conv.npc_id = Hullabaloo.BUNTING
			conv._character = NpcMoods.definition(conv.npc_id)
			_tree().root.add_child(conv)
			if why == HullabalooCase.line("not_ready"):
				GameState.bunting_caller = "friend"
				await _sync("met_bunting")  # A friend got there first.
				_host_wait.emit(why)
			elif why == FarmCommands.MAYBE_DONE_TEXT:
				_host_wait.emit(null)
			if notes != [why] or not conv._closing or conv._reply != "":
				problems.append("Expected a phone message and a closed talk for '%s', got %s." % [why, notes])
			conv.free()
		notes.clear()
		var asked: Array[StringName] = []
		FarmCommands.remote = func(action: StringName, _args: Array) -> String:
			asked.append(action)
			return ""
		ConversationUI.open_for(GameState, Hullabaloo.BUNTING)
		var screen := _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if screen == null or screen._closing or screen._reply != "" or asked != [&"talk_to_npc"] or not notes.is_empty():
			problems.append("After sync the second caller should get an ordinary hello: %s %s." % [asked, notes])
		if screen != null:
			screen.free()
		GameState.phone_message.disconnect(hear)
		FarmCommands.remote = held_remote
		FarmCommands._waiting = held_waiting
		return "\n".join(problems))


func test_guest_gets_buntings_welcome_once_even_if_the_reply_is_lost() -> String:
	return await _kept(func() -> String:
		var held_remote := FarmCommands.remote
		var held_id := GameState.local_player_id
		var gid := "player_2"
		GameState.local_player_id = gid
		GameState.player_places[gid] = [Shuttle.HULLABALOO, 0]
		var welcome := PlayerText.glue(HullabalooCase.line("bunting_landed"))
		# A guest clock keeps running toward the last word from a host. Forget the one
		# an earlier guest test left, or the day changes halfway through this talk.
		GameClock._host_days = GameClock.elapsed_days
		GameClock._host_limit = GameClock.elapsed_days
		var problems: Array[String] = []
		for order: String in ["timeout first", "sync then timeout", "sync then reply", "reply first"]:
			var host: GameStateScript = GameStateScript.new()
			host.build_registry()
			host.player_places[gid] = [Shuttle.HULLABALOO, 0]
			host.hullabaloo_state = { "stage": "landed", "clock_done": false }
			GameState.hullabaloo_state = host.hullabaloo_state.duplicate()
			GameState._talked_on.erase(gid)
			GameState.bunting_caller = ""
			GameState.bunting_welcome_seen = false
			FarmCommands.guest = true
			var asked: Array[StringName] = []
			FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
				asked.append(action)
				if asked.size() > 1:
					return ""
				FarmCommands.guest = false
				var said: String = host.hullabaloo_talk(args[0], gid)
				FarmCommands.guest = true
				await _host_wait
				if "timeout" in order:
					return null
				return said
			ConversationUI.open_for(GameState, Hullabaloo.BUNTING)
			var conv := _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if order == "timeout first":
				_host_wait.emit(null)
				if not conv._closing or conv._reply != "":
					problems.append("A timeout before sync should close the talk.")
				conv.free()
			elif order == "reply first":
				_host_wait.emit(null)
				if _conv_text(conv).count(welcome) != 1:
					problems.append("The welcome should show before the farm catches up.")
				conv.free()
				ConversationUI.open_for(GameState, Hullabaloo.BUNTING)
				conv = _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			GameState._talked_on = host._talked_on.duplicate(true)
			GameState.bunting_caller = host.bunting_caller
			await _sync(host.hullabaloo_stage)
			await _frames(1)
			if order == "timeout first":
				ConversationUI.open_for(GameState, Hullabaloo.BUNTING)
				conv = _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			elif order.begins_with("sync"):
				if welcome not in _conv_text(conv):
					problems.append("The farm should show the welcome while the reply is missing.")
				_host_wait.emit(null)
			if conv._closing or _conv_text(conv).count(welcome) != int(order != "reply first"):
				problems.append("Missing or repeated welcome with %s." % order)
			conv.free()
			ConversationUI.open_for(GameState, Hullabaloo.BUNTING)
			conv = _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if welcome in _conv_text(conv) or asked != [&"hullabaloo_talk"] or host.action_count("talk_npc", gid) != 1:
				problems.append("Another welcome or hello with %s: %s." % [order, asked])
			conv.free()
			host.free()
		GameState.local_player_id = held_id
		FarmCommands.remote = held_remote
		return "\n".join(problems))


func test_whole_line_through_hub_conversation_and_bench() -> String:
	return await _run_hub(func(hub: HullabalooHub, _left: Array[String]) -> String:
		GameState.hullabaloo_state = { "stage": "landed", "clock_done": false }
		var tree := _tree()
		# 1. Talk to Bunting, Otto, Fizz through the hub clickables and ConversationUI.
		for step: Array in [[hub.bunting_click, "Bunting", "met_bunting"],
				[hub.person_clicks[Hullabaloo.OTTO], "Otto", "met_otto"],
				[hub.person_clicks[Hullabaloo.FIZZ], "Fizz", "sampled"]]:
			hub.walker.global_position = hub._spots()[step[1]]
			(step[0] as Clickable).clicked.emit()
			await _frames(3)
			var conv := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if conv == null:
				return "ConversationUI did not open for %s." % step[1]
			_press_conv_first(conv)
			await _frames(2)
			conv.free()
			if GameState.hullabaloo_stage != step[2]:
				return "Expected stage %s after %s, got %s." % [step[2], step[1], GameState.hullabaloo_stage]
		# 2. Open the bench, read both baths, prove Whisperer.
		hub.walker.global_position = hub._spots()["Bench"]
		hub.place_clicks["Bench"].clicked.emit()
		await _frames(3)
		var bench := tree.get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		if bench == null:
			return "Bench did not open."
		var said: String = await _bench_steps(bench, ["whisperer", "read_baths", "two_baths", [20.0, CurioCase.THERMOMETER], "prove"])
		if said != "":
			bench.free()
			return said
		bench.free()
		if GameState.hullabaloo_stage != "solved":
			return "Whisperer did not solve."
		# 3. Talk to Fizz and Otto to get the three boxes.
		for step: Array in [[hub.person_clicks[Hullabaloo.FIZZ], "Fizz", "told_fizz"],
				[hub.person_clicks[Hullabaloo.OTTO], "Otto", "three_boxes"]]:
			hub.walker.global_position = hub._spots()[step[1]]
			(step[0] as Clickable).clicked.emit()
			await _frames(3)
			var conv := tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			_press_conv_first(conv)
			await _frames(2)
			conv.free()
		if GameState.hullabaloo_stage != "three_boxes":
			return "Expected three_boxes, got %s." % GameState.hullabaloo_stage
		# 4. Open the bench, solve scale, clock, gray, and pin to shelf.
		hub.walker.global_position = hub._spots()["Bench"]
		hub.place_clicks["Bench"].clicked.emit()
		await _frames(3)
		bench = tree.get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		said = await _bench_steps(bench, ["scale", "five_weighings", [0.412, CurioCase.SCALE], "prove", "next",
				"clock", "two_runs", [259.0, CurioCase.CLOCK], "prove", "next",
				"gray", "two_baths", [20.0, CurioCase.THERMOMETER], "prove", "next", "pin_shelf"])
		if said != "":
			bench.free()
			return said
		bench.free()
		if GameState.hullabaloo_stage != "shelved":
			return "Expected shelved, got %s." % GameState.hullabaloo_stage
		# 5. Brag Shelf shows the pinned gray box and its sentence.
		hub.walker.global_position = hub._spots()["BragShelf"]
		hub.mountain.shelf_click.clicked.emit()
		await _frames(2)
		if hub.mountain._quest_slot.get_node_or_null(^"Parcel") == null or not hub._hint.text.contains("TRUTH STAMP"):
			return "Brag Shelf did not show the pinned gray box: '%s'" % hub._hint.text
		return "")


func test_keyboard_only_can_talk_and_use_bench() -> String:
	return await _run_hub(func(hub: HullabalooHub, _left: Array[String]) -> String:
		GameState.hullabaloo_state = { "stage": "landed", "clock_done": false }
		hub.walker.global_position = hub._spots()["Bunting"]
		var interact := InputEventKey.new()
		interact.keycode = KEY_E
		interact.physical_keycode = KEY_E
		interact.pressed = true
		hub._unhandled_input(interact)
		await _frames(3)
		var conv := _tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
		if conv == null:
			return "Keyboard E did not open Bunting's talk."
		var accept := InputEventKey.new()
		accept.keycode = KEY_ENTER
		accept.pressed = true
		conv.get_viewport().push_input(accept)
		await _frames(3)
		if GameState.hullabaloo_stage != "met_bunting":
			return "Keyboard Enter did not take the story talk, stage is %s." % GameState.hullabaloo_stage
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		if is_instance_valid(conv) and not conv._closing:
			_tree().root.push_input(esc)
			await _frames(3)
		if is_instance_valid(conv):
			conv.free()
			return "Keyboard Escape did not close the talk."
		# Then the bench, by keyboard alone.
		hub.walker.global_position = hub._spots()["Bench"]
		hub._unhandled_input(interact)
		await _frames(3)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		if bench == null:
			return "Keyboard E did not open the bench."
		_tree().root.push_input(esc)
		await _frames(3)
		if is_instance_valid(bench):
			bench.free()
			return "Keyboard Escape did not close the bench."
		return "")


func test_closing_screen_mid_answer_does_not_crash() -> String:
	return await _kept(func() -> String:
		var held_remote := FarmCommands.remote
		var held_guest := FarmCommands.guest
		GameState.hullabaloo_state = { "stage": "sampled", "clock_done": false }
		var waiting: Array[bool] = [false]
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			waiting[0] = true
			return await _host_wait
		var holder := Button.new()
		_tree().root.add_child(holder)
		CurioBenchUI.open_for(holder)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		var problem: String = ""
		if bench == null:
			problem = "The bench did not open."
		else:
			var btn := _bench_button(bench, "read_baths")
			if btn == null:
				problem = "No read_baths button."
			else:
				btn.pressed.emit()
				await _frames(1)
				if not waiting[0] or not bench._busy:
					problem = "The request should be waiting for the host with the bench busy."
			bench.free()
		_host_wait.emit("")
		await _frames(2)
		holder.free()
		FarmCommands.remote = held_remote
		FarmCommands.guest = held_guest
		if problem == "" and (RoverController.input_blocked or _tree().get_first_node_in_group(CurioBenchUI.GROUP) != null):
			problem = "Closing the bench must hand the walker back."
		return problem)


func test_guest_sees_synced_shelf_and_bench_state() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		var hid: String = farm.local_player_id
		_land_run(farm, [gid, hid])
		if not _run_same(guest):
			return "Landing did not sync."
		var said: Variant = _ask(guest, &"hullabaloo_talk", ["bunting"])
		if said != HullabalooCase.line("bunting_landed") or farm.hullabaloo_stage != "met_bunting" or not _run_same(guest):
			return "Guest talk did not sync: %s" % said
		if HullabalooCase.conversation(guest.commands.state.hullabaloo_state)["speaker"] != "otto":
			return "Guest did not see Otto as next speaker."
		return "")


## "" or what is cut, lost or crossing in `screen`; its buttons must be seen without scrolling.
func _cut(screen: CanvasLayer, panel: Control, scroll: ScrollContainer, buttons: Array[Button], what: String) -> String:
	var view: Rect2 = panel.get_viewport().get_visible_rect().grow(1.0)
	if not view.encloses(panel.get_global_rect()):
		return "%s: panel off screen %s." % [what, panel.get_global_rect()]
	var seen: Array[Control] = []
	for node: Control in screen.find_children("*", "Control", true, false):
		if not node.is_visible_in_tree() or not (node is Label or node is Button):
			continue
		var rect: Rect2 = node.get_global_rect()
		var text: String = str(node.get(&"text"))
		var need: Vector2 = node.get_combined_minimum_size()
		if need.x > rect.size.x + 1.0 or need.y > rect.size.y + 1.0:
			return "%s: '%s' is cut, needs %s has %s." % [what, text.left(30), need, rect.size]
		if node is Label and (node as Label).get_visible_line_count() < (node as Label).get_line_count():
			return "%s: '%s' lost a line." % [what, text.left(30)]
		if not view.encloses(rect):
			return "%s: '%s' runs off the screen." % [what, text.left(30)]
	for button: Button in buttons:
		var rect: Rect2 = button.get_global_rect()
		var holder: Rect2 = scroll.get_global_rect() if scroll != null and scroll.is_ancestor_of(button) else panel.get_global_rect()
		if not holder.grow(1.0).encloses(rect):
			return "%s: action '%s' is out of reach at %s, room is %s." % [what, str(button.text).left(30), rect, holder]
		for other: Control in seen:
			if other.get_global_rect().intersects(rect):
				return "%s: '%s' covers '%s'." % [what, button.text.left(30), str(other.get(&"text")).left(30)]
		seen.append(button)
	return ""


func _small_screen(scale: float) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.size_2d_override = Vector2i(Vector2(1920, 1080) / scale)
	viewport.size_2d_override_stretch = true
	viewport.disable_3d = true
	_tree().root.add_child(viewport)
	return viewport


func test_conversation_fits_at_all_text_sizes() -> String:
	return await _kept(func() -> String:
		for scale: float in GameSettings.TEXT_SIZES:
			var viewport := _small_screen(scale)
			var combos: Array = []
			for pair: Array in [["landed", Hullabaloo.BUNTING], ["met_bunting", Hullabaloo.OTTO], ["met_otto", Hullabaloo.FIZZ],
					["sampled", Hullabaloo.FIZZ], ["read_two", Hullabaloo.OTTO], ["solved", Hullabaloo.FIZZ], ["told_fizz", Hullabaloo.OTTO], ["three_boxes", Hullabaloo.OTTO]]:
				combos.append(pair)
			for pair: Array in combos:
				GameState.hullabaloo_state = { "stage": pair[0], "clock_done": false }
				var conv := ConversationUI.new()
				conv.npc_id = pair[1]
				conv._character = NpcMoods.definition(pair[1])
				viewport.add_child(conv)
				await _frames(3)
				var scroll := conv._rows.get_parent() as ScrollContainer
				var buttons: Array[Button] = []
				buttons.assign(conv._stops)
				var problem: String = _cut(conv, conv._panel, scroll, buttons, "%s %s at %s" % [pair[1], pair[0], scale])
				# The other stages may offer nothing but Close; their words must still fit.
				if buttons.size() < 2 and pair[0] in ["landed", "met_bunting", "met_otto", "solved", "told_fizz"]:
					problem = "%s at %s (%s) shows no action besides Close." % [pair[1], scale, pair[0]]
				conv.free()
				if problem != "":
					viewport.free()
					return problem
			viewport.free()
		return "")


func test_bench_fits_at_all_text_sizes_with_quest_boxes() -> String:
	return await _kept(func() -> String:
		for scale: float in GameSettings.TEXT_SIZES:
			var viewport := _small_screen(scale)
			for stage: String in ["sampled", "read_two", "three_boxes", "gray_done"]:
				GameState.hullabaloo_state = { "stage": stage, "clock_done": false }
				var bench := CurioBenchUI.new()
				viewport.add_child(bench)
				await _frames(3)
				for key: String in ["", "whisperer", "gray", "shelf"]:
					if key != "" and _bench_button(bench, key) == null:
						continue
					if key != "":
						await _bench_press(bench, key)
					var buttons: Array[Button] = []
					for button: Button in bench.find_children("*", "Button", true, false):
						if button.is_visible_in_tree():
							buttons.append(button)
					var problem: String = _cut(bench, bench._panel, bench._scroll, buttons, "bench %s %s at %s" % [stage, key, scale])
					if problem != "":
						bench.free()
						viewport.free()
						return problem
				bench.free()
			viewport.free()
		return "")


func test_quest_answers_leave_no_boast_talk_and_say_an_hour_passed() -> String:
	return await _kept(func() -> String:
		GameState.hullabaloo_state = { "stage": "read_two", "clock_done": false }
		var holder := Button.new()
		_tree().root.add_child(holder)
		CurioBenchUI.open_for(holder)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		var problem: String = ""
		if bench == null:
			problem = "The bench did not open."
		else:
			problem = await _bench_steps(bench, ["two_baths", [20.10, CurioCase.THERMOMETER], "prove"])
			var said: String = _conv_text(bench)
			if problem == "" and (not said.contains(PlayerText.clean(HullabalooCase.line("wrong"))) or said.contains("[PLACEHOLDER]")):
				problem = "A wrong answer should say an hour passed in plain words: %s" % said.replace("\n", " | ").left(400)
			if problem == "":
				problem = await _bench_steps(bench, [[20.0, CurioCase.THERMOMETER], "prove"])
			said = _conv_text(bench)
			for banned: String in ["Boast", "carry", "Returns Mountain", "room for a gadget"]:
				if problem == "" and said.contains(banned):
					problem = "After Otto's box the bench talks of '%s': %s" % [banned, said.replace("\n", " | ").left(400)]
			if problem == "" and GameState.hullabaloo_stage != "solved":
				problem = "The right answer should solve it, stage is %s." % GameState.hullabaloo_stage
			bench.free()
		holder.free()
		return problem)


func test_a_friend_moving_the_quest_on_keeps_digits_and_leaves_no_dead_button() -> String:
	return await _kept(func() -> String:
		GameState.hullabaloo_state = { "stage": "read_two", "clock_done": false }
		var holder := Button.new()
		_tree().root.add_child(holder)
		CurioBenchUI.open_for(holder)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		var problem: String = ""
		if bench == null:
			problem = "The bench did not open."
		else:
			problem = await _bench_steps(bench, ["two_baths", [20.0, CurioCase.THERMOMETER]])
			var before: String = _conv_text(bench)
			# A friend's other news changes nothing here: what was typed stays.
			GameState.hullabaloo_changed.emit()
			await _frames(2)
			if problem == "" and _conv_text(bench) != before:
				problem = "A change that is not ours must not wipe the typed digits."
			# A friend solves it: the page must not crash or keep a dead Prove.
			GameState.hullabaloo_state = { "stage": "solved", "clock_done": false }
			GameState.hullabaloo_changed.emit()
			await _frames(2)
			for button: Button in bench.find_children("*", "Button", true, false):
				if problem == "" and button.is_visible_in_tree() and button.disabled and button != bench._close:
					problem = "A dead button is left: %s" % button.text
			if problem == "" and _bench_button(bench, "prove") != null:
				problem = "Prove should be gone once a friend solved it."
			bench.free()
		holder.free()
		return problem)


## Runs `body(hub)` in town with nobody met yet, and leaves this player's real settings alone.
func _unmet(body: Callable) -> String:
	var path: String = GameSettings.path
	GameSettings.path = "user://test_hullabaloo_people_queue.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var problem: String = await _run_hub(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return await body.call(hub))
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = path
	GameSettings.reset()
	return problem


func test_two_cards_never_show_at_once_and_a_hail_waits_for_its_card() -> String:
	return await _unmet(func(hub: HullabalooHub) -> String:
		var me: String = GameState.local_player_id
		var card: SlamCard = hub.slam_card
		CurioBenchUI.open_for(hub)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		if bench == null:
			return "The bench did not open."
		# Between Fizz and Otto, near enough for both to hail.
		hub.walker.global_position = HullabalooTown.spot((HullabalooHub.FIZZ_AT + HullabalooHub.OTTO_AT) * 0.5)
		if hub.distance_to("Fizz") > HullabalooHub.HAIL_M or hub.distance_to("Otto") > HullabalooHub.HAIL_M:
			bench.free()
			return "This spot should be in hailing range of both."
		hub._process(0.05)
		card._process(0.05)
		var early: bool = card.visible or not GameSettings.seen_slam_cards(me).is_empty() \
				or hub._hailed_people.get(Hullabaloo.FIZZ, false) or hub._hailed_people.get(Hullabaloo.OTTO, false)
		bench.free()
		if early:
			return "Nobody hails, and no card shows, over an open screen."
		card._process(0.05)
		hub._process(0.05)
		var seen: Array = GameSettings.seen_slam_cards(me)
		if not card.visible or seen.size() != 1 or seen[0] not in [Hullabaloo.FIZZ, Hullabaloo.OTTO]:
			return "Exactly one card should show once the screen is gone, seen: %s." % [seen]
		var first: String = seen[0]
		var second: String = Hullabaloo.OTTO if first == Hullabaloo.FIZZ else Hullabaloo.FIZZ
		var words: String = card._headline.text
		# Both offer again on every frame while the first card is up.
		for i: int in 3:
			hub._process(0.05)
			card._process(0.05)
		if not card.visible or card._headline.text != words or GameSettings.seen_slam_cards(me).size() != 1:
			return "The second card must not take the screen from the first."
		if not hub._hailed_people.get(first, false) or hub._hailed_people.get(second, false):
			return "Only the one whose card showed has hailed: %s." % [hub._hailed_people]
		# Out of hailing range, so only a card that was kept waiting can follow.
		hub.walker.global_position = HullabalooTown.spot(Vector2(0.0, 28.0))
		if hub.distance_to("Fizz") <= HullabalooHub.HAIL_M or hub.distance_to("Otto") <= HullabalooHub.HAIL_M:
			return "This spot should be out of hailing range."
		card._process(3.0)
		if not card.visible or card._headline.text == words or not GameSettings.seen_slam_cards(me).has(second):
			return "The second card should follow the first."
		var stood: String = card._headline.text
		card._process(3.0)
		hub.walker.global_position = HullabalooTown.spot((HullabalooHub.FIZZ_AT + HullabalooHub.OTTO_AT) * 0.5)
		hub._process(0.05)
		if card.visible or not hub._hailed_people.get(second, false):
			return "Nobody shows a card twice: %s." % stood
		return "")


func test_buntings_horn_sounds_once_and_waits_behind_a_screen() -> String:
	return await _unmet(func(hub: HullabalooHub) -> String:
		var sounds := hub.get_node_or_null(^"PlaceSounds") as PlaceSounds
		if sounds == null:
			return "The town has no sounds."
		var horns: Array[StringName] = []
		sounds.played.connect(func(sound: StringName) -> void:
			if sound == &"horn":
				horns.append(sound))
		# One frame of the town with nothing hushed or too soon, so only the hail decides.
		var step := func() -> void:
			sounds._hush_s = 0.0
			sounds._next_s.clear()
			hub.slam_card._process(0.05)
			hub._process(0.05)
			sounds._process(0.05)
		CurioBenchUI.open_for(hub)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		if bench == null:
			return "The bench did not open."
		hub.walker.global_position = HullabalooTown.spot(HullabalooHub.BUNTING_AT + Vector2(3.0, 0.0))
		for i: int in 3:
			step.call()
		var early: int = horns.size()
		bench.free()
		if early != 0:
			return "The horn sounded behind an open screen."
		for i: int in 3:
			step.call()
		if horns.size() != 1:
			return "The horn should sound once when the screen is gone, not %d times." % horns.size()
		hub.walker.global_position = HullabalooTown.spot(HullabalooHub.ARRIVE_FLAT)
		step.call()
		hub.walker.global_position = HullabalooTown.spot(HullabalooHub.BUNTING_AT + Vector2(3.0, 0.0))
		for i: int in 3:
			step.call()
		return "" if horns.size() == 1 else "The horn sounded again on the way back.")


## Opens the bench as a guest at `stage`, whose requests wait for _host_wait, and runs `body(bench)`.
## `finds` puts one untested gadget in the bag, so the tray has something besides Otto's boxes.
func _as_guest(stage: String, finds: bool, body: Callable) -> String:
	return await _kept(func() -> String:
		var held_remote := FarmCommands.remote
		GameState.curios = CurioCase.with_carried({}, CurioCase.find(GameState.world_seed, 0, 0).curio, GameState.local_player_id) if finds else {}
		GameState.hullabaloo_state = { "stage": stage, "clock_done": stage == "gray_done" }
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			return await _host_wait
		var holder := Button.new()
		_tree().root.add_child(holder)
		CurioBenchUI.open_for(holder)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		var problem: String = "The bench did not open."
		if bench != null:
			problem = await body.call(bench)
			bench.free()
		holder.free()
		FarmCommands.remote = held_remote
		FarmCommands.guest = false
		return problem)


## The farm's own news arriving at a guest.
func _sync(stage: String) -> void:
	GameState.hullabaloo_state = { "stage": stage, "clock_done": stage in ["gray_done", "shelved"] }
	GameState.hullabaloo_changed.emit()
	await _frames(1)


func _reply(answer: String) -> void:
	_host_wait.emit(answer)
	await _frames(1)


func _says(bench: CurioBenchUI, key: String) -> bool:
	return _conv_text(bench).contains(PlayerText.glue(CurioBenchUI.line(key)))


func test_a_refused_take_says_why_and_can_be_tried_again() -> String:
	return await _as_guest("sampled", false, func(bench: CurioBenchUI) -> String:
		var problem: String = await _bench_press(bench, "read_baths")
		if problem != "":
			return problem
		if not _bench_button(bench, "read_baths").disabled:
			return "The button should wait for the host."
		var why: String = HullabalooCase.line("not_ready")
		await _reply(why)
		if not _conv_text(bench).contains(PlayerText.glue(why)):
			return "The refusal is not shown: %s" % _conv_text(bench)
		for key: String in ["read_baths", "whisperer"]:
			var button := _bench_button(bench, key)
			if button == null or button.disabled:
				return "'%s' should work again after a refusal." % key
		return "")


func test_a_friend_acting_first_leaves_no_stale_refusal() -> String:
	var why: String = PlayerText.glue(HullabalooCase.line("not_ready"))
	var problem: String = await _as_guest("sampled", false, func(bench: CurioBenchUI) -> String:
		var said: String = await _bench_press(bench, "read_baths")
		if said != "":
			return said
		await _sync("read_two")
		await _reply(HullabalooCase.line("not_ready"))
		if _conv_text(bench).contains(why) or not _conv_text(bench).contains("40.50"):
			return "The friend's readings should show, with no refusal: %s" % _conv_text(bench)
		var next := _bench_button(bench, "two_baths")
		return "" if next != null and not next.disabled else "The new page must be ready to use.")
	if problem != "":
		return "Baths: " + problem
	for finds: bool in [false, true]:
		problem = await _as_guest("gray_done", finds, func(bench: CurioBenchUI) -> String:
			var said: String = await _bench_steps(bench, ["shelf", "pin_shelf"])
			if said != "":
				return said
			await _sync("shelved")
			await _reply(HullabalooCase.line("not_ready"))
			if _conv_text(bench).contains(why) or not _says(bench, "gone"):
				return "It should say the gadget moved on: %s" % _conv_text(bench)
			return "")
		if problem != "":
			return "Shelf (finds %s): %s" % [finds, problem]
	return ""


func test_pinned_stays_whichever_of_reply_and_state_comes_first() -> String:
	for finds: bool in [false, true]:
		for reply_first: bool in [true, false]:
			var problem: String = await _as_guest("gray_done", finds, func(bench: CurioBenchUI) -> String:
				var said: String = await _bench_steps(bench, ["shelf", "pin_shelf"])
				if said != "":
					return said
				if reply_first:
					await _reply("")
					if not _says(bench, "pinned"):
						return "The reply should say Pinned: %s" % _conv_text(bench)
					if _bench_button(bench, "pin_shelf") != null or _bench_button(bench, "shelf") != null:
						return "The pin must not be on offer again while the farm catches up."
					await _sync("shelved")
				else:
					await _sync("shelved")
					await _reply("")
				if not _says(bench, "pinned") or _says(bench, "gone"):
					return "It should say Pinned once both are here: %s" % _conv_text(bench)
				# Any later news.
				GameState.curios_changed.emit()
				await _sync("shelved")
				if not _says(bench, "pinned") or _says(bench, "gone"):
					return "Later news wiped Pinned: %s" % _conv_text(bench)
				if not finds:
					# A gadget found after the pinning still comes up on the page.
					GameState.curios = CurioCase.with_carried({}, CurioCase.find(GameState.world_seed, 0, 0).curio, GameState.local_player_id)
					GameState.curios_changed.emit()
					await _frames(1)
					if bench._boxes.is_empty() or not bench._boxes.has(bench._curio):
						return "A new gadget should be picked after Pinned: %s" % _conv_text(bench)
				return "")
			if problem != "":
				return "Finds %s, reply first %s: %s" % [finds, reply_first, problem]
	return ""


func test_the_boasts_come_back_after_the_last_quest_slip() -> String:
	return await _kept(func() -> String:
		GameState.curios = {}
		GameState.hullabaloo_state = { "stage": "read_two", "clock_done": false }
		var holder := Button.new()
		_tree().root.add_child(holder)
		CurioBenchUI.open_for(holder)
		var bench := _tree().get_first_node_in_group(CurioBenchUI.GROUP) as CurioBenchUI
		var problem: String = "The bench did not open."
		if bench != null:
			problem = await _bench_steps(bench, ["two_baths", [20.0, CurioCase.THERMOMETER], "prove"])
			if problem == "" and bench._boasts.visible:
				problem = "Otto's slip should hide the Boasts."
			if problem == "":
				problem = await _bench_press(bench, "next")
			if problem == "" and (not bench._boxes.is_empty() or not bench._boasts.visible):
				problem = "With no boxes left the Boasts should be back."
			bench.free()
		holder.free()
		return problem)
