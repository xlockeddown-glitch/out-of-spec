extends RefCounted

const Q := preload("res://scripts/quest/tune_quest.gd")
const Tubes := preload("res://scripts/world/tuning_tubes.gd")
const Case := preload("res://tests/test_colder.gd")
const Echo := preload("res://tests/test_echo_case.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
var keys := preload("res://tests/test_side_card_ui.gd").new()

static func offer(farm: Node, who: String) -> void:
	Case.Offers._done(farm, Case.Q.ID)
	farm.side_state[Case.Q.ID].stage = "found"
	farm.side_quests()
	Echo._walk(farm._walkers(), EchoCase.NANA_AT, who)

static func answer(farm: Node, bit: int) -> float:
	return 1.6 if bit == 0 else 1.0 if Q.low(farm, bit - 1) else 2.0

func _peaks(points: PackedVector2Array) -> int:
	var n: int = 0
	for i: int in range(1, points.size() - 1):
		if points[i].y < points[i - 1].y and points[i].y <= points[i + 1].y:
			n += 1
	return n

func test_five_notes_six_spoons_and_eight_peaks() -> String:
	var notes: Array[float] = [120, 150, 160, 200, 240]
	for i: int in 5:
		if Q.note(Q.LENGTHS[i]) != notes[i] or Q.LENGTHS[i] != 60.0 / notes[i]:
			return "Wrong note or length at tube %d." % i
		if i >= 3:
			continue
		var error: float = [1.6, 1.0, 1.2][i]
		for below: bool in [false, true]:
			var meters: float = 60.0 / (notes[i] + (-error if below else error))
			var changed: float = absf(60.0 / (meters - 0.0015) - notes[i])
			if Q.ERRORS[i] != error or absf(Q.twin(i, below) - meters) > 1e-9:
				return "Wrong twin."
			if Q.ERRORS[i] > 2 or Q.wet_rate(i, below) > 2:
				return "Over two swells a second."
			if absf(changed - Q.wet_rate(i, below)) > 1e-9 or (changed < error) != below:
				return "Water must shorten the air and raise the note."
	var points := PackedVector2Array()
	for i: int in 5001:
		var level: float = Q.swell(Q.ERRORS[0], i / 1000.0)
		if level < 0 or level > 1 or (i == 0 and level != 0):
			return "Bad envelope."
		points.append(Vector2(i, -level))
	return "" if _peaks(points) == 8 else "Count eight peaks."

func test_both_coins_and_answers() -> String:
	var seen: Dictionary = {}
	for seed_number: int in range(1, 33):
		var why: String = Case.Solo.new()._with(func(farm: Node, who: String) -> String:
			farm.set_world_seed(seed_number)
			farm.side_quests()
			if farm.quest_state.has(Q.ID):
				return "Offered before Pim."
			offer(farm, who)
			seen[[Q.low(farm, 0), Q.low(farm, 1)]] = true
			if Q.low(farm, 1) == Q.low(farm, 2) or not farm.side_step(Q.ID, "talk").ok:
				return "Bad order or refused at chair."
			Case.stand(farm, who, "tubes")
			for bit: int in 4:
				var first: Dictionary = farm.side_read(Q.ID, bit)
				var row: Dictionary = farm.side_state[Q.ID].duplicate()
				if not first.ok or farm.side_read(Q.ID, bit) != first or farm.side_state[Q.ID] != row:
					return "Repeating a reading changed the book."
				var right: float = answer(farm, bit)
				var misses: Array = [3.0 - right]
				if bit == 0:
					misses = [1.39, 1.81, 7.0, 8.0, 9.0]
					right = [1.4, 1.6, 1.8][seed_number % 3]
				for miss: float in misses:
					var now: float = GameClock.elapsed_days
					var key: String = ("five" if miss >= 7 else "hint") if bit == 0 else ("slow" if right == 1 else "fast")
					for repeat: int in 2:
						var reply: Dictionary = farm.side_answer(Q.ID, miss)
						if reply.ok or reply.line != Q.line(key) or reply.line not in Q.card(farm.side_state[Q.ID], farm).lines:
							return "Lost hint for %s." % miss
						if absf(GameClock.elapsed_days - now - 1.0 / 24) > 1e-9:
							return "A miss must cost exactly one hour."
				if not farm.side_answer(Q.ID, right).ok or farm.side_state[Q.ID].found & 128:
					return "Rejected %s at %s." % [right, bit]
			return "" if farm.side_step(Q.ID, "play").ok and QuestEngine.is_done(farm, Q.ID) else "No tune.")
		if why != "":
			return why
	return "" if seen.size() == 4 else "Missing a farm."

func test_old_chat_and_the_chair() -> String:
	var guide := preload("res://tests/test_quest_guide.gd").new()
	return await guide._on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		var who: String = GameState.local_player_id
		Case.Offers._done(GameState, EchoCase.QUEST_ID)
		GameState.second_state[EchoCase.KEY] = EchoCase.clean().merged({"entered": true, "found": 0, "met": true, "home": true}, true)
		for key: String in ["", "heard", "knees", "stir"]:
			if key == "heard":
				offer(GameState, who)
			if key == "stir":
				GameState.side_state[Q.ID].stage = "played"
			guide._stand(Vector2.ZERO)
			if not farm._echo_target().is_empty() or GameState.side_step(Q.ID, "talk").ok:
				return "Nana heard from too far."
			guide._stand(EchoCase.NANA_AT)
			if farm._echo_target().get("echo") != "talk":
				return "Missing chair prompt."
			await farm._use_echo("talk")
			var screen: Node = guide._tree().get_first_node_in_group(ConversationUI.GROUP)
			if screen == null:
				return "Lost Nana's conversation."
			screen.free()
			var want: String = EchoCase.said_today(GameClock.get_day_index()) if key == "" else Q.line(key)
			var said: Array = [want] if key in ["", "heard"] else [want, EchoCase.said_today(GameClock.get_day_index())]
			if Array(farm._hud._log_lines).slice(-said.size()) != said:
				return "Missing chair line " + want
		return "")

