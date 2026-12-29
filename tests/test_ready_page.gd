extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const ForageUIScript: GDScript = preload("res://scripts/ui/forage_ui.gd")
const Click: GDScript = preload("res://tests/helpers/click.gd")


func _fresh_settings() -> String:
	var held: String = MinigameSettings.path
	MinigameSettings.path = "user://test_ready_page_settings.cfg"
	MinigameSettings._loaded_from = ""
	MinigameSettings._file = null
	DirAccess.remove_absolute(MinigameSettings.path)
	return held


func _restore_settings(held: String) -> void:
	DirAccess.remove_absolute(MinigameSettings.path)
	MinigameSettings.path = held
	MinigameSettings._loaded_from = ""
	MinigameSettings._file = null


func _key(action: StringName, down: bool) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	return e


## A forage page on its Ready gate with a counter standing in for the host request. A page puts the
## input block back as it found it, so each test close()s its own page at once: one only queued for
## freeing still blocks when the next test opens a page, and the block then stays on.
func _page(counter: Array) -> Control:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var ui: Control = ForageUIScript.new()
	tree.root.add_child(ui)
	ui.begin_ready("Test find", "Cue.", func() -> void: counter[0] += 1)
	return ui


func test_ready_waits_for_a_second_press() -> String:
	var held: String = _fresh_settings()
	var sent: Array = [0]
	var ui: Control = _page(sent)
	var problem: String = ""
	if not "Ready?" in ui._hint.text:
		problem = "The page does not say Ready."
	# The press that opened the page is still down: it must not count.
	ui._ready_released = false
	ui._input(_key(&"interact", true))
	if sent[0] != 0 or not ui._ready_gate:
		problem = "A held opening press started the game."
	# Held until nothing is down: letting go arms it (the pad path polls this).
	if problem == "":
		ui._ready_released = false
		ui.tick_ready()
		if not ui._ready_released:
			problem = "Nothing held, but Ready stayed unarmed."
	if problem == "":
		ui._ready_released = false
		ui._input(_key(&"interact", false))
		if not ui._ready_released:
			problem = "Letting go did not arm Ready."
	if problem == "":
		ui._input(_key(&"interact", true))
		if sent[0] != 1 or ui._ready_gate:
			problem = "The second press did not start once (sent %d)." % sent[0]
	ui.close()
	_restore_settings(held)
	return problem


func test_close_on_ready_costs_nothing() -> String:
	var held: String = _fresh_settings()
	var sent: Array = [0]
	var ui: Control = _page(sent)
	ui._ready_released = true
	ui._input(_key(&"ui_cancel", true))
	var problem: String = ""
	if not ui._closed or sent[0] != 0:
		problem = "Close on Ready sent a start (%d) or stayed open." % sent[0]
	ui.queue_free()
	_restore_settings(held)
	return problem


func test_host_clock_starts_at_the_start_command() -> String:
	return _play(_clock_at_start)


func _clock_at_start(farm: GameStateScript, _guest: Node) -> String:
	var day: int = GameClock.get_day_index()
	var finds: Array[Dictionary] = Forage.for_day(farm.world_seed, day)
	if finds.is_empty():
		return "No forage finds."
	var find: Dictionary = finds[0]
	_walk(ME, find.at)
	if farm._foraging.has(ME):
		return "A turn existed before any start command."
	var start: Dictionary = farm.forage_start(str(find.id), day, 0, true, ME)
	if not bool(start.get("ok", false)):
		return "forage_start failed: %s" % start
	var age: int = Time.get_ticks_msec() - int(farm._foraging[ME].started)
	if age > 2000:
		return "The host clock began before the start command (%d ms)." % age
	return ""


func test_ready_cue_names_the_button_and_the_odd_find_lists_steps_in_order() -> String:
	var plain: String = ForageUIScript.ready_cue("brush", "[E]", false)
	if not plain.begins_with("[E] or click.") or "Watch" in plain:
		return "Plain cue wrong: %s" % plain
	if not ForageUIScript.ready_cue("dig", "[E]", true).begins_with("Watch first. "):
		return "The first time's cue does not say to watch."
	var odd: String = ForageUIScript.ready_cue("lucky", "[E]", false)
	var one: int = odd.find("1. Brush off")
	var two: int = odd.find("2. Dig around")
	var three: int = odd.find("3. Lift gently")
	if one < 0 or two < one or three < two:
		return "Odd find steps missing or out of order: %s" % odd
	return ""


