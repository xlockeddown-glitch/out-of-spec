extends RefCounted
## Look Closer: every placed prop on the farm reads with the interact key on foot (the same
## as a click), Read the Probe finishes that way, nothing older loses its key to a prop, and
## MASA says once, on a morning the Cobalt Sentinel is out, that it is.
## Every global touched is saved first and put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")
const HOST: String = "player_1"
const STICKY: String = "masa_sticky_catch"
const OUT_TEXT: String = "Cobalt Sentinel is out today"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _press(action: StringName, pad: bool = false) -> void:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton if pad else event is InputEventKey:
			var down: InputEvent = event.duplicate()
			down.set(&"pressed", true)
			down.device = 0
			_tree().root.push_input(down)
			await _frames()
			return


## As if the game had just been started: the scene's own note of the last line is empty.
func _forget_told() -> void:
	(MainFarmScript as Script).set(&"_sentinel_told", "")


## Runs `body` on the farm scene, in the tree, on day 1 at 11:00, the host on foot far from
## everything and the earned tractor where it starts.
func _on_farm(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var saved: Dictionary = {
		"out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true), "in_area": CoopWalkers.in_area.duplicate(true),
		"rounds": GameState.npc_rounds.duplicate(true), "device": Controls.last_device, "pad": Controls.pad_present_override,
		"days": GameClock.elapsed_days, "guest": FarmCommands.guest, "local": GameState.local_player_id, "paused": GameClock.paused,
	}
	GameState.local_player_id = HOST
	FarmCommands.guest = false
	GameClock.paused = true
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.sentinel_out = false
	GameState.quest_state.clear()
	GameState.phone_log.clear()
	GameState.ensure_player_rover(HOST)
	_forget_told()
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.in_area.clear()
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11.0)
	GameState.npc_rounds.clear()
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	_tree().root.gui_release_focus()
	await _frames()
	await _tree().physics_frame
	await _tree().physics_frame
	var out: Variant = await body.call(farm)
	farm.get_parent().remove_child(farm)
	farm.free()
	SaveGame.restore(held)
	CoopWalkers.out = saved["out"]
	CoopWalkers.riding = saved["riding"]
	CoopWalkers.in_area = saved["in_area"]
	GameState.npc_rounds = saved["rounds"]
	GameClock.elapsed_days = saved["days"]
	GameClock.paused = saved["paused"]
	FarmCommands.guest = saved["guest"]
	GameState.local_player_id = saved["local"]
	Controls.last_device = saved["device"]
	Controls.pad_present_override = saved["pad"]
	_forget_told()
	Clickable.hovered = null
	return out if out is String else "The test stopped early or did not return a String."


func _stand(at: Vector2) -> void:
	CoopWalkers.out[HOST] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _props(farm: Node) -> Array[Inspectable]:
	var out: Array[Inspectable] = []
	for prop: Inspectable in _tree().get_nodes_in_group(Inspectable.GROUP):
		if farm.is_ancestor_of(prop):
			out.append(prop)
	return out


func _prop(farm: Node, id: String) -> Inspectable:
	for prop: Inspectable in _props(farm):
		if prop.prop_id == id:
			return prop
	return null