func test_real_card_with_keys_and_pad() -> String:
	keys.root = (Engine.get_main_loop() as SceneTree).root
	var held: Array = [keys.root.content_scale_factor, Controls.last_device, GameSettings.reduced_effects()]
	keys.root.content_scale_factor = 1.25
	var state := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	var yard := Yard.new()
	var why: String = await state._with_state(func() -> String:
		for pad: bool in [false, true]:
			GameClock.elapsed_days = 3.0
			GameState.quest_state.erase(Q.ID)
			GameState.side_state = SideCase.clean()
			offer(GameState, GameState.local_player_id)
			if not GameState.side_step(Q.ID, "talk").ok:
				return "Not heard."
			var problem: String = await yard._held(_walk.bind(yard, pad))
			if problem != "":
				return problem
		return "")
	keys.root.content_scale_factor = held[0]
	Controls.last_device = held[1]
	GameSettings.set_reduced_effects(held[2])
	return why

func _walk(yard: RefCounted, pad: bool) -> String:
	var hall: WalkAreaScene = yard._scene(Case.G.ID, Case.G.CELLS.tubes)
	await yard._physics()
	var room: LowerGalleryRoom = hall._root.get_node("LowerGalleryRoom")
	var seen: Dictionary = yard._flood(hall, yard._flat(hall.walker.position), 0.3)
	var why: String = ""
	for spot: String in Case.G.CELLS:
		var at: Vector3 = hall.area.cell_to_world(Case.G.CELLS[spot])
		var aim: Vector3 = at + Vector3.UP * 1.45
		var ray := PhysicsRayQueryParameters3D.create(aim + hall.camera.global_basis.z * 40, aim, 8)
		ray.collide_with_areas = true
		if not yard._gets_to(seen, at, 0.25) or hall.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") != hall._interactions["gallery:" + spot][1]:
			why = "Lost " + spot
	if why == "":
		why = await _card(room, pad)
	var player: AudioStreamPlayer = room.tubes.voice
	hall.free()
	return "Voice survived the hall." if is_instance_valid(player) else why