func test_practice_once_per_kind_and_the_setting() -> String:
	var held: String = _fresh_settings()
	var problem: String = ""
	if not MinigameSettings.ask_before_quick():
		problem = "Ask before quick games must default on."
	elif MinigameSettings.practiced("forage_dig"):
		problem = "Dig practised before it was played."
	else:
		MinigameSettings.mark_practiced("forage_dig")
		if not MinigameSettings.practiced("forage_dig") or MinigameSettings.practiced("forage_brush"):
			problem = "Practice is not remembered once per kind."
	if problem == "":
		MinigameSettings.set_ask_before_quick(false)
		MinigameSettings._loaded_from = ""
		MinigameSettings._file = null
		if MinigameSettings.ask_before_quick():
			problem = "Setting off was not kept."
	_restore_settings(held)
	return problem


func test_two_players_one_find_second_is_told_kindly() -> String:
	return _play(_two_players_one_find)


func _two_players_one_find(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	var finds: Array[Dictionary] = Forage.for_day(farm.world_seed, day)
	if finds.is_empty():
		return "No forage finds."
	var find: Dictionary = finds[0]
	for id: String in [ME, who]:
		_walk(id, find.at)
	var host_took: String = farm.take_forage(str(find.id), day, ME)
	if farm.forage_start(str(find.id), day, 0, true, ME).get("ok", false):
		return "The find stayed after the host took it: %s" % host_took
	var guest_start: Dictionary = _ask(guest, &"forage_start", [str(find.id), day, 0, true])
	if bool(guest_start.get("ok", false)) or str(guest_start.get("reason", "")) == "":
		return "Slower guest should be told kindly that the find is gone: %s" % guest_start
	return ""


func test_a_pad_button_held_when_the_page_opens_does_not_count() -> String:
	var held: String = _fresh_settings()
	var was_active: bool = Pads.active
	Pads.active = true
	Input.action_press(&"interact")
	var sent: Array = [0]
	var ui: Control = _page(sent)
	var problem: String = ""
	ui.tick_ready()
	if ui._ready_released:
		problem = "A button still held armed Ready."
	if problem == "":
		ui._input(_key(&"interact", true))
		if sent[0] != 0:
			problem = "A held pad button started the game."
	Input.action_release(&"interact")
	if problem == "":
		ui.tick_ready()
		if not ui._ready_released:
			problem = "Letting go of the pad button did not arm Ready."
	if problem == "":
		ui._input(_key(&"interact", true))
		if sent[0] != 1:
			problem = "The next press after letting go did not start (sent %d)." % sent[0]
	Pads.active = was_active
	ui.close()
	_restore_settings(held)
	return problem


func test_mining_and_brushing_pages_share_the_same_still_start() -> String:
	var held: String = _fresh_settings()
	var problem: String = ""
	for script: GDScript in [load("res://scripts/ui/mining_ui.gd"), load("res://scripts/ui/shape_ui.gd")]:
		var sent: Array = [0]
		var ui: Control = script.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(ui)
		ui.begin_ready("Title", "Cue.", func() -> void: sent[0] += 1)
		ui._ready_released = true
		ui.tick_ready()
		if sent[0] != 0 or not "Ready?" in ui._hint.text:
			problem = "%s did not wait on Ready." % script.resource_path
		if problem == "":
			ui._input(_key(&"interact", true))
			if sent[0] != 1:
				problem = "%s second press did not start." % script.resource_path
		ui.close()
		if problem != "":
			break
	_restore_settings(held)
	return problem


## A page on its Ready gate, over a host stand-in that notes what it is asked. `body` gets
## the root and the list of asked actions. Everything it changes is put back.
func _as_guest(body: Callable) -> String:
	var held: String = _fresh_settings()
	var before: Array = [FarmCommands.guest, FarmCommands.remote, CoopWalkers.out.duplicate(true), GameState.place_of(GameState.local_player_id), GameSettings.reduced_effects(), GameClock.elapsed_days]
	var asked: Array[StringName] = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		asked.append(action)
		return {"ok": true, "style": "brush", "ticket": 42, "item": "Curly Stone", "band": 0}
	CoopWalkers.stand(GameState.local_player_id, Vector3.ZERO)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var out: Variant = await body.call(root, asked)
	FarmCommands.guest = before[0]
	FarmCommands.remote = before[1]
	CoopWalkers.out.assign(before[2])
	GameSettings.set_reduced_effects(before[4])
	GameClock.elapsed_days = before[5]
	_restore_settings(held)
	return out if out is String else "The test stopped early."


## What can not work is said at once, not after the still page.
func test_a_full_pack_or_low_skill_is_said_before_ready() -> String:
	return await _as_guest(_said_first)


func _said_first(root: Window, asked: Array[StringName]) -> String:
	var pack: Dictionary = GameState.walk_collectibles.duplicate()
	GameState.walk_collectibles.seed_stock = WalkAreaState.COUNT_MAX
	var said: Array[String] = []
	var find := ForageUI.new()
	root.add_child(find)
	find.done.connect(func(line: String) -> void: said.append(line))
	find._find = {"id": "packet_0", "kind": "packet", "at": Vector2.ZERO}
	for day: int in range(1, 100):
		if ForageBar.choose(GameState.world_seed, day, "packet_0", 1, true) == "brush":
			find._day = day
			break
	find._maybe_ready(true)
	GameState.walk_collectibles = pack
	var rock := MiningUI.new()
	root.add_child(rock)
	rock.done.connect(func(line: String) -> void: said.append(line))
	rock.start(null, {"id": "node", "min_level": 999, "tool": ""})
	var closed: bool = find._closed and rock._closed
	find.close()
	rock.close()
	await root.get_tree().process_frame
	return "" if closed and said.size() == 2 and not "" in said and asked.is_empty() else "Closed %s, said %s, asked %s." % [closed, said, asked]


## The real page of `game`, on Ready.
func _open_page(root: Window, game: String) -> GatherPanel:
	var page: GatherPanel = {"forage": ForageUI, "mine": MiningUI, "brush": ShapeUI}[game].new()
	root.add_child(page)
	page.set_process(false)
	match game:
		"forage":
			page._find = {"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}
			page.begin_ready("Stone", "Cue.", page._ask.bind(false))
		"mine":
			page.begin_ready("Mine deposit", "Cue.", func() -> void: FarmCommands.request(&"mine_start", ["mine", "node", MinigameSettings.Mode.STANDARD]))
		"brush":
			var at: Vector2 = OldShapes.sites(GameState.world_seed, GameClock.get_day_index())[0]
			CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))
			page.start(0, GameClock.get_day_index(), false)
	return page


