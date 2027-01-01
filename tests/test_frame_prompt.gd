extends RefCounted
## Slice 1173: on the farm, what the key does here is worked out once in a frame for the bottom line
## and the prompt together, and nothing the player sees changed with it.

const HOST: String = "player_1"
const GUEST: String = "player_2"
const PATH: String = "user://test_frame_prompt.save"
const SETTINGS_PATH: String = "user://test_frame_prompt_settings.cfg"
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const CROP: String = "dust_turnip"
const CELL: Vector3i = Vector3i(2, 0, 2)
const HOST_ROVER: Vector3 = Vector3(25.0, 0.05, 40.0)
const GUEST_ROVER: Vector3 = Vector3(25.0, 0.05, 25.0)
const OPEN_GROUND: Vector2 = Vector2(0.0, 40.0)


## The farm, counting its searches for a target. `old_line` is the bottom line as it was worked out
## before this slice, and a prompt from a fresh search is the prompt as it was.
class WatchedFarm extends "res://scripts/main_farm.gd":
	var searches: int = 0
	var per_frame: Array[int] = []
	var comparing: bool = false
	var frames_compared: int = 0
	var wrong: String = ""
	var asked: Array[String] = []
	var said: String = ""

	func verb_target() -> Dictionary:
		searches += 1
		return super()

	# The glints on the ground ask for themselves, a few times a second.
	func _show_pickups(signs: PickupGlint) -> void:
		var before: int = searches
		super(signs)
		searches = before

	func _survey_hint() -> String:
		asked.append("survey")
		return super() if said == "" else said

	func _second_hint() -> String:
		asked.append("second")
		return super()

	func _somewhere_hint() -> String:
		asked.append("somewhere")
		return super()

	func _farm_line() -> String:
		if not comparing:
			return super()
		var was: String = old_line()
		var now: String = super()
		if was != now and wrong == "":
			wrong = "the bottom line says '%s', and it was '%s'" % [now, was]
		return now

	func _update_frame_prompt() -> void:
		if not comparing:
			super()
			per_frame.append(searches)
			searches = 0
			return
		# One clock reading for both, as the list of actions opens after a while.
		var at_ms: int = Time.get_ticks_msec()
		_update_verb_prompt(at_ms, _prompt_target())
		var now: String = prompts()
		var now_at: Array[Vector2] = places()
		_update_verb_prompt(at_ms, super.verb_target())
		var was: String = prompts()
		var was_at: Array[Vector2] = places()
		# A label's size can differ by a hair from one layout to the next.
		for i: int in mini(now_at.size(), was_at.size()):
			if now_at[i].distance_to(was_at[i]) > 0.1:
				now += " at %s" % now_at[i]
				was += " at %s" % was_at[i]
		if was != now and wrong == "":
			wrong = "the prompt is %s, and it was %s" % [now, was]
		frames_compared += 1

	func prompts() -> String:
		var out: String = ""
		for node: Node in _hover_hint.get_parent().get_children():
			if node is VerbPrompt and node.visible:
				out += "[%s]" % node.text
		for node: Node in _toolbar.find_children("*", "Label", true, false):
			if node.is_visible_in_tree():
				out += "|" + node.text
		return out

	func places() -> Array[Vector2]:
		var out: Array[Vector2] = []
		for node: Node in _hover_hint.get_parent().get_children():
			if node is VerbPrompt and node.visible:
				out.append(node.get_rect().position)
		return out

	func old_line() -> String:
		var host: bool = GameState.local_player_id == GameState.HOST_PLAYER_ID
		var errand: String = old_errand()
		var pad: String = PlaceBearing.errand_line(GameState.tractor_job, host, _walkers.own_at(), GameState.tractor_errand_at())
		if errand != "" and pad != "":
			errand += ". " + pad
		var caption: String = old_caption()
		if PlaceBearing.drops_caption(GameState.tractor_job, host, caption):
			caption = ""
		var far: String = ""
		if caption.begins_with(FarmWalkers.AWAY_PREFIX):
			far = caption
			caption = ""
		var in_front: Array[String] = [_terminal_prompt(), _weigh_prompt(), caption]
		var lines: Array[String] = [_flat_text()]
		lines.append_array([errand] + in_front if host else in_front + [errand])
		lines.append_array([_rover.away_text(), _first_plant_hint(), _survey_hint(), _second_hint(), _star_hint(), _ping_hint(), _liar_hint(), _nana_hint(), _echo_hint(), _somewhere_hint(), far])
		for line: String in lines:
			if line != "":
				return line
		return ""

	func old_errand() -> String:
		var line: String = GameState.tractor_hint(GameState.local_player_id)
		if line == "" or GameState.local_player_id != GameState.HOST_PLAYER_ID:
			return line
		if GameState.tractor_job == GameState.TRACTOR_JOB_BOARD:
			return "" if _walkers.hint() == "%s: %s" % [Controls.prompt(&"get_out_in"), FarmWalkers.GET_IN_CAPTION] else line
		var target: Dictionary = _tractor_target()
		if _verb_prompt == null or not _verb_prompt.visible:
			return line
		return "" if not target.is_empty() and target == super.verb_target() else line

	func old_caption() -> String:
		var caption: String = _walkers.hint()
		if caption == "" or _verb_prompt == null or not _verb_prompt.visible:
			return caption
		if caption.begins_with(FarmWalkers.AWAY_PREFIX):
			return ""
		var target: Dictionary = super.verb_target()
		if target.get("action", &"") != &"get_out_in":
			return caption
		var key: String = Controls.prompt(&"get_out_in")
		var verb: String = String(target.get("verb", ""))
		if caption == "%s: %s" % [key, verb] or (verb == VERB_ROVER and caption == "%s: %s" % [key, FarmWalkers.GET_IN_CAPTION]):
			return ""
		return caption


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` on a fresh farm at noon of day 2 with two tractors, as the host or as the second player.
func _on_farm(body: Callable, local: String = HOST) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Dictionary = {"settings": GameSettings.path, "local": GameState.local_player_id, "guest": FarmCommands.guest,
		"paused": GameClock.paused, "open": SaveGame.farm_open, "out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true), "players": CoopSession.players.duplicate()}
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	CoopWalkers.forget()
	_clean()
	var out: Variant = SaveGame.start_new(PATH)
	SaveGame.farm_open = false
	# Always the same finds in the same places, as the nearest one wins the prompt.
	GameState.world_seed = 1173
	GameState.local_player_id = local
	FarmCommands.guest = false
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 12.0)
	GameState.quest_state = {}
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.ensure_player_rover(HOST)
	GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, HOST_ROVER))
	GameState.park_rover(GameState.ensure_player_rover(GUEST), Transform3D(Basis.IDENTITY, GUEST_ROVER))
	_stand(OPEN_GROUND)
	var farm: Node = FarmScene.instantiate()
	farm.set_script(WatchedFarm)
	_tree().root.add_child(farm)
	# The tractor stays where a case puts it.
	farm.get(&"_rover").set_physics_process(false)
	await _settle()
	if out == "":
		out = await body.call(farm)
	farm.get_parent().remove_child(farm)
	farm.free()
	Clickable.hovered = null
	_clean()
	SaveGame.restore(held)
	CoopWalkers.forget()
	SaveGame.farm_open = before["open"]
	DirAccess.remove_absolute(SETTINGS_PATH)
	GameSettings.path = before["settings"]
	GameSettings.reset()
	GameState.local_player_id = before["local"]
	FarmCommands.guest = before["guest"]
	GameClock.paused = before["paused"]
	CoopWalkers.out = before["out"]
	CoopWalkers.riding = before["riding"]
	CoopSession.players = before["players"]
	return out if out is String else "The test stopped early or did not return a String."


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


## This player alone on foot at `at`.
func _stand(at: Vector2) -> void:
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.out[GameState.local_player_id] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


func _settle() -> void:
	for i: int in 2:
		await _tree().physics_frame
	for i: int in 3:
		await _tree().process_frame


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


## A prop to look at that is the key's target from beside it.
func _by_a_prop(farm: Node) -> Vector2:
	for prop: Inspectable in _tree().get_nodes_in_group(Inspectable.GROUP):
		if not farm.is_ancestor_of(prop) or not prop.enabled or not prop.is_visible_in_tree():
			continue
		_stand(_flat(prop.global_position) + Vector2(0.5, 0.0))
		if farm.call(&"verb_target").get("prop") == prop:
			return _flat(prop.global_position) + Vector2(0.5, 0.0)
	return Vector2.INF


## Every case as [name, what the prompt has to name ("-" for no prompt), setup]. Each starts in _plain.
func _cases(farm: Node) -> Array[Array]:
	var tools: FarmTools = farm.get(&"_toolbar").tools
	var grid: FarmGrid = (farm.get(&"_rover") as RoverController).soil_grid
	var cell_at: Vector2 = _flat(grid.to_global(grid.map_to_local(CELL)))
	var mine: Vector2 = _flat((farm.get(&"_rover") as Node3D).global_position)
	var theirs: Vector2 = _flat(GUEST_ROVER if GameState.local_player_id == HOST else HOST_ROVER)
	var crop: Callable = func() -> void:
		GameState.tilled_cells[CELL] = true
		GameState.plantings[CELL] = {"crop_id": CROP, "days_grown": 0, "out_of_band_days": 0, "setpoint": 0.2}
	return [
		["empty hands on open ground", "-", func() -> void: pass],
		["empty hands by a prop", "Look", func() -> void: _stand(_by_a_prop(farm))],
		["the probe in hand", "-", func() -> void:
			tools.pick(FarmTools.Tool.PROBE)
			_stand(cell_at)],
		["the seeds in hand by a crop", "-", func() -> void:
			crop.call()
			tools.pick(FarmTools.Tool.SEEDS)
			_stand(cell_at)],
		["a crop with empty hands", "-", func() -> void:
			crop.call()
			_stand(cell_at)],
		["the dome's door", "Enter dome", func() -> void: _stand(GameState.dome_door_spot() + Vector2(1.0, 0.0))],
		["placing a building", "-", func() -> void: farm.set(&"_build_on", true)],
		["the fuel pump", "Use the fuel pump", func() -> void: _stand(_flat(FarmFuel.PUMP_SPOT) + Vector2(1.0, 0.0))],
		["a person", "Talk to", func() -> void: _stand(DownstreamCase.RILL_AT + Vector2(1.0, 0.0))],
		["their own tractor", "Get in", func() -> void: _stand(mine + Vector2(2.0, 0.0))],
		["their own tractor by the fuel pump", "Use the fuel pump", func() -> void:
			var pump: Vector2 = _flat(FarmFuel.PUMP_SPOT)
			(farm.get(&"_rover") as Node3D).global_position = Vector3(pump.x - 4.0, 0.05, pump.y)
			_stand(pump - Vector2(2.0, 0.0))],
		["in the seat", "-", func() -> void: CoopWalkers.out.clear()],
		["the cart", "Drive the cart", func() -> void:
			var at := Vector2(6.0, 40.0)
			GameState.carts[GameState.local_player_id] = {"at": Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, at)), "used": 0.0}
			_stand(at + Vector2(1.5, 0.0))],
		["the other player's tractor", "Ride with", func() -> void:
			# Nothing to catch beside that tractor.
			(farm.get(&"_pollen") as PollenPuffsView).left.clear()
			_stand(theirs + Vector2(2.0, 0.0))],
		["riding with the other player", "Hop off", func() -> void:
			# Here too.
			(farm.get(&"_pollen") as PollenPuffsView).left.clear()
			var mate: String = GUEST if GameState.local_player_id == HOST else HOST
			# Nobody rides with a player who has left.
			CoopSession.players.append(mate)
			CoopWalkers.out.clear()
			CoopWalkers.riding[GameState.local_player_id] = GameState.rover_for(mate)],
		["the part for the tractor", "Pick up the", func() -> void:
			GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
			_stand(GameState.tractor_errand_at())],
		["the tractor with the part in hand", "Fit the drive coupling", func() -> void:
			GameState.tractor_job = GameState.TRACTOR_JOB_FIT
			_stand(mine + Vector2(2.0, 0.0))],
		["a page open by the tractor", "-", func() -> void:
			_stand(mine + Vector2(2.0, 0.0))
			var page := ColorRect.new()
			page.name = "TestPage"
			page.size = Vector2(300.0, 300.0)
			page.add_to_group(QuestsUI.MODAL_GROUP)
			farm.get(&"_hover_hint").get_parent().add_child(page)],
	]


func _plain(farm: Node) -> void:
	farm.get(&"_toolbar").tools.pick(FarmTools.Tool.HANDS)
	farm.set(&"_build_on", false)
	GameState.tilled_cells.erase(CELL)
	GameState.plantings.erase(CELL)
	GameState.carts.clear()
	(farm.get(&"_rover") as Node3D).global_position = HOST_ROVER if GameState.local_player_id == HOST else GUEST_ROVER
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	var page: Node = farm.get(&"_hover_hint").get_parent().get_node_or_null(^"TestPage")
	if page != null:
		page.free()
	CoopSession.players.erase(GUEST if GameState.local_player_id == HOST else HOST)
	_stand(OPEN_GROUND)


func _all_the_same(farm: WatchedFarm) -> String:
	for entry: Array in _cases(farm):
		_plain(farm)
		await _settle()
		farm.comparing = true
		farm.frames_compared = 0
		(entry[2] as Callable).call()
		for i: int in 6:
			await _tree().physics_frame
			await _tree().process_frame
		# A few steps to the side, as the prompt also has to follow a walking player.
		if CoopWalkers.out.has(GameState.local_player_id):
			for i: int in 8:
				CoopWalkers.out[GameState.local_player_id][2] += 0.5
				await _tree().physics_frame
				await _tree().process_frame
		farm.comparing = false
		if (entry[0] as String).begins_with("riding") and not CoopWalkers.is_riding(GameState.local_player_id):
			return "The ride ended before it was compared."
		if farm.wrong != "":
			return "%s: %s." % [entry[0], farm.wrong]
		if farm.frames_compared < 6:
			return "%s: only %d frames were compared." % [entry[0], farm.frames_compared]
	return ""


func test_the_host_sees_the_same_prompt_and_line_as_before() -> String:
	return await _on_farm(_all_the_same)


func test_the_second_player_sees_the_same_prompt_and_line_as_before() -> String:
	return await _on_farm(_all_the_same, GUEST)


func test_the_cases_show_the_prompts_they_are_named_for() -> String:
	return await _on_farm(func(farm: WatchedFarm) -> String:
		for entry: Array in _cases(farm):
			_plain(farm)
			await _settle()
			(entry[2] as Callable).call()
			await _settle()
			var prompt: VerbPrompt = farm.get(&"_verb_prompt")
			var shown: String = prompt.text if prompt.visible else ""
			if entry[1] == "-" and shown != "":
				return "%s: the prompt should be hidden, got '%s'." % [entry[0], shown]
			if entry[1] != "-" and not shown.contains(entry[1]):
				return "%s: the prompt should say '%s', got '%s'." % [entry[0], entry[1], shown]
		return "")


func test_one_search_in_a_frame_for_the_line_and_the_prompt() -> String:
	return await _on_farm(func(farm: WatchedFarm) -> String:
		for entry: Array in _cases(farm):
			if entry[0] not in ["empty hands by a prop", "their own tractor", "their own tractor by the fuel pump", "the cart", "the other player's tractor", "the part for the tractor", "the tractor with the part in hand"]:
				continue
			_plain(farm)
			(entry[2] as Callable).call()
			await _settle()
			if not (farm.get(&"_verb_prompt") as VerbPrompt).visible:
				return "%s: no prompt shows." % entry[0]
			farm.searches = 0
			farm.per_frame.clear()
			for i: int in 10:
				await _tree().process_frame
			if farm.per_frame.size() < 9 or farm.per_frame.max() != 1 or farm.per_frame.min() != 1:
				return "%s ('%s', '%s'): the searches in each frame are %s, want 1." % [entry[0], farm.get(&"_verb_prompt").text, farm.get(&"_hover_hint").text, farm.per_frame]
		return "")


func test_a_line_that_shows_leaves_the_later_ones_unasked() -> String:
	return await _on_farm(func(farm: WatchedFarm) -> String:
		farm.set_process(false)
		farm.asked.clear()
		farm.call(&"_farm_line")
		if farm.asked != ["survey", "second", "somewhere"]:
			return "With nothing to say every hint is asked in its order, got %s." % [farm.asked]
		farm.asked.clear()
		farm.said = "The mark is north."
		if farm.call(&"_farm_line") != farm.said or farm.asked != ["survey"]:
			return "A hint that shows should be the last one asked, got %s." % [farm.asked]
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		farm.asked.clear()
		if farm.call(&"_farm_line") != farm.call(&"old_line") or farm.asked.count("survey") != 1:
			return "The errand's line should leave the case hints unasked, got %s." % [farm.asked]
		return "")


func test_the_same_color_is_not_set_again() -> String:
	return await _on_farm(func(farm: WatchedFarm) -> String:
		farm.set_process(false)
		var hint: Label = farm.get(&"_hover_hint")
		var thing := Clickable.new()
		thing.hint = "Probe: %s" % DriftingSensor.band_label(DriftingSensor.Band.OUT_OF_TOLERANCE)
		farm.add_child(thing)
		farm.call(&"_process", 0.01)
		var changes: Array[int] = [0]
		hint.theme_changed.connect(func() -> void: changes[0] += 1)
		for i: int in 100:
			farm.call(&"_process", 0.01)
		if changes[0] != 0:
			return "The hint's theme changed %d times in 100 frames of the same line." % changes[0]
		farm.set(&"_mouse_still_s", 0.0)
		farm.set(&"_hover_left", 100.0)
		farm.set(&"_hover_said", thing.hint)
		Clickable.hovered = thing
		farm.call(&"_process", 0.01)
		if hint.text != thing.hint or hint.get_theme_color(&"font_color") != DriftingSensor.band_color(DriftingSensor.Band.OUT_OF_TOLERANCE):
			return "A reading out of tolerance should show in its own color, got '%s'." % hint.text
		Clickable.hovered = null
		farm.call(&"_process", 0.01)
		if hint.get_theme_color(&"font_color") != ScopeTheme.INK or changes[0] != 2:
			return "The farm's own line should be plain again after 2 color changes, got %d." % changes[0]
		return "")


func test_a_press_after_a_step_in_the_same_frame_asks_again() -> String:
	return await _on_farm(func(farm: WatchedFarm) -> String:
		var prop_at: Vector2 = _by_a_prop(farm)
		if prop_at == Vector2.INF:
			return "No prop to look at on the farm."
		_stand(_flat(HOST_ROVER) + Vector2(2.0, 0.0))
		await _settle()
		farm.set_process(false)
		# The first note about a spot of the day near here has the line until it is read.
		farm.set(&"_inspect_left", 0.0)
		farm.call(&"_process", 0.01)
		if farm.get(&"_kept_target").get("action") != &"get_out_in":
			return "The farm line should keep the tractor's answer, got %s (%s, %s)." % [farm.get(&"_kept_target"), farm.get(&"_verb_prompt").text, farm.get(&"_walkers").hint()]
		_stand(prop_at)
		if not farm.verb_target().has("prop"):
			return "A search after the step should find the prop, got %s." % [farm.verb_target()]
		var press := InputEventAction.new()
		press.action = &"interact"
		press.pressed = true
		farm.call(&"_unhandled_input", press)
		if farm.get(&"_inspect_left") <= 0.0:
			return "The press should look at the prop the player now stands by."
		farm.call(&"_update_frame_prompt")
		if not farm.get(&"_pickup_target").has("prop"):
			return "The prompt after the step should be the prop's, got %s." % [farm.get(&"_pickup_target")]
		return "")