func _press(stop: int, pad: bool) -> void:
	keys.page._hold_until = 0
	for i: int in keys.page._stops.size():
		if keys.root.gui_get_focus_owner() == keys.page._stops[stop]:
			break
		keys._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if pad else -1)
	keys._press(KEY_ENTER, JOY_BUTTON_A if pad else -1)

func _card(room: LowerGalleryRoom, pad: bool) -> String:
	room.use("tubes")
	var tubes: Tubes = room.tubes
	keys.page = tubes.get_child(-1) as SideCardUI
	for bit: int in 4:
		await keys.root.get_tree().process_frame
		if keys.root.gui_get_focus_owner() != keys.page._again or not keys.root.get_visible_rect().encloses(keys.page._shell.panel.get_global_rect()):
			return "Unsafe focus or clipped panel at %d." % bit
		if bit in [2, 3]:
			if tubes.rate != 0:
				return "The tuned pair never held still."
			tubes._process(1.25)
			if tubes.rate != Q.ERRORS[bit - 1]:
				return "Did not hear the next pair before the spoon."
		_press(2, pad)
		if not Q.heard(GameState.side_state[Q.ID]) or not tubes.voice.playing:
			return "No sound at %d." % bit
		var strip: Tubes.Strip = keys.page._actions.get_parent().get_child(1)
		if bit == 0:
			if strip.rates.size() != 1 or _peaks(strip.curve(strip.rates[0], 40)) != 8 or "1.6" in str(keys.page._said):
				return "The strip must show eight bumps without the answer."
			var save: Dictionary = SaveGame.snapshot()
			_press(10, pad)
			_press(-1, pad)
			keys.page.free()
			room.use("tubes")
			keys.page = tubes.get_child(-1) as SideCardUI
			if Q.line("five") not in keys.page._said:
				return "The hint disappeared on reopening."
			keys.page._number.text = "7"
			var why: String = SaveGame.restore(save)
			if why != "":
				return why
			# A load forgets walkers. Let the hall publish our pose again.
			await keys.root.get_tree().process_frame
			await keys.root.get_tree().process_frame
			if Q.line("five") in keys.page._said or keys.page._number.text != "":
				return "An old save kept the draft or hint."
			for digit: int in [3, 13, 8]:
				_press(digit, pad)
			_press(-1, pad)
		else:
			if strip.rates != [Q.ERRORS[bit - 1], tubes.rate] or not tubes.water.visible:
				return "Missing water or comparison."
			GameSettings.set_reduced_effects(true)
			tubes._process(0.1)
			var light: float = tubes.glow.emission_energy_multiplier
			tubes._process(0.2)
			if tubes.glow.emission_energy_multiplier != light or not tubes.threads.visible or tubes.threads.mesh.get_aabb().size.x < 0.19:
				return "Unsteady threads."
			_press(1 + int(answer(GameState, bit)), pad)
		if GameState.side_state[Q.ID].stage != Q.STAGES[bit + 1]:
			return "Stuck at %d with %s." % [bit, keys.page._shell.note.text]
	if keys.page._again.text != Q.line("top"):
		return "With every pair still there is nothing to listen to again."
	var closing: String = _close_and_reopen(room)
	if closing != "":
		return closing
	keys.page._hold_until = 0
	await keys.root.get_tree().process_frame
	_press(2, pad)
	if not QuestEngine.is_done(GameState, Q.ID) or tubes.index != 1:
		return "No goodnight tune."
	return _evenings(room)