func _press(root: Window, event: InputEvent) -> void:
	for down: bool in [true, false]:
		var half: InputEvent = event.duplicate()
		half.set(&"pressed", down)
		root.push_input(half, true)


func test_close_works_on_every_ready_page_by_click_key_and_pad() -> String:
	return await _as_guest(_close_ways)


func _close_ways(root: Window, asked: Array[StringName]) -> String:
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.physical_keycode = KEY_ENTER
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	for game: String in ["forage", "mine", "brush"]:
		for way: String in ["click", "enter", "pad", "track"]:
			asked.clear()
			var page: GatherPanel = _open_page(root, game)
			for frame: int in 3:
				await root.get_tree().process_frame
			page._ready_released = true
			var gate: bool = page._ready_gate
			var button: Button = page.find_children("*", "Button", true, false)[0]
			match way:
				"click":
					Click.on(button)
				"track":
					Click.on(page._track)
				_:
					button.grab_focus()
					root.push_input(_key(&"interact", true))
					if not root.is_input_handled():
						page.close()
						return "%s let interact through the focused Close button." % game
					root.push_input(_key(&"interact", false))
					_press(root, enter if way == "enter" else pad)
			var closed: bool = page._closed
			var sent: Array[StringName] = asked.duplicate()
			page.close()
			await root.get_tree().process_frame
			if not gate:
				return "%s did not open on Ready." % game
			if way == "track" and (closed or sent.size() != 1):
				return "%s: a click on the track sent %s, closed %s." % [game, sent, closed]
			if way != "track" and (not closed or not sent.is_empty()):
				return "%s: CLOSE by %s: closed %s, sent %s." % [game, way, closed, sent]
	return ""


