extends "res://tests/coop_net.gd"

const Ping := preload("res://scripts/autoload/CoopPing.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Helper := preload("res://tests/test_planboard_kestrel_ui.gd")
const ME := "player_1"
const FRIEND := "player_2"
var helper := Helper.new()
var errors: Array[String] = []


func _check(ok: bool, reason: String) -> void:
	if not ok:
		errors.append(reason)


func _waves(session: Node) -> Ping:
	var pings := Ping.new()
	var farm: Node = session.commands.state
	farm.walkers_node = Walkers.new()
	pings.start(session, farm, farm.walkers_node)
	return pings


func _done(pings: Array[Ping], elapsed: float) -> String:
	GameClock.elapsed_days = elapsed
	for ping: Ping in pings:
		ping.walkers.free()
		ping.free()
	return _finish(", ".join(errors))


func test_solo_wave_nearest_in_front_and_daily_credit() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var ping := _waves(_session())
	var farm: Node = ping.farm
	var bram: Vector2 = farm.npc_pose("bram").at
	# At supper both are ahead. Then turn away from Bram toward Lin.
	ping.walkers.out[ME] = [bram.x, 0.0, bram.y + 2.0, 0.0, 0.0]
	_check(ping.ping("wave", Vector2.ZERO, 0) and ping.replies.keys() == ["bram"], "nearest")
	ping.ping("wave", Vector2.ZERO, 19999)
	_check(ping.replies.get("bram", {}).get("made") == 0, "early wave")
	ping._taken_at.clear()
	ping._asked_at = 0
	ping.ping("wave", Vector2.ZERO, 20000)
	_check(ping.replies.get("bram", {}).get("made") == 20000, "20 seconds")
	_check(NpcMoods.bond(farm, "bram", ME).friendship == 1, "one point today")
	ping.walkers.out[ME] = [bram.x + 1, 0.0, bram.y, -PI / 2, 0.0]
	ping.ping("wave", Vector2.ZERO, 40000)
	_check(ping.replies.has("lin") and ping.replies.bram.made == 20000, "behind")
	GameClock.elapsed_days += 1
	ping.walkers.out[ME] = [bram.x, 0.0, bram.y + 2, 0.0, 0.0]
	ping.ping("wave", Vector2.ZERO, 60000)
	_check(NpcMoods.bond(farm, "bram", ME).friendship == 2, "tomorrow")
	return _done([ping], elapsed)


class Lake extends Node:
	func opening() -> Node:
		return self


func test_no_wave_during_talk_scene_or_sleep() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var ping := _waves(_session())
	var at: Vector2 = ping.farm.npc_pose("bram").at
	ping.walkers.out[ME] = [at.x, 0.0, at.y + 2, 0.0, 0.0]
	_check(ping.farm.npc_conversation("bram", 1, 0, ME), "open talk")
	ping.ping("wave", Vector2.ZERO, 0)
	_check(ping.replies.is_empty(), "answered during talk")
	ping.farm.npc_conversation("bram", 1, -1, ME)
	var lake := Lake.new()
	helper._tree().root.add_child(lake)
	lake.add_to_group(PuckerLake.GROUP)
	ping.ping("wave", Vector2.ZERO, 20000)
	lake.free()
	_check(ping.replies.is_empty(), "answered during scene")
	GameClock.elapsed_days = 0.8
	ping.ping("wave", Vector2.ZERO, 40000)
	_check(ping.replies.is_empty(), "asleep")
	return _done([ping], elapsed)


func test_friends_see_the_same_wave() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var host := _host()
	var other := _guest(host)
	var a := _waves(host)
	var b := _waves(other)
	var at: Vector2 = a.farm.npc_pose("bram").at
	a.walkers.out[FRIEND] = [at.x, 0.0, at.y + 8.1, 0.0, 0.0]
	a._on_pinged(FRIEND, ["wave", 0.0, 0.0], -1000)
	_check(a.replies.is_empty(), "too far")
	a.walkers.out[FRIEND][2] = at.y + 7.9
	_check(b.ping("wave") and _until(func() -> bool: return b.replies.has("bram")), "guest reply")
	_check(a.replies.get("bram", {}).get("line") == b.replies.get("bram", {}).get("line"), "same line")
	_check(NpcMoods.bond(a.farm, "bram", FRIEND).friendship == 1 and NpcMoods.bond(a.farm, "bram", ME).friendship == 0, "owner")
	a.walkers.out[ME] = a.walkers.out[FRIEND]
	var made: int = a.replies.bram.made
	a.ping("wave", Vector2.ZERO, made + 1000)
	_check(a.replies.bram.made == made and NpcMoods.bond(a.farm, "bram", ME).friendship == 1, "shared pause")
	return _done([a, b], elapsed)


func _beside_bram(day: int) -> void:
	GameClock.elapsed_days = day - 1
	GameState.npc_rounds.clear()
	GameState.player_places.clear()
	var at: Vector2 = GameState.npc_pose("bram").at
	CoopWalkers.out[ME] = [at.x, 0.0, at.y + 1, 0.0, 0.0]
	GameState._talked_on[ME] = {"bram": day}


func _visit(body: Callable) -> String:
	errors.clear()
	var before := CoopWalkers.out.duplicate(true)
	var remote := FarmCommands.remote
	var answer: String = await helper._with_state(func() -> String:
		GameState.npc_bonds.clear()
		_beside_bram(1)
		await body.call()
		return ", ".join(errors))
	CoopWalkers.out.assign(before)
	FarmCommands.remote = remote
	return answer


func _page() -> ConversationUI:
	var talk := ConversationUI.new()
	talk.npc_id = "bram"
	talk._character = NpcMoods.definition("bram")
	helper._tree().root.add_child(talk)
	for i: int in 4:
		var key := helper._find_button(talk, ConversationUI.JOKE)
		if key != null:
			key.pressed.emit()
			_check(helper._find_button(talk, "Back").has_focus(), "safe focus")
			return talk
		var more := helper._find_button(talk, ConversationUI.MORE)
		if more == null:
			break
		more.pressed.emit()
	errors.append("no joke button")
	return talk


func test_both_endings_and_a_groan_through_buttons() -> String:
	return await _visit(func() -> void:
		var own := NpcMoods.bond(GameState, "bram", ME, true)
		var words := Jokes.words("bram")
		for day: int in [1, 2]:
			_beside_bram(day)
			var talk := _page()
			var page: Dictionary = talk._joke
			_check(talk._choices.size() == 3, "three endings")
			var answer: Button = helper._find_button(talk, page.row[day + 1])
			answer.pressed.emit()
			_check(talk._reply.contains(words.right if day == 1 else words.wrong) and talk._reply.contains(page.row[2]), "laugh")
			_check(own.friendship == day and own.heard.has(page.key), "heard")
			talk.free()
		var lin := NpcMoods.bond(GameState, "lin", ME, true)
		lin.heard = {"mug": 1}
		lin.joked = 1
		for day: int in range(3, 50):
			_beside_bram(day)
			if Jokes.deal(GameState, "bram", ME, day).has("tell"):
				var talk := _page()
				_check(talk._choices.size() == 1, "only Lin's joke")
				talk._choices[0].pressed.emit()
				_check(talk._reply.contains(words.groan) and own.get("groan") == day and own.friendship == 3, "groan")
				talk.free()
				return
		errors.append("no turn to tell"))


func test_repeat_cannot_pay_twice_and_round_does_not_repeat() -> String:
	return await _visit(func() -> void:
		var seen: Array[String] = []
		for day: int in range(1, 7):
			_beside_bram(day)
			var key: String = Jokes.deal(GameState, "bram", ME, day).key
			_check(key not in seen if day < 6 else key == seen[0], "repeated out of turn")
			seen.append(key)
			var args: Array = ["bram", day, key, 1]
			_check(FarmCommands.execute(ME, &"npc_joke", args) == "", "first request")
			_check(FarmCommands.execute(ME, &"npc_joke", args) != "", "repeat accepted")
			_check(NpcMoods.bond(GameState, "bram", ME).friendship == day, "duplicate friendship")
		_check(GameState.npc_joke("bram", 5, seen[4], 1, ME) != "", "late reply"))


func test_unheard_joke_and_remote_talk_refused() -> String:
	return await _visit(func() -> void:
		var lin := NpcMoods.bond(GameState, "lin", ME, true)
		lin.heard = {"mug": 1}
		lin.joked = 1
		for day: int in range(2, 50):
			_beside_bram(day)
			if Jokes.deal(GameState, "bram", ME, day).has("tell"):
				_check(GameState.npc_joke("bram", day, "lin/fern", -1, ME) != "", "unheard joke accepted")
				CoopWalkers.out[ME][0] += 20
				_check(GameState.npc_joke("bram", day, "lin/mug", -1, ME) != "", "distant")
				_beside_bram(day)
				GameState.player_places[ME] = ["dome", 0]
				_check(GameState.npc_joke("bram", day, "lin/mug", -1, ME) != "", "wrong place")
				_check(NpcMoods.bond(GameState, "bram", ME).friendship == 0, "paid a refusal")
				return
		errors.append("no retell"))


class SlowHost extends RefCounted:
	signal sent
	var lost: bool = true

	func ask(action: StringName, _args: Array) -> Variant:
		if action == &"npc_conversation":
			return true
		if lost:
			return null
		await sent
		return ""


func test_lost_answer_and_leaving_before_a_late_answer() -> String:
	return await _visit(func() -> void:
		var host := SlowHost.new()
		FarmCommands.remote = host.ask
		FarmCommands.guest = true
		var talk := _page()
		talk._choices[0].pressed.emit()
		_check("No answer" in talk._reply and not talk._busy and not FarmCommands._waiting, "lost answer")
		host.lost = false
		talk._choices[0].pressed.emit()
		_check(FarmCommands._waiting, "waiting")
		talk._input(helper._cancel_event())
		_check(talk._closing and not FarmCommands._waiting, "Esc did not cancel")
		host.sent.emit()
		_check(talk._joked == -1, "late answer")
		await helper._tree().process_frame)


func test_round_trip_and_bad_stamps() -> String:
	return await _visit(func() -> void:
		var old := GameState.farm_to_dict()
		var own := NpcMoods.bond(GameState, "bram", ME, true)
		own.merge({"joked": 1, "heard": {"horn": 0}, "groan": 1, "waved": 0})
		var good := GameState.farm_to_dict()
		var copy: Node = GameStateScript.new()
		copy.build_registry()
		_check(copy.farm_from_dict(good) == "" and copy.npc_bonds == GameState.npc_bonds, "load")
		_check(copy.farm_from_dict(old) == "" and Jokes.heard_from(copy, ME).is_empty(), "old save")
		for change: Dictionary in [{"heard": []}, {"heard": {"fake": 1}}, {"heard": {"horn": true}}, {"heard": {"horn": 2}}, {"joked": 2}, {"groan": -1}, {"waved": "0"}]:
			var bad := good.duplicate(true)
			bad.npc_bonds[ME].bram.merge(change, true)
			_check(copy.farm_dict_problem(bad) != "", "accepted %s" % [change])
		FarmCommands.guest = true
		_check(FarmSync.join(FarmSync.capture(GameState), copy) == "" and copy.npc_bonds == GameState.npc_bonds, "join")
		own.waved = 2
		_check(FarmSync.update(FarmSync.capture(GameState), copy) != "", "future sync")
		copy.free())


func test_every_joke_has_three_short_unique_endings() -> String:
	errors.clear()
	var lines: Dictionary = {}
	for id: String in Jokes.PEOPLE:
		var words := Jokes.words(id)
		_check(words.rows.size() == 5 and words.groans.size() == 3, id)
		for kind: String in ["ask", "right", "wrong", "laugh", "groan"]:
			_check(words[kind].length() in range(1, 81), kind)
		for row: Array in words.rows.values():
			_check(row.size() == 5 and row[0] in Jokes.SUBJECTS and row[1].ends_with("?"), id)
			for i: int in range(1, 5):
				var line: String = row[i]
				_check(line != "" and line not in lines and line.length() <= (80 if i == 1 else 36), line)
				lines[line] = true
	_check(lines.size() == 160, "40 complete jokes")
	return ", ".join(errors)


func test_all_endings_at_largest_text_size() -> String:
	return await _visit(func() -> void:
		var sizes := preload("res://tests/test_text_size.gd").new()
		var view := SubViewport.new()
		view.size = Vector2i(1280, 720)
		view.size_2d_override = Vector2i(Vector2(view.size) / sizes.LARGEST)
		view.size_2d_override_stretch = true
		helper._tree().root.add_child(view)
		var talk := ConversationUI.new()
		talk.npc_id = "bram"
		talk._character = NpcMoods.definition("bram")
		view.add_child(talk)
		for id: String in Jokes.PEOPLE:
			for row: Array in Jokes.words(id).rows.values():
				talk._path.assign([ConversationUI.JOKE])
				talk._joke = {"row": row, "start": 0, "key": "preview"}
				talk._refresh()
				await sizes._frames()
				_check(talk._choices.size() == 3 and sizes._outside(talk) == "", row[1])
				for button: Button in talk._choices:
					_check(button.size.y >= button.get_minimum_size().y and not button.get_global_rect().intersects(talk._scroll.get_global_rect()), button.text)
		view.free())


func test_notebook_earns_stickers_and_names_the_teller() -> String:
	return await _visit(func() -> void:
		for id: String in Jokes.PEOPLE:
			var own := NpcMoods.bond(GameState, id, ME, true)
			own.groan = 5
			own.joked = 5
			if id in ["lin", "bram"]:
				own.heard = {}
				for key: String in Jokes.words(id).rows:
					own.heard[key] = own.heard.size()
		var book := Notebook.sections(Notebook.JOKES, GameState, ME)
		_check(Notebook.tally(book) == [12, 45], "ten jokes, two stickers")
		var first: Dictionary = book[1].rows[0]
		_check(first.name == "Bram" and first.text.ends_with(Jokes.words("bram").rows.horn[2]), "teller and ending")
		_check(Notebook.tally(Notebook.sections(Notebook.JOKES, GameState, FRIEND)) == [0, 45], "private page"))


func test_dome_listener_and_personal_guest_turns() -> String:
	errors.clear()
	var elapsed := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	var host := _host()
	var guest := _guest(host)
	var people := CoopSession.players.duplicate()
	CoopSession.players.assign(host.players)
	var ping := _waves(host)
	var farm: Node = ping.farm
	farm.player_places[FRIEND] = ["dome", 0]
	ping._on_pinged(FRIEND, ["wave", 0.0, 0.0], 0)
	_check(ping.replies.has("lin"), "wave from the dome camera")
	for who: String in [ME, FRIEND]:
		farm.player_places[who] = ["dome", 0]
		farm._talked_on[who] = {"lin": 1}
	var page := Jokes.deal(farm, "lin", ME, 1)
	var args: Array = ["lin", 1, page.key, 0]
	for link: Dictionary in host._links.values():
		link.tokens = 30.0
	var response := _request(guest, &"npc_joke", args)
	_check(host.commands.execute(ME, &"npc_joke", args) == "", "host joke")
	_check(_until(func() -> bool: return not response.is_empty()) and response == [""], "guest request")
	_check(NpcMoods.bond(farm, "lin", FRIEND).friendship == 2 and NpcMoods.bond(farm, "lin", ME).friendship == 1, "separate turns")
	CoopSession.players.assign(people)
	return _done([ping], elapsed)


func test_pet_hops_once_for_its_owner() -> String:
	var pet := PetFollower.new()
	pet.species_id = "curlyhair"
	var target := Node3D.new()
	helper._tree().root.add_child(target)
	target.add_child(pet)
	var marks := CoopPing.marks.duplicate(true)
	CoopPing._keep(ME, ["wave", "farm", 0, 0.0, 0.0], Time.get_ticks_msec() - 250)
	pet.follow(target, null, 0.01, ME)
	var up: float = pet._visual.position.y
	CoopPing.marks[ME].made -= 500
	pet.follow(target, null, 0.01, ME)
	var down: float = pet._visual.position.y
	CoopPing.marks = marks
	target.free()
	return "" if up > 0.2 and down < 0.05 else "The spider should hop and land."