## Whether a walker's body fits at `at` without touching the ground's rocks, walls or a rover.
func _fits(farm: Node, at: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = Walker.capsule()
	query.collision_mask = Walker.MASK
	query.transform.origin = Vector3(at.x, Terrain.height(at, GameState.dug) + Walker.TALL_M / 2.0 + 0.15, at.y)
	return (farm.get(&"_rover") as RoverController).get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## A clear spot from which E is `prop`'s, or INF. The host is left standing there.
func _spot_for(farm: Node, prop: Inspectable) -> Vector2:
	for radius: float in [1.0, 1.4, 1.8, 2.2]:
		for step: int in 16:
			var at: Vector2 = _flat(prop.global_position) + Vector2.from_angle(TAU * step / 16.0) * radius
			_stand(at)
			if farm.verb_target().get("prop") == prop and _fits(farm, at):
				return at
	return Vector2.INF


func _hint(farm: Node) -> String:
	return (farm.get(&"_hover_hint") as Label).text


# --- Reading on foot --------------------------------------------------------------------

func test_every_prop_on_the_farm_is_read_on_foot() -> String:
	return await _on_farm(func(farm: Node) -> String:
		var props: Array[Inspectable] = _props(farm)
		if props.size() < 19:
			return "The farm should have its 19 props, got %d." % props.size()
		for prop: Inspectable in props:
			if prop.prop_id == "rover_docking_pad":
				# The pad under Bram's stall is only to look at, so all round it the key trades with him.
				for step: int in 16:
					_stand(_flat(prop.global_position) + Vector2.from_angle(TAU * step / 16.0))
					var stall: Dictionary = farm.verb_target()
					if stall.get("verb") != farm.VERB_TRADE or stall.get("sheet") != farm.get(&"_stall"):
						return "Beside the pad the prompt should be Bram's stall, got %s." % stall
				continue
			if not _spot_for(farm, prop).is_finite():
				return "%s has no clear spot on foot where E reads it." % prop.prop_id
			var target: Dictionary = farm.verb_target()
			if target["verb"] != (farm.VERB_READ_PROBE if prop.prop_id == "soil_moisture_probe" else "Look") or target["action"] != &"interact":
				return "%s: the prompt should say what it does on the interact key, got %s." % [prop.prop_id, target]
			farm.set(&"_inspect_left", 0.0)
			(farm.get(&"_hover_hint") as Label).text = ""
			await _press(&"interact")
			if not _hint(farm).begins_with(Inspectable.inspect_text(prop.prop_id)):
				return "%s: E should show its text, got '%s'." % [prop.prop_id, _hint(farm)]
			if QuestsUI.other_panel_open(_tree()):
				return "%s: E must not open a screen as well." % prop.prop_id
			if CoopWalkers.REFUSAL in GameState.phone_log or Array((farm.get(&"_hud") as FieldPhoneHUD)._log_lines).has(CoopWalkers.REFUSAL):
				return "%s: reading must not also give the on-foot refusal." % prop.prop_id
		return "")


func test_read_the_probe_finishes_with_the_key_and_the_pad() -> String:
	for pad: bool in [false, true]:
		var problem: String = await _on_farm(func(farm: Node) -> String:
			GameState.update_quests([HOST] as Array[String])
			if not GameState.quest_state.has("read_the_probe") or QuestEngine.is_done(GameState, "read_the_probe"):
				return "Setup: Read the Probe should be open on day 1."
			if not _spot_for(farm, _prop(farm, "soil_moisture_probe")).is_finite():
				return "The probe should be in reach on foot."
			await _press(&"interact", pad)
			if not QuestEngine.is_done(GameState, "read_the_probe"):
				return "One %s press at the probe should finish Read the Probe." % ("pad" if pad else "E")
			if not _hint(farm).contains(GameState.soil_probe_text()):
				return "The probe should read out the plot too, got '%s'." % _hint(farm)
			return "")
		if problem != "":
			return problem
	return ""


func test_a_click_still_reads() -> String:
	return await _on_farm(func(farm: Node) -> String:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		var crate: Inspectable = _prop(farm, "harvest_crate")
		crate._input_event(null, click, Vector3.ZERO, Vector3.UP, 0)
		if _hint(farm) != Inspectable.inspect_text("harvest_crate"):
			return "In the rover a click should still read the prop, got '%s'." % _hint(farm)
		(farm.get(&"_rover") as RoverController).global_position = crate.global_position + Vector3(2.0, 0.0, 0.0)
		await _frames()
		return "" if not farm.verb_target().has("prop") else "In the rover E must not offer a prop.")


func test_only_near_the_prop_and_with_no_panel_open() -> String:
	return await _on_farm(func(farm: Node) -> String:
		var mast: Inspectable = _prop(farm, "plateau_weather_mast")
		_stand(_flat(mast.global_position) + Vector2(0.0, MainFarmScript.PROP_REACH_M + 0.1))
		if farm.verb_target().has("prop"):
			return "Past its reach a prop must not take E: %s" % farm.verb_target()
		_stand(_flat(mast.global_position) + Vector2(0.0, 1.5))
		if farm.verb_target().get("prop") != mast:
			return "Setup: the mast should be in reach, got %s." % farm.verb_target()
		var panel := Control.new()
		panel.add_to_group(QuestsUI.MODAL_GROUP)
		farm.add_child(panel)
		(farm.get(&"_hover_hint") as Label).text = ""
		await _press(&"interact")
		if _hint(farm).begins_with(Inspectable.inspect_text(mast.prop_id)):
			return "An open panel keeps E."
		return "")


# --- What keeps its key -----------------------------------------------------------------

func test_the_tractor_keeps_its_key_beside_a_prop() -> String:
	return await _on_farm(func(farm: Node) -> String:
		var rover: RoverController = farm.get(&"_rover")
		var mast: Vector3 = _prop(farm, "plateau_weather_mast").global_position
		# The tractor nearer than the prop: the prompt is getting in, and E reads nothing.
		_stand(_flat(mast) + Vector2(2.4, 0.0))
		rover.global_position = Vector3(mast.x + 4.0, rover.global_position.y, mast.z)
		await _frames()
		if farm.verb_target().get("verb") != MainFarmScript.VERB_ROVER or farm.verb_target().get("action") != &"get_out_in":
			return "By the tractor the prompt should be getting in, got %s." % farm.verb_target()
		# The prop nearer: E reads it, and the hint line still names the key that gets in.
		_stand(_flat(mast) + Vector2(1.2, 0.0))
		rover.global_position = Vector3(mast.x + 5.5, rover.global_position.y, mast.z)
		await _frames()
		if not farm.verb_target().has("prop"):
			return "With the tractor further off than the prop E should read, got %s." % farm.verb_target()
		await _frames()
		if not farm.walker_caption().contains(FarmWalkers.GET_IN_CAPTION):
			return "The hint line should still name getting in, got '%s'." % farm.walker_caption()
		await _press(&"get_out_in")
		if CoopWalkers.on_foot():
			return "The get-in key should get in beside a prop."
		return "")


## A prop moved to `at` and the host 1 m from it: what E would do.
func _verb_beside(farm: Node, at: Vector3) -> Dictionary:
	_prop(farm, "plateau_weather_mast").global_position = at
	_stand(_flat(at) + Vector2(1.0, 0.0))
	return farm.verb_target()


func test_the_errand_the_pump_and_a_person_come_first() -> String:
	return await _on_farm(func(farm: Node) -> String:
		var pump: Dictionary = _verb_beside(farm, FarmFuel.PUMP_SPOT)
		if pump.get("verb") != FarmPumpUI.VERB:
			return "At the pump E should be the pump's, got %s." % pump
		# Beside the core drill, still in the pump's long reach, but nearer to the pump.
		_stand(Vector2(FarmFuel.PUMP_SPOT.x, FarmFuel.PUMP_SPOT.z) + Vector2(-1.2, 0.4))
		if farm.verb_target().get("verb") != FarmPumpUI.VERB or not farm._prop_target().has("prop"):
			return "Nearer to the pump than to the drill E should be the pump's, got %s." % farm.verb_target()
		GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
		var errand: Vector2 = GameState.tractor_errand_at()
		var part: Dictionary = _verb_beside(farm, Vector3(errand.x, 0.0, errand.y))
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		if part.has("prop") or not str(part.get("verb", "")).begins_with("Pick up"):
			return "On the tractor errand E should pick the part up, got %s." % part
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 7.0)
		GameState.npc_rounds.clear()
		await _frames()
		var bram: Vector3 = (farm.get(&"_npc_view") as NpcView).figure("bram").global_position
		(farm.get(&"_rover") as RoverController).global_position = bram + Vector3(-14.0, 0.0, 6.0)
		var person: Dictionary = _verb_beside(farm, bram)
		return "" if person.get("npc") == "bram" else "Beside Bram E should talk to him, got %s." % person)


