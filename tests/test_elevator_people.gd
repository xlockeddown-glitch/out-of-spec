extends RefCounted
## Slice 539: Merritt Upshaw and the Penhallows. Where they stand, who may talk to them, what they
## say at each stage, and that nothing is said too early. The rules are ElevatorTalk's.

const Car: GDScript = preload("res://tests/test_elevator_car.gd")
const Rooms: GDScript = preload("res://tests/test_elevator_ui.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const FRIEND: String = "friend539"
const LOBBY: String = ElevatorRooms.LOBBY_ID
const HOTEL: String = "elevator_f2"
const IDS: Array[String] = ["merritt", "aurelia"]

## What gives a secret away -> the first stage at which a line of the story may say it.
## Mrs. Bell is for the quests alone.
const SECRETS: Dictionary[String, String] = {
	"halfway": "agreed", "ceiling": "agreed", "above": "agreed", "upstairs": "agreed", "middle": "agreed",
	"bell": "never", "spider": "never", "tarantula": "never", "molt": "never",
	"sixth": "counted", "notch": "counted", "but one": "counted", "not yet": "counted",
	"mother": "top", "constance": "top",
}

var _car: Car = Car.new()
var _rooms: Rooms = Rooms.new()


func _state(stage: String, lobby: bool = true) -> Dictionary:
	var state: Dictionary = ElevatorCase.clean()
	state.stage = stage
	if stage not in ["", "called"]:
		state.weights = 1200
		if lobby:
			state.stops = ElevatorCase.STOPS.duplicate()
	return state


## A farm with the elevator running and Merritt out, and nobody befriended yet.
func _farm(check: Callable) -> String:
	return _car._with_farm(func() -> Variant:
		GameState.set_world_seed(539)
		GameState.elevator_state = _state("running")
		_strangers()
		return check.call())


func _strangers() -> void:
	GameState.npc_bonds.clear()
	GameState.npc_moods.clear()
	GameState._talked_on.clear()


func _stand_by(who: String, id: String, off: Vector3 = Vector3.ZERO) -> void:
	var at: Vector3 = ElevatorTalk.talk_spot(ElevatorTalk.PLACES[id]) + off
	CoopWalkers.enter_area(who, ElevatorTalk.PLACES[id]["area"], [at.x, at.y, at.z, 0.0, 0.0])


func _friendship(id: String, who: String = HOST) -> int:
	return int(NpcMoods.bond(GameState, id, who)["friendship"])


func _mood(id: String) -> String:
	return NpcMoods.view(GameState, id)["mood"]


## Every string in `value`, but not the key names.
func _strings(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is String:
		out.append(value)
	elif value is Array:
		for part: Variant in value:
			out.append_array(_strings(part))
	elif value is Dictionary:
		for part: Variant in (value as Dictionary).values():
			out.append_array(_strings(part))
	return out


## The first secret `text` gives away at `stage` ("" for a line that shows at any), or "".
func _gives_away(text: String, stage: String) -> String:
	for word: String in SECRETS:
		var from: int = ElevatorCase.ORDER.find(SECRETS[word])
		if text.to_lower().contains(word) and (from < 0 or ElevatorCase.ORDER.find(stage) < from):
			return word
	return ""


# --- The files --------------------------------------------------------------------

func test_the_two_files_hold() -> String:
	return _farm(func() -> String:
		for id: String in IDS:
			var character: Dictionary = NpcMoods.definition(id)
			var why: String = NpcMoods.problem(character)
			if why != "":
				return "%s: %s" % [id, why]
			if character["quests"] != [] or character["friend_at"] != 20:
				return "%s should have no quest and be a friend at 20." % id
			var choices: Array = character["choices"]
			for mood: String in character["moods"]:
				var row: Dictionary = character["moods"][mood]
				if row["lines"].size() < 4 or row["friend_lines"].size() < 2 or row["price_scale"] != 1.0 or not NpcTalk.FIGURE_MOODS.has(mood):
					return "%s, %s: too few lines, a price or no face for it." % [id, mood]
				GameState.npc_moods[id] = NpcMoods._normal(character)
				GameState.npc_moods[id]["mood"] = mood
				for friendship: int in [0, 1, 2]:
					NpcMoods.bond(GameState, id, HOST, true)["friendship"] = friendship
					var shown: Array = NpcMoods.available_choices(GameState, id, HOST).map(func(choice: Dictionary) -> String: return choice["id"])
					var wanted: Array = choices.slice(0, 3 if friendship >= 2 else 2).map(func(choice: Dictionary) -> String: return choice["id"])
					if shown != wanted:
						return "%s, %s at friendship %d shows %s." % [id, mood, friendship, shown]
		return ""
	)


func test_nothing_is_said_too_early() -> String:
	for id: String in IDS:
		for text: String in _strings(NpcMoods.definition(id)):
			var word: String = _gives_away(text, "")
			if word != "":
				return "%s says '%s' on any day: %s" % [id, word, text]
		for stage: String in ElevatorCase.ORDER:
			for day: int in [6, 7]:
				var said: String = ElevatorTalk.now_line(_state(stage), id, day)
				var word: String = _gives_away(said, stage)
				if word != "":
					return "%s says '%s' at '%s': %s" % [id, word, stage, said]
	return ""


func test_the_line_of_each_stage() -> String:
	# Stage -> how each line begins.
	var begins: Dictionary[String, Array] = {
		"": ["", ""], "called": ["", ""],
		"running": ["Five floors", "You came by"], "ordered": ["Five floors", "You came by"],
		"measured": ["You carry", "Your little clock"],
		"agreed": ["The signs", "Halfway is"],
		"counted": ["Not yet", "Halfway is"],
		"top": ["I went up.", "Merritt sent us"],
	}
	if begins.keys() != (ElevatorCase.ORDER as Array):
		return "The stages changed: %s." % [ElevatorCase.ORDER]
	for stage: String in begins:
		for i: int in IDS.size():
			var said: String = ElevatorTalk.now_line(_state(stage), IDS[i], 6)
			if (said == "") != (begins[stage][i] == "") or not said.begins_with(begins[stage][i]):
				return "%s at '%s' says '%s'." % [IDS[i], stage, said]
	if not ElevatorTalk.now_line(_state("agreed"), "aurelia").contains("Leopold: "):
		return "Leopold should wonder about it too."
	var top: Dictionary = _state("top")
	if not ElevatorTalk.now_line(top, "merritt", 7).begins_with("My mother") or ElevatorTalk.now_line(top, "merritt", 8) != ElevatorTalk.now_line(top, "merritt", 6):
		return "Merritt's two lines should take turns by the day."
	return ""


# --- Where they are and who may talk ----------------------------------------------

func test_where_they_can_be_met() -> String:
	for stage: String in ElevatorCase.ORDER:
		var runs: bool = stage not in ["", "called"]
		for lobby: bool in [false, true]:
			var state: Dictionary = _state(stage, lobby)
			var merritt: Dictionary = ElevatorTalk.place_of(state, "merritt")
			if merritt.get("area", "") != (LOBBY if runs and lobby else ""):
				return "Merritt at '%s', told %s: %s." % [stage, lobby, merritt]
			if ElevatorTalk.place_of(state, "aurelia").get("area", "") != (HOTEL if runs else ""):
				return "The Penhallows at '%s'." % stage
			if not ElevatorTalk.place_of(state, "leopold").is_empty() or not ElevatorTalk.place_of(state, "bram").is_empty():
				return "Somebody else has a place."
	for id: String in IDS:
		var place: Dictionary = ElevatorTalk.PLACES[id]
		if WalkArea.get_area(place["area"]).is_solid(place["cell"]):
			return "Nobody can stand at %s's talk cell." % id
		if ElevatorRooms.CELLS[place["area"]].values().has(place["cell"]):
			return "%s's talk cell is a station." % id
	return ""


func test_who_may_talk() -> String:
	return _farm(_check_who_may_talk)


func _check_who_may_talk() -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.append(FRIEND)
	var why: String = _refusals()
	CoopSession.players.assign(players)
	CoopWalkers.riding.erase(FRIEND)
	GameState.robots.erase("robot539")
	return why


func _refusals() -> String:
	for id: String in IDS:
		var other: String = "aurelia" if id == "merritt" else "merritt"
		for who: String in [HOST, FRIEND]:
			CoopWalkers.leave_area(who)
			if GameState.npc_reach_problem(id, who) != ElevatorQuests.line("wrong_room"):
				return "%s spoke to %s from outside." % [who, id]
			_stand_by(who, other)
			if GameState.npc_reach_problem(id, who) != ElevatorQuests.line("wrong_room"):
				return "%s spoke to %s from another room." % [who, id]
			_stand_by(who, id, Vector3(0.0, 0.0, WalkArea.REACH_M + 0.1))
			if GameState.npc_reach_problem(id, who) != ElevatorQuests.line("near"):
				return "%s spoke to %s from too far." % [who, id]
			_stand_by(who, id, Vector3(0.0, 0.0, WalkArea.REACH_M - 0.1))
			if GameState.npc_reach_problem(id, who) != "":
				return "%s near %s heard: %s" % [who, id, GameState.npc_reach_problem(id, who)]
		# Not there yet comes before too far.
		_stand_by(HOST, id, Vector3(0.0, 0.0, WalkArea.REACH_M + 0.1))
		GameState.elevator_state = _state("called")
		var early: String = GameState.npc_reach_problem(id, HOST)
		if early != "Nobody is here just now." or GameState.talk_to_npc(id, HOST) != early:
			return "%s before the elevator runs: '%s'." % [id, early]
		GameState.elevator_state = _state("running")
		_stand_by(FRIEND, id)
		CoopWalkers.riding[FRIEND] = HOST
		if GameState.npc_reach_problem(id, FRIEND) != ElevatorCar.line("players_only"):
			return "A rider spoke to %s." % id
		CoopWalkers.riding.erase(FRIEND)
		GameState.robots["robot539"] = {}
		_stand_by("robot539", id)
		if GameState.npc_reach_problem(id, "robot539") != ElevatorCar.line("players_only"):
			return "A robot spoke to %s." % id
		GameState.robots.erase("robot539")
	return ""


func test_talk_choices_and_gifts() -> String:
	return _farm(func() -> String:
		# Who, the choice that counts, a liked, a neutral and a disliked crop, the normal and the happy mood.
		for row: Array in [
			["merritt", "ask_about_floors", "lensberry", "biscuit_reed", "bubble_pods", "steady", "pleased"],
			["aurelia", "ask_about_guests", "lensberry", "bubble_pods", "biscuit_reed", "grand", "delighted"],
		]:
			var id: String = row[0]
			_strangers()
			_stand_by(HOST, id)
			for turn: int in 2:  # The second time on one day changes nothing.
				var why: String = FarmCommands.execute(HOST, &"talk_to_npc", [id])
				if why != "" or _friendship(id) != 2 + 2 * turn:
					return "Talk %d with %s: '%s', %d." % [turn, id, why, _friendship(id)]
				why = FarmCommands.execute(HOST, &"npc_choose", [id, row[1]])
				if why != "" or _friendship(id) != 4 or _mood(id) != row[5]:
					return "Choice %d with %s: '%s', %d." % [turn, id, why, _friendship(id)]
			for gift: Array in [[row[2], 5, row[6]], [row[3], 2, row[5]], [row[4], 1, row[5]]]:
				_strangers()
				GameState.harvest_bin.assign([{"crop_id": gift[0], "in_spec": true}, {"crop_id": gift[0], "in_spec": true}])
				var why: String = FarmCommands.execute(HOST, &"npc_gift", [id, gift[0]])
				if why != "" or _friendship(id) != gift[1] or _mood(id) != gift[2]:
					return "%s given %s: '%s', %d, %s." % [id, gift[0], why, _friendship(id), _mood(id)]
				if FarmCommands.execute(HOST, &"npc_gift", [id, gift[0]]) == "" or _friendship(id) != gift[1] or GameState.harvest_bin.size() != 1:
					return "%s took a second gift on one day." % id
		return ""
	)


func test_a_save_from_before_them() -> String:
	return _farm(func() -> String:
		GameState.talk_to_npc("bram", HOST)
		var old: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
		if var_to_str(old).contains("aurelia"):
			return "A farm that never met them already lists them."
		for lap: int in 2:
			var why: String = GameState.farm_from_dict(old)
			if why != "":
				return "Load %d: %s" % [lap, why]
			GameState.local_player_id = HOST
			GameState._set_place(HOST, VallesDepth.ZONE, 0)
			for id: String in IDS:
				if _friendship(id) != 2 * lap:
					return "%s, load %d: friendship %d." % [id, lap, _friendship(id)]
				_stand_by(HOST, id)
				GameState._talked_on.clear()
				why = GameState.talk_to_npc(id, HOST)
				if why != "" or _friendship(id) != 2:
					return "%s, load %d: '%s', %d." % [id, lap, why, _friendship(id)]
			old = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
		return ""
	)


# --- In the real rooms --------------------------------------------------------------

func _walk_to(scene: WalkAreaScene, at: Vector3) -> void:
	scene.walker.position = at
	await _rooms._world._frames(3)


## The talk that is open now, closed again: whose it was, or "".
func _open_talk() -> String:
	await _rooms._world._frames(3)
	var screen := _rooms._world._tree().get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	if screen == null:
		return ""
	var whose: String = screen.npc_id
	screen.free()
	RoverController.input_blocked = false
	return whose


## "" when exactly these figures and click boxes are in the room.
func _wrong_people(scene: WalkAreaScene, names: Array[String]) -> String:
	for who: String in ["Merritt", "Aurelia", "Leopold"]:
		var wanted: int = 1 if who in names else 0
		for start: String in ["Person", "TalkSpot"]:
			var found: int = scene.find_children(start + who + "*", "", true, false).size()
			if found != wanted:
				return "%d of %s%s, not %d." % [found, start, who, wanted]
	return ""


## E at the talk cell opens the talk, E at every station is still the station's.
func _check_keys(scene: WalkAreaScene, id: String) -> String:
	await _walk_to(scene, ElevatorTalk.talk_spot(ElevatorTalk.PLACES[id]))
	if not str(scene.nearest_target().get("hint", "")).contains(NpcTalk.verb(id)):
		return "The key at %s's talk cell says %s." % [id, scene.nearest_target()]
	scene.use_nearest()
	var whose: String = await _open_talk()
	if whose != id:
		return "E at %s's talk cell opened '%s'." % [id, whose]
	for station: String in ElevatorRooms.CELLS[scene.area.id]:
		await _walk_to(scene, scene.area.cell_to_world(ElevatorRooms.CELLS[scene.area.id][station]))
		# With the car here, its door is what the gate's cell is for.
		var key: String = "landing" if station == "gate" and scene._landing != null and scene._landing.enabled else station
		if scene.nearest_target().get("call") != scene._interactions["elevator:" + key][0]:
			return "E at %s is not the station's." % station
	return ""


func test_merritt_comes_out_while_you_stand_there() -> String:
	return await _rooms._in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		var why: String = _wrong_people(scene, [])
		if why != "" or scene._interactions.has("elevator_person:merritt"):
			return "Before the tubes: " + why
		await _walk_to(scene, ElevatorTalk.talk_spot(ElevatorTalk.PLACES["merritt"]))
		if str(scene.nearest_target().get("hint", "")).contains("Merritt"):
			return "Words for somebody who isn't there."
		GameState.elevator_state.stops = ElevatorCase.STOPS.duplicate()
		GameState.elevator_changed.emit()
		await _rooms._world._frames(3)
		why = _wrong_people(scene, ["Merritt"])
		if why != "":
			return "After the tubes: " + why
		var figure := scene.find_child("PersonMerritt", true, false) as NpcFigure
		if not figure.position.is_equal_approx(Vector3(2.0, 0.0, 1.0)) or figure.find_children("*", "Light3D", true, false).size() > 0:
			return "Merritt stands wrong or brought a light."
		why = await _check_keys(scene, "merritt")
		if why != "":
			return why
		# And in again, once, should the state be taken back.
		GameState.elevator_state.stops = []
		await _rooms._world._frames(3)
		return _wrong_people(scene, [])
	)


func test_the_penhallows_at_their_desk() -> String:
	for visit: int in 2:
		var why: String = await _rooms._in_room(HOTEL, "running", _check_hotel)
		if why != "":
			return "Visit %d: %s" % [visit, why]
	return ""


func _check_hotel(scene: WalkAreaScene) -> String:
	var why: String = _wrong_people(scene, ["Aurelia", "Leopold"])
	if why != "":
		return why
	why = await _check_keys(scene, "aurelia")
	if why != "":
		return why
	for who: String in ["Aurelia", "Leopold"]:
		var click := scene.find_child("TalkSpot" + who, true, false) as Clickable
		await _walk_to(scene, ElevatorTalk.talk_spot(ElevatorTalk.PLACES["aurelia"]))
		click.clicked.emit()
		var whose: String = await _open_talk()
		if whose != "aurelia":
			return "A click on %s opened '%s'." % [who, whose]
		await _walk_to(scene, scene.area.cell_to_world(ElevatorRooms.CELLS[HOTEL]["port"]))
		click.clicked.emit()
		whose = await _open_talk()
		if whose != "":
			return "A click on %s from across the room opened a talk." % who
	# The pair show one mood, and it follows.
	GameState.npc_moods["aurelia"] = NpcMoods._normal(NpcMoods.definition("aurelia"))
	GameState.npc_moods["aurelia"]["mood"] = "wary"
	GameState.npc_moods_changed.emit()
	var icons: Array[String] = []
	for who: String in ["Aurelia", "Leopold"]:
		icons.append((scene.find_child("Person" + who, true, false) as NpcFigure).icon_mood())
	if icons[0] != icons[1] or icons[0] != NpcTalk.mood_of("aurelia"):
		return "The Penhallows show %s." % [icons]
	return ""


## The host has let Merritt out and this farm does not know yet: she talks, and no refusal is shown.
func test_a_guest_behind_the_host_talks_to_merritt() -> String:
	return await _rooms._in_room(LOBBY, "running", func(scene: WalkAreaScene) -> String:
		await _walk_to(scene, ElevatorTalk.talk_spot(ElevatorTalk.PLACES["merritt"]))
		var said: Array[String] = []
		var asked: Array[StringName] = []
		var hear: Callable = func(text: String) -> void: said.append(text)
		var remote: Callable = FarmCommands.remote
		GameState.phone_message.connect(hear)
		GameState._talked_on.clear()
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _arguments: Array) -> String:
			asked.append(action)
			return ""
		var opened: bool = NpcTalk.talk(scene, "merritt")
		var whose: String = await _open_talk()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		GameState.phone_message.disconnect(hear)
		if not opened or whose != "merritt" or not said.is_empty() or &"talk_to_npc" not in asked:
			return "The guest got '%s', was told %s, and asked for %s." % [whose, said, asked]
		return ""
	)