## A hall built at a middle stage (a load, a late guest) has its water and is quiet. A card
## closed over a sounding pair, or over the wait before the next one, takes the sound with it.
func _close_and_reopen(room: LowerGalleryRoom) -> String:
	var row: Dictionary = GameState.side_state[Q.ID]
	var held: Dictionary = row.duplicate(true)
	var why: String = ""
	keys.page.free()
	for stage: String in ["one", "two", "three"]:
		row.stage = stage
		row.found = 0
		var tubes := Tubes.new()
		room.add_child(tubes)
		if not tubes.water.visible or tubes.voice.playing or tubes.threads.visible:
			why = "Wrong water or a sound on entry at " + stage
		if stage != "three":
			tubes.open_card()
			if not tubes.voice.playing or not tubes.threads.visible:
				why = "No pair to hear at " + stage
			(tubes.get_child(-1) as SideCardUI).free()
			tubes._process(1.3)
			if tubes.voice.playing or tubes.threads.visible:
				why = "The pair outlived its card at " + stage
			tubes.open_card()
			tubes._sound(0, 0.0)
			(tubes.get_child(-1) as SideCardUI).free()
			tubes._process(1.3)
			if tubes.voice.playing:
				why = "The next pair began with the card closed at " + stage
			# The host sends the poured water after this guest has left the card.
			row.found = 1 << Q.STAGES.find(stage)
			GameState.side_changed.emit()
			if not tubes.wet or tubes.voice.playing or tubes.threads.visible:
				why = "A late reply sounded a closed pair at " + stage
			# Someone who never opened the card still hears a friend's pour.
			var onlooker := Tubes.new()
			room.add_child(onlooker)
			row.found = 0
			GameState.side_changed.emit()
			onlooker.voice.stop()
			row.found = 1 << Q.STAGES.find(stage)
			GameState.side_changed.emit()
			if not onlooker.wet or not onlooker.voice.playing:
				why = "A friend's pour was silent for a card never opened at " + stage
			onlooker.free()
		tubes.free()
	row.merge(held, true)
	room.use("tubes")
	keys.page = room.tubes.get_child(-1) as SideCardUI
	return why

func _evenings(room: LowerGalleryRoom) -> String:
	var tubes: Tubes = room.tubes
	var melody: Array[float] = [160, 200, 240, 200, 160, 150, 160, 120, 150, 160, 200, 160, 150, 160, 150, 120]
	for i: int in 16:
		if not is_equal_approx(tubes.voice.pitch_scale * 160, melody[i]) or tubes.voice.stream != SingingCaveSounds.CHIME:
			return "Wrong chime at note %d." % i
		tubes._process(0.625)
		if tubes.index != (i + 2 if i < 15 else -1):
			return "Short or long tune."
	Tubes.evening = []
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 19)
	var before: Dictionary = SaveGame.snapshot()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 20)
	tubes._process(0)
	tubes._process(0.7)
	room.use("tubes")
	if tubes.index != 2:
		return "No evening tune or a restart."
	for i: int in 15:
		tubes._process(0.625)
	for hour: float in [20.5, 19, 20]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, hour)
		tubes._process(0)
		if tubes.index != -1:
			return "Played twice."
	var again := Tubes.new()
	room.add_child(again)
	again._process(0)
	var twice: bool = again.index != -1
	again.free()
	if twice:
		return "Coming back in played it twice."
	room.use("tubes")
	if tubes.index != 1:
		return "No tap."
	room.tubes.get_children().filter(func(child: Node) -> bool: return child is SideCardUI).map(func(child: Node) -> void: child.free())
	if tubes.index != 1:
		return "Closing the card cut the goodnight tune."
	for hour: float in [20.5, 21.5]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(5, hour)
		var fresh := Tubes.new()
		room.add_child(fresh)
		fresh._process(0)
		var started: bool = fresh.index == 1
		fresh.free()
		if started != (hour < 21):
			return "Wrong tune on entry."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 20)
	tubes._process(0)
	if SaveGame.restore(before) != "": return "Could not load the earlier evening."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 20)
	var loaded := Tubes.new()
	room.add_child(loaded)
	loaded._process(0)
	var played: bool = loaded.index == 1
	loaded.free()
	return "" if played else "Loading before the same evening silenced the tune."