# --- The words --------------------------------------------------------------------------

func test_the_probe_s_quests_name_the_action_not_the_mouse() -> String:
	for id: String in ["read_the_probe", "masa_public_lease"]:
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		var step: Dictionary = {}
		for one: Dictionary in quest["steps"]:
			if one["id"] == "read":
				step = one
		if step.get("prompt") != "interact":
			return "%s: the board should name the interact key." % id
		for text: String in [step["text"], QuestEngine.phone_line(quest["offer_line"])]:
			if text.to_lower().contains("click"):
				return "%s asks for a mouse: '%s'" % [id, text]
	return ""


# --- The Sentinel's morning -------------------------------------------------------------

func _told() -> int:
	return GameState.phone_log.filter(func(line: String) -> bool: return line.contains(OUT_TEXT)).size()


func test_the_sentinel_line_comes_once_on_a_day_it_is_out() -> String:
	return await _on_farm(func(farm: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.5)
		GameState.sentinel_out = true
		GameClock.day_started.disconnect(GameState._on_day_started)
		GameClock.day_started.emit(3)
		var before: int = _told()
		GameState.quest_state[STICKY] = { "accepted": 2, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		GameState.sentinel_out = false
		GameClock.day_started.emit(3)
		var hidden: int = _told()
		GameState.sentinel_out = true
		FarmCommands.guest = true
		GameClock.day_started.emit(3)
		var guest: int = _told()
		FarmCommands.guest = false
		GameClock.day_started.emit(3)
		GameClock.day_started.emit(3)
		farm._tell_sentinel()
		var once: int = _told()
		# A busy day pushes the line off the log, and a reload finds it in the log.
		var log: Array[String] = GameState.phone_log.duplicate()
		GameState.phone_log.clear()
		farm._tell_sentinel()
		var pushed_off: int = _told()
		GameState.phone_log = log
		_forget_told()
		farm._tell_sentinel()
		var reloaded: int = _told()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 6.5)
		GameClock.day_started.emit(4)
		var next_day: int = _told()
		GameState.quest_state[STICKY]["done"] = 4
		GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 6.5)
		GameClock.day_started.emit(5)
		var done: int = _told()
		GameClock.day_started.connect(GameState._on_day_started)
		if [before, hidden, guest, once, pushed_off, reloaded, next_day, done] != [0, 0, 0, 1, 0, 1, 2, 2]:
			return "No quest, not out, a guest, once, pushed off, reloaded, the next day out, quest done: %s" % [[before, hidden, guest, once, pushed_off, reloaded, next_day, done]]
		var line: String = GameState.phone_log[-1].to_lower()
		for word: String in ["sump", "north", "south", "east", "west", " m "]:
			if line.contains(word):
				return "The line must not say where: '%s'" % line
		return "")