func test_the_first_look_shows_every_movement() -> String:
	return await _as_guest(_shows_movement)


## Runs the showing for `seconds` and gives, for each task seen, what the marker did.
func _watch_showing(page: ForageUI, seconds: float) -> Dictionary:
	var seen: Dictionary = {}
	for frame: int in int(seconds * 60):
		page._process(1.0 / 60)
		var how: ForageBar = page._practice_bar
		var row: Dictionary = seen.get_or_add(how.task(), {"low": 1.0, "high": 0.0, "in": false, "words": []})
		row.low = minf(row.low, how.marker)
		row.high = maxf(row.high, how.marker)
		row.in = row.in or how.accuracy() > 0.7
		var there: bool = absf(how.target - how.marker) <= how.width
		var words: String = page._show_words(how.task(), there)
		if words not in row.words:
			row.words.append(words)
	return seen


func _shows_movement(root: Window, asked: Array[StringName]) -> String:
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		for style: String in ["brush", "dig", "lift", "glow", "lucky"]:
			var page := ForageUI.new()
			root.add_child(page)
			page.set_process(false)
			page._find = {"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}
			page._odd = style == "lucky"
			page.begin_ready("Stone", "Cue.", func() -> void: asked.append(&"started"))
			page._practice_bar = ForageBar.new(style, MinigameSettings.Mode.RELAXED)
			var seen: Dictionary = _watch_showing(page, 30.0)
			var still: bool = page._ready_gate and not page._closed and page._bar == null
			page.close()
			await root.get_tree().process_frame
			var tasks: Array = ["brush", "dig", "lift"] if style == "lucky" else [style]
			if seen.keys() != tasks:
				return "%s shows %s." % [style, seen.keys()]
			if not still or not asked.is_empty():
				return "%s: thirty seconds of watching started or closed something." % style
			for task: String in tasks:
				var row: Dictionary = seen[task]
				if not row.in:
					return "%s, reduced=%s: the marker never reaches the good spot in %s: %s" % [style, reduced, task, row]
				if reduced and row.high - row.low > 0.001:
					return "%s: with reduced effects the marker moves in %s: %s" % [style, task, row]
				if not reduced and row.high - row.low < 0.05:
					return "%s: nothing moves in %s: %s" % [style, task, row]
				if style == "lucky" and not str(row.words[0]).begins_with("%d. " % (tasks.find(task) + 1)):
					return "The odd find's step has no number: %s" % [row.words]
	return ""


func test_with_the_setting_off_the_odd_find_starts_at_once_after_its_first_time() -> String:
	return await _as_guest(_off_is_off)


func _off_is_off(root: Window, asked: Array[StringName]) -> String:
	var find: Array = _odd_find()
	if find.is_empty():
		return "No odd find to open."
	MinigameSettings.set_ask_before_quick(false)
	for practiced: bool in [false, true]:
		asked.clear()
		if practiced:
			MinigameSettings.mark_practiced("forage_lucky")
		var page := ForageUI.new()
		root.add_child(page)
		page.set_process(false)
		page._find = {"id": find[0], "kind": str(find[0]).get_slice("_", 0), "at": Vector2.ZERO}
		page._day = find[1]
		page._maybe_ready(false)
		var gate: bool = page._ready_gate
		var sent: Array[StringName] = asked.duplicate()
		page.close()
		await root.get_tree().process_frame
		if gate == practiced or (&"forage_start" in sent) != practiced:
			return "Setting off, played before=%s: Ready=%s, sent %s." % [practiced, gate, sent]
	return ""


## A mastered stone that is held down is played, so it gets the still page as well.
func test_a_held_mastered_brush_stone_waits_on_ready() -> String:
	return await _as_guest(_held_brush)


func _held_brush(root: Window, asked: Array[StringName]) -> String:
	var at: Vector2 = OldShapes.sites(GameState.world_seed, GameClock.get_day_index())[0]
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))
	for ask: bool in [true, false]:
		asked.clear()
		MinigameSettings.set_ask_before_quick(ask)
		var page := ShapeUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, GameClock.get_day_index(), true)
		page._process(0.4)
		var gate: bool = page._ready_gate
		var sent: Array[StringName] = asked.duplicate()
		var closed: bool = page._closed
		if ask:
			# The finger is still down from the hold: letting go must not take the quick way.
			page._ready_released = false
			page._input(_key(&"interact", false))
			if asked != [] or page._closed:
				return "Letting go after the hold sent %s." % [asked]
			page._input(_key(&"interact", true))
			if asked != [&"shape_start"]:
				return "The press after the hold sent %s." % [asked]
		page.close()
		await root.get_tree().process_frame
		if closed or gate != ask or (&"shape_start" in sent) == ask:
			return "Held stone, setting %s: Ready=%s, sent %s, closed %s." % [ask, gate, sent, closed]
	return ""