## A farm saved on such a day before slice 800 has the longer words in its log.
func test_the_sentinel_line_is_not_said_again_in_new_words() -> String:
	return await _on_farm(func(farm: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.5)
		GameState.sentinel_out = true
		GameState.quest_state[STICKY] = { "accepted": 2, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		GameState.phone_log.append("DAY 3  [MASA] Our tunnel logger counted eight quiet feet this morning, so your Cobalt Sentinel is out today. Lamp off, quiet feet. If you miss it, it will come out again another morning. - Desk 4, MASA")
		var size: int = GameState.phone_log.size()
		farm._tell_sentinel()
		if GameState.phone_log.size() != size:
			return "Said twice on one day: '%s'" % GameState.phone_log[-1]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 6.5)
		farm._tell_sentinel()
		return "" if GameState.phone_log.size() == size + 1 else "The next day it is said again.")


func test_the_sentinel_line_does_not_come_after_it_was_seen() -> String:
	return await _on_farm(func(farm: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.5)
		GameState.sentinel_out = true
		GameState.sentinel_sighted = true
		GameState.quest_state[STICKY] = { "accepted": 2, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		var before: int = _told()
		farm._tell_sentinel()
		var seen: int = _told()
		GameState.sentinel_sighted = false
		farm._tell_sentinel()
		var unseen: int = _told()
		return "" if [before, seen, unseen] == [0, 0, 1] else "Not after it was seen, still once before: %s" % [[before, seen, unseen]])


## Through a real morning: GameState rolls first, then the farm looks.
func test_the_line_follows_the_real_morning_s_roll() -> String:
	# The quest has to come on day 4 itself, not when its turn comes in the first week.
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	var why: String = await _on_farm(func(_farm: Node) -> String:
		GameState.enclosures.erase("cobalt_sentinel")
		GameState.sentinel_days_unseen = GameState.SENTINEL_DAYS_MAX  # certain
		GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 5.0) + 1.0
		GameClock.advance(GameClock.elapsed_at_hour(4, 7.0) - GameClock.elapsed_days)
		if not GameState.sentinel_out or not GameState.quest_state.has(STICKY):
			return "Setup: a certain morning on day 4 with the quest open: %s %s" % [GameState.sentinel_out, GameState.quest_state.keys()]
		return "" if _told() == 1 else "The real morning should bring the line once, got %d: %s" % [_told(), GameState.phone_log])
	preload("res://tests/helpers/no_first_week.gd").back(week)
	return why


func test_a_host_who_was_elsewhere_at_dawn_hears_it_on_the_farm() -> String:
	return await _on_farm(func(farm: Node) -> String:
		GameState.sentinel_out = true
		GameState.quest_state[STICKY] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1 }
		var again: Node = FarmScene.instantiate()
		farm.add_child(again)
		await _frames()
		var told: int = _told()
		farm.remove_child(again)
		again.free()
		return "" if told == 1 else "Opening the farm should bring the line once, got %d." % told)