func test_bedtime_closes_the_ready_page_and_nothing_was_asked() -> String:
	return await _as_guest(func(root: Window, asked: Array[StringName]) -> String:
		var page: GatherPanel = _open_page(root, "brush")
		for frame: int in 2:
			await root.get_tree().process_frame
		var gate: bool = page._ready_gate
		GameClock.elapsed_days += 1.0
		page._process(0.01)
		var closed: bool = page._closed
		page.close()
		return "" if gate and closed and asked.is_empty() else "Ready=%s, closed=%s, sent %s." % [gate, closed, asked])


## The odd find rests before each step. The host allows for that and for nothing more.
func test_the_host_allows_the_odd_finds_rests_and_no_more() -> String:
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED]:
		var beats: int = ForageBar.length_ms("lucky", mode)
		var rests: int = 3 * ForageBar.STEP_PAUSE_MS
		if ForageBar.deadline("lucky", mode) != beats + rests + 2000 or ForageBar.deadline("brush", mode) != ForageBar.length_ms("brush", mode) + 2000:
			return "Mode %d: the deadline is wrong." % mode
		for style: String in ["lucky", "brush"]:
			var length: int = ForageBar.length_ms(style, mode)
			var allowed: int = rests if style == "lucky" else 0
			var last: int = length
			while MiningBar.beats_in_time(ForageBar.BEATS[style], last + 1, mode):
				last += 1
			var first: int = length
			while MiningBar.beats_in_time(ForageBar.BEATS[style], first - 1, mode):
				first -= 1
			for row: Array in [[first, true], [first - 1, false], [length + allowed, true], [last + allowed, true], [last + allowed + 1, false]]:
				if ForageBar.in_time(style, row[0], mode) != row[1]:
					return "%s, mode %d: %d ms counts=%s (beats %d, last %d)." % [style, mode, row[0], not row[1], length, last]
	return ""


## [id, day] of an odd find near today, or [].
func _odd_find() -> Array:
	var day: int = GameClock.get_day_index()
	for d: int in range(day, day + 40):
		for kind: String in Forage.KINDS:
			for i: int in Forage.KINDS[kind].spots:
				if kind not in ["list", "print", "dew"] and ForageBar.lucky(GameState.world_seed, d, "%s_%d" % [kind, i], false):
					return ["%s_%d" % [kind, i], d]
	return []


func test_the_real_forage_page_opens_still_and_asks_the_host_for_nothing() -> String:
	var held: String = _fresh_settings()
	var odd: Array = _odd_find()
	if odd.is_empty():
		_restore_settings(held)
		return "No odd find to open."
	var id: String = odd[0]
	var day: int = odd[1]
	var ui: Control = ForageUIScript.new()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui.start({"id": id, "kind": id.get_slice("_", 0), "at": Vector2.ZERO}, day, false)
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	var problem: String = ""
	if not ui._ready_gate or ui._pending or ui._bar != null:
		problem = "The odd find did not wait on Ready (gate %s, pending %s)." % [ui._ready_gate, ui._pending]
	elif not "Ready?" in ui._hint.text or not "1." in ui._hint.text:
		problem = "The odd find's page does not show its steps and Ready: '%s'" % ui._hint.text
	ui.close()
	_restore_settings(held)
	return problem
