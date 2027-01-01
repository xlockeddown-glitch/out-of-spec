extends RefCounted
## The Hill Breathes (slice 607): the rules alone, on the running farm and in the room.

const First := preload("res://tests/test_barrel_case.gd")
const Vote := preload("res://tests/test_vote_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Ground := preload("res://tests/test_groundfall_ui.gd")
const ID: String = HillQuests.ID
const READS: Array = [HillQuests.WIND_READ, HillQuests.NOON_READ, HillQuests.EVENING_READ]


## A farm whose vote is settled and whose hill has just been offered.
func _offered(ending: String, body: Callable) -> String:
	return First.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the vote."
		var why: String = Vote.new()._settled(farm, walkers, ending)
		farm.side_quests()
		if why != "" or not HillQuests.offered(farm):
			return "No offer after %s: %s" % [ending, why]
		return body.call(farm, walkers))


static func _go(walkers: Node, who: String, place: String) -> void:
	walkers.in_area.erase(who)
	if place == "room":
		var at: Vector3 = WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.CELLS.breathing_gap)
		walkers.enter_area(who, AiringCupboard.ID, [at.x, at.y, at.z, 0.0, 0.0])
	else:
		_stand(walkers, who, HillQuests.spot_of(place))


static func _stand(walkers: Node, who: String, at: Vector2) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


## Puts the quest at `stage` with `found`, as if it had been played to there.
static func _put(farm: Node, stage: String, found: int = 0) -> void:
	farm.side_state[ID] = SideCase.EMPTY.duplicate()
	farm.side_state[ID].stage = stage
	farm.side_state[ID].found = found
	if stage != "":
		farm.side_state[ID].by = GameState.HOST_PLAYER_ID


static func _orders(things: Array) -> Array:
	if things.size() < 2:
		return [things]
	var out: Array = []
	for thing: Variant in things:
		var rest: Array = things.duplicate()
		rest.erase(thing)
		for order: Array in _orders(rest):
			out.append([thing] + order)
	return out


func test_whole_quest_with_both_endings() -> String:
	for ending: String in VoteCase.CHOICES:
		var why: String = _offered(ending, _play_it.bind(ending))
		if why != "":
			return "%s: %s" % [ending, why]
	return ""


func _play_it(farm: Node, walkers: Node, ending: String) -> String:
	var who: String = GameState.HOST_PLAYER_ID
	var before: Array = [farm.credits, farm.lab_xp]
	# Where, what is asked of the farm, the stage after it, and what the answer has to say.
	var deeds: Array = [
		["ferro", farm.side_step.bind(ID, "talk", who), "asked", "Morning, hill."],
		["crack", farm.side_step.bind(ID, "open", who), "open", "four strips"],
		["room", farm.side_read.bind(ID, 0, who), "open", "The strip hangs still. It's just a draft."],
		["room", farm.side_read.bind(ID, 3, who), "found", "The strip pulls. This is the gap that breathes."],
		["barometer", farm.side_read.bind(ID, 6, who), "found", "620 Pa"],
		["barometer", farm.side_read.bind(ID, 7, who), "found", "589 Pa"],
		["room", farm.side_read.bind(ID, 5, who), "found", "The gap is 0.080 m². The wind is 5.0 m/s, all afternoon."],
		["room", farm.side_answer.bind(ID, 144000.0, who), "measured", "That's 600 m³ for each of Evenkeel's 240 people."],
		["dov", farm.side_step.bind(ID, "talk", who), "told", "I could take the twenty off and I'd still cry."],
	]
	for deed: Array in deeds:
		if QuestEngine.is_done(farm, ID):
			return "Done too soon."
		_go(walkers, who, deed[0])
		var answer: Dictionary = deed[1].call()
		var stage: String = farm.side_state[ID].stage
		if not answer.ok or stage != deed[2] or not answer.line.contains(deed[3]):
			return "%s: %s, now '%s'" % [deed, answer, stage]
		if AiringCupboard.is_open(farm) != (stage != "asked"):
			return "The crack is wrong at '%s'." % stage
		if stage == "told" and not answer.line.ends_with(HillQuests.line("quade_" + ending)):
			return "Quade should answer for %s: %s" % [ending, answer.line]
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
		if why != "" or copy.side_state != farm.side_state or AiringCupboard.is_open(copy) != AiringCupboard.is_open(farm):
			why = "A load at '%s' changed it. %s" % [stage, why]
		copy.free()
		if why != "":
			return why
	if not QuestEngine.is_done(farm, ID) or farm.credits != before[0] or farm.lab_xp != before[1] + 80:
		return "Wrong pay: %s CR, %s XP." % [farm.credits - before[0], farm.lab_xp - before[1]]
	return "" if farm.vote_stage == "settled" and farm.vote_choice == ending else "The vote changed."


func test_an_old_save_loads() -> String:
	return _offered("stay", func(farm: Node, _walkers: Node) -> String:
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(ID)
		saved.quest_state.erase(ID)
		var copy: Node = Offers.new()._farm()
		var why: String = copy.farm_from_dict(saved)
		if copy.side_state[ID] != SideCase.EMPTY or AiringCupboard.is_open(copy):
			why += " An old save opened the crack."
		copy.side_quests()
		if not HillQuests.offered(copy):
			why += " An old save gets no offer."
		copy.free()
		return why)


func test_the_gaps_in_every_order_cost_nothing() -> String:
	return _offered("down", func(farm: Node, walkers: Node) -> String:
		_go(walkers, GameState.HOST_PLAYER_ID, "room")
		var clock: float = GameClock.elapsed_days
		for order: Array in _orders(range(HillQuests.GAPS)):
			_put(farm, "open")
			for gap: int in order:
				# Nothing on the page may tell the gap that breathes from one nobody has tried.
				var page: String = str(HillQuests.room_card(farm.side_state[ID]))
				if page.contains(HillQuests.line("pulls")) or not page.contains(HillQuests.line("hang") % (gap + 1)):
					return "The page before gap %d is wrong: %s" % [gap, page]
				var answer: Dictionary = farm.side_read(ID, gap)
				if not answer.ok or answer.line != HillQuests.line("pulls" if gap == 3 else "still"):
					return "%s at gap %d: %s" % [order, gap, answer]
				if farm.side_state[ID].stage != ("found" if gap == 3 else "open"):
					return "%s: wrong stage after gap %d." % [order, gap]
				if gap == 3:
					break
		return "" if GameClock.elapsed_days == clock else "A wrong gap took time.")


func test_readings_in_every_order_and_both_ends() -> String:
	return _offered("stay", func(farm: Node, walkers: Node) -> String:
		var who: String = GameState.HOST_PLAYER_ID
		var clock: float = GameClock.elapsed_days
		for value: float in [124000.0, 144000.0, 164000.0]:
			for order: Array in _orders(READS):
				_put(farm, "found", 1 << HillQuests.LUNG)
				for thing: int in order:
					_go(walkers, who, "room")
					var early: Dictionary = farm.side_answer(ID, value)
					if early.ok or not early.line.contains(HillQuests.line("missing_%d" % thing)) or farm.side_state[ID].value != 0.0:
						return "An answer without reading %d: %s" % [thing, early]
					_go(walkers, who, "room" if thing == HillQuests.WIND_READ else "barometer")
					if not farm.side_read(ID, thing).ok:
						return "Reading %d in %s was refused." % [thing, order]
				_go(walkers, who, "room")
				if not farm.side_answer(ID, value).ok or farm.side_state[ID].stage != "measured":
					return "%s should be right." % value
		return "" if GameClock.elapsed_days == clock else "Readings, free refusals and right answers took time.")


func test_every_slip_has_its_hint_and_costs_an_hour() -> String:
	var slips: Dictionary = {
		"That's only the air that came out. How much room is there behind the wall?": [6900, 7200, 7500],
		"31 is pascals, not percent. How big a part of 620 is it?": [22000, 23226, 24500, 220, 232, 245],
		"That's right, but write out every zero.": [124, 144, 164],
		"How much air came out? What part of all the air was that?": [-5, 123, 165, 219, 246, 6899, 7501, 21999, 24501, 123999, 164001, 900000],
	}
	return _offered("stay", func(farm: Node, walkers: Node) -> String:
		var start: float = GameClock.elapsed_days
		_go(walkers, GameState.HOST_PLAYER_ID, "room")
		for hint: String in slips:
			for value: int in slips[hint]:
				GameClock.elapsed_days = start
				_put(farm, "found", HillQuests.ALL_READ | 1 << HillQuests.LUNG)
				var answer: Dictionary = farm.side_answer(ID, value)
				if answer.ok or answer.line != hint or farm.side_state[ID].stage != "found":
					return "%d: %s" % [value, answer]
				if absf((GameClock.elapsed_days - start) * 1440.0 - 60.0) > 1e-6:
					return "%d took %s minutes." % [value, (GameClock.elapsed_days - start) * 1440.0]
				var copy: Node = Offers.new()._farm()
				var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
				if why == "" and hint not in HillQuests.room_card(copy.side_state[ID]).lines:
					why = "The hint for %d is gone after a load." % value
				copy.free()
				if why != "":
					return why
		GameClock.elapsed_days = start
		return "" if farm.side_answer(ID, 144000.0).ok else "It can't be tried again at once.")


func test_only_a_person_at_the_right_place_does_it() -> String:
	return _offered("down", func(farm: Node, walkers: Node) -> String:
		var who: String = GameState.HOST_PLAYER_ID
		var full: int = HillQuests.ALL_READ | 1 << HillQuests.LUNG
		farm.robots["test_bot"] = {}
		for deed: Array in [["", 0, "ferro", "step", "talk"], ["asked", 0, "crack", "step", "open"], ["open", 0, "room", "read", 3],
				["found", 8, "barometer", "read", 6], ["found", 8, "barometer", "read", 7], ["found", 8, "room", "read", 5],
				["found", full, "room", "answer", 144000.0], ["measured", full, "dov", "step", "talk"]]:
			_put(farm, deed[0], deed[1])
			var held: Array = [farm.side_state.duplicate(true), GameClock.elapsed_days]
			var ask: Callable = func(asker: String) -> bool: return SideCase.act(farm, asker, ID, deed[3], deed[4]).ok
			for place: String in ["ferro", "crack", "room", "barometer", "dov"]:
				_go(walkers, who, place)
				if place != deed[2] and ask.call(who):
					return "%s was done at %s." % [deed, place]
			walkers.in_area.erase(who)
			if deed[2] == "room":
				var door: Vector3 = WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.EXIT)
				walkers.enter_area(who, AiringCupboard.ID, [door.x, door.y, door.z, 0.0, 0.0])
			else:
				var reach: float = AiringCupboard.REACH if deed[2] == "crack" else HillQuests.TALK_M
				_stand(walkers, who, HillQuests.spot_of(deed[2]) + Vector2(0, reach + 0.1))
			if ask.call(who):
				return "%s was done from too far off." % [deed]
			_go(walkers, who, deed[2])
			if deed[2] != "room":
				walkers.riding[who] = farm.rover_for(who)
				if ask.call(who):
					return "%s was done from a rover." % [deed]
				walkers.riding.erase(who)
				_go(walkers, who, deed[2])
			for other: String in [farm.MANAGER_ID, "test_bot", "absent"]:
				_go(walkers, other, deed[2])
				if ask.call(other):
					return "%s was done by %s." % [deed, other]
			if held != [farm.side_state, GameClock.elapsed_days]:
				return "A refusal for %s changed something." % [deed]
			if not ask.call(who):
				return "%s should work in its place." % [deed]
		return "")


func test_the_strip_and_ferro_keep_the_hours() -> String:
	for minute: int in 24 * 60:
		var hour: float = minute / 60.0
		var want: float = 0.0
		if hour >= 6.0 and hour < 18.0:
			want = -1.0 if hour <= 11.75 else (1.0 if hour >= 12.25 else NAN)
		var got: float = SilkStrip.lean(hour)
		if is_nan(want):
			if got <= SilkStrip.lean(hour - 1 / 60.0) or absf(got) >= 1.0:
				return "It doesn't turn smoothly at %.2f: %s" % [hour, got]
		elif not is_equal_approx(got, want):
			return "At %.2f it leans %s, not %s." % [hour, got, want]
		if HillQuests.greeting(hour) != HillQuests.line("ferro_morning" if hour >= 6.0 and hour < 12.0 else "ferro_later"):
			return "Wrong greeting at %.2f." % hour
	var strip := SilkStrip.new()
	strip._show(1.0)
	var out_m: float = strip._part.mesh.get_aabb().end.x
	strip._show(-1.0)
	var in_m: float = strip._part.mesh.get_aabb().end.x
	strip.free()
	return "" if out_m > 0.25 and in_m < 0.1 else "The silk's shape leans the wrong way: %s, %s" % [out_m, in_m]


func test_on_the_running_farm() -> String:
	for ending: String in VoteCase.CHOICES:
		var before: Callable = func() -> void:
			GameState.side_state = SideCase.clean()
			GameState.quest_state.erase(ID)
			Vote.new()._settled(GameState, CoopWalkers, ending)
			GameState.side_quests()
			CoopWalkers.out.clear()
		var why: String = await Ground.new()._on_the_farm(_on_farm, before)
		if why != "":
			return "%s: %s" % [ending, why]
	return ""


func _on_farm(world: RefCounted, farm: Node) -> String:
	for i: int in 12:
		await world._tree().physics_frame
	var why: String = _barometer(farm)
	if why != "":
		return why
	# The camp's own page stays in reach of everybody, at every stage.
	for stage: String in ["", "asked", "open", "found", "measured"]:
		_put(GameState, stage)
		for who: String in ["ferro", "dov", "tamsin", "posy"]:
			await world._stand(GroundfallCamp.stand_at(who))
			var here: Dictionary = farm.verb_target()
			var mine: bool = [stage, who] in [["", "ferro"], ["measured", "dov"]]
			if not here.has("hill" if mine else "groundfall") or here.verb != GroundfallUI.verb():
				return "At '%s' E by %s is %s." % [stage, who, here]
		for off: Array in [["ferro", Vector2(1.7, 0)], ["dov", Vector2(0, -1.7)]]:
			await world._stand(GroundfallCamp.stand_at(off[0]) + off[1])
			if not farm.verb_target().has("groundfall") or GroundfallUI.nearest_person() != off[0]:
				return "At '%s' the old page for %s is out of reach." % [stage, off[0]]
	# 1.5 m from Dov: towards the hatch the prompt still names Dov, and telling Dov is what it does.
	# Towards Tamsin or Posy one of those is nearer, so the talk there isn't Dov's.
	for to: Array in [[GroundfallCase.HATCH_AT, "dov"], [GroundfallCamp.stand_at("tamsin"), "tamsin"], [GroundfallCamp.stand_at("posy"), "posy"]]:
		var dov: Vector2 = GroundfallCamp.stand_at("dov")
		await world._stand(dov + dov.direction_to(to[0]) * 1.5)
		var there: Dictionary = farm.verb_target()
		if not there.has("hill" if to[1] == "dov" else "groundfall") or there.verb != GroundfallUI.verb() or GroundfallUI.nearest_person() != to[1]:
			return "Between Dov and %s E is %s." % [to[1], there]
	var way: Dictionary = QuestGuide.where_is(DataManager.get_value(&"quest_places", "steps/%s/open" % ID))
	if way.get("at", Vector2.ZERO) != CupboardCrack.MOUTH:
		return "The arrow for the crowbar goes to %s." % way
	var rock: CupboardCrack = farm.find_child("CupboardCrack", true, false)
	_put(GameState, "")
	GameState.side_changed.emit()
	for deed: Array in [["ferro", "asked"], ["crack", "open"]]:
		await world._stand(CupboardCrack.FRONT if deed[0] == "crack" else HillQuests.spot_of(deed[0]))
		if deed[0] == "crack" and world._verb(farm) != "Use the crowbar":
			return "The crack says %s." % world._verb(farm)
		if rock.width > 1.0 or not rock._strip.visible:
			return "The rock is wrong before '%s'." % deed[1]
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		if GameState.side_state[ID].stage != deed[1]:
			return "E at %s left it at '%s'." % [deed[0], GameState.side_state[ID].stage]
		if deed[0] != "crack": # Put the speech card away.
			world._tree().root.push_input(world._press(KEY_ESCAPE))
			await world._frames(3)
	why = _swing(rock._strip)
	if why != "":
		return why
	if rock.width < 1.0 or world._verb(farm) != AiringCupboard.line("enter"):
		return "The crack didn't open in front of the player."
	if (rock.find_child("Puff*", true, false) != null) == GameSettings.reduced_effects():
		return "The dust doesn't follow the reduced effects setting."
	_put(GameState, "found", 1 << HillQuests.LUNG)
	GameState.side_changed.emit()
	await world._stand(CampBarometer.AT + Vector2(0, 1.0))
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	var card: SideCardUI = _card(farm)
	if card == null or card._stops.size() != 3 or card._shell.title.text != HillQuests.line("barometer"):
		return "E at the barometer opened no page with two readings."
	card.free()
	return ""


## Ferro's strip on the rock, with all effects on: it goes over bit by bit, and sways once it leans.
func _swing(strip: SilkStrip) -> String:
	var held: Array = [GameClock.elapsed_days, GameSettings.reduced_effects()]
	GameSettings.set_reduced_effects(false)
	var why: String = ""
	for hour: float in [9.0, 15.0, 22.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, hour)
		var before: float = strip._shown
		strip._process(0.1)
		if absf(strip._shown - before) > 0.0701:
			why = "At %s o'clock the strip jumps from %s to %s." % [hour, before, strip._shown]
		var swayed: bool = false
		for i: int in 60:
			strip._process(0.1)
			swayed = swayed or strip._part.rotation.x != 0.0
		if not is_equal_approx(strip._shown, SilkStrip.lean(hour)) or (hour < 18.0 and not swayed):
			why = "At %s o'clock the strip on the rock shows %s, swaying: %s." % [hour, strip._shown, swayed]
	GameSettings.set_reduced_effects(held[1])
	GameClock.elapsed_days = held[0]
	return why


static func _card(parent: Node) -> SideCardUI:
	for child: Node in parent.get_children():
		if child is SideCardUI:
			return child
	return null


## Its foot is on the ground, and a player gets all the way round it.
func _barometer(farm: Node) -> String:
	var post: Node3D = farm.find_child("CampBarometer", true, false)
	if post == null or not post.is_visible_in_tree():
		return "No barometer."
	var brass: MeshInstance3D = post.find_child("Brass*", true, false)
	var bottom: float = (brass.global_transform * brass.mesh.get_aabb()).position.y
	if bottom > ClaimPatch.ground(CampBarometer.AT).y + CampBarometer.ground_under().x:
		return "The barometer's foot hangs in the air."
	if brass.mesh.get_faces().size() > 2000 * 3:
		return "The barometer has %d triangles." % (brass.mesh.get_faces().size() / 3)
	for who: String in GroundfallCase.PEOPLE + ["quade"]:
		if GroundfallCamp.stand_at(who).distance_to(CampBarometer.AT) < 1.2 + CampBarometer.FOOT_M:
			return "The barometer crowds %s." % who
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = Walker.capsule()
	var space: PhysicsDirectSpaceState3D = post.get_world_3d().direct_space_state
	ask.transform.origin = ClaimPatch.ground(CampBarometer.AT) + Vector3.UP
	if space.intersect_shape(ask).is_empty():
		return "The barometer isn't solid."
	for far: float in [0.9, 1.22]:
		for i: int in 24:
			ask.transform.origin = ClaimPatch.ground(CampBarometer.AT + Vector2.from_angle(TAU * i / 24) * far) + Vector3.UP
			var hits: Array = space.intersect_shape(ask)
			if not hits.is_empty():
				return "%s stands too near the barometer." % hits[0].collider.get_path()
	return ""


func test_the_room_follows_the_quest() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var old_id: String = WalkAreaScene.area_id
	var tree: SceneTree = Engine.get_main_loop()
	GameState.side_state = SideCase.clean()
	var why: String = Vote.new()._settled(GameState, CoopWalkers, "stay")
	GameState.side_quests()
	WalkAreaScene.area_id = AiringCupboard.ID
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene: WalkAreaScene = load(WalkAreaScene.SCENE_PATH).instantiate()
	tree.root.add_child(scene)
	if why == "":
		why = await _room(scene, tree)
	scene.free()
	WalkAreaScene.area_id = old_id
	CoopWalkers.forget()
	return why + SaveGame.restore(held)


func _room(scene: WalkAreaScene, tree: SceneTree) -> String:
	var seen: Callable = func(part: String) -> bool: return scene.find_child(part, true, false).visible
	var stages: Array[String] = ["", "asked", "open", "found", "measured", "told"]
	for stage: String in stages:
		var at: int = stages.find(stage)
		_put(GameState, stage, 0b10001 if at == 2 else (0b11111 if at > 2 else 0))
		GameState.side_changed.emit()
		if seen.call("Thread") != (at >= 3) or seen.call("Plate") != (at >= 4):
			return "The thread or the plate is wrong at '%s'." % stage
		# After all five gaps the first strip has moved on to the one that breathes.
		var strips: Array = range(5).map(func(i: int) -> bool: return seen.call("Strip%d" % i))
		var want: Array = [false, false, false, false, false]
		if at >= 2:
			want = [true, false, false, false, true] if at == 2 else [false, true, true, true, true]
		if strips != want:
			return "The strips are wrong at '%s': %s" % [stage, strips]
		scene._on_breathing_gap()
		var page: SideCardUI = _card(scene)
		if (page != null) != (at >= 2):
			return "The gaps' page is wrong at '%s'." % stage
		if page != null:
			page.free()
	var why: String = await _lean(scene, tree)
	if why != "":
		return why
	# The number field takes all six digits, and the answer goes through.
	_put(GameState, "found", HillQuests.ALL_READ | 1 << HillQuests.LUNG)
	var gap: Vector3 = scene.area.cell_to_world(AiringCupboard.CELLS.breathing_gap)
	scene.walker.set_physics_process(false)
	scene.walker.global_position = gap
	await tree.process_frame
	CoopWalkers.enter_area(GameState.local_player_id, AiringCupboard.ID, [gap.x, gap.y, gap.z, 0.0, 0.0])
	scene._on_breathing_gap()
	var card: SideCardUI = _card(scene)
	card._number.text = ""
	for digit: String in "144000":
		card._number.insert_text_at_caret(digit)
	if card._number.text != "144000":
		return "The number field holds only '%s'." % card._number.text
	card._answer()
	await tree.process_frame
	return "" if GameState.side_state[ID].stage == "measured" else "The card's answer was lost: " + card._shell.note.text


## The strip at the gap that breathes keeps the hour once that gap is known; the others hang still, as they
## were read. Reduced effects still show which way.
func _lean(scene: WalkAreaScene, tree: SceneTree) -> String:
	var held: Array = [GameClock.elapsed_days, GameSettings.reduced_effects()]
	var strip: SilkStrip = scene.find_child("Strip%d" % HillQuests.LUNG, true, false)
	var why: String = ""
	if strip.global_basis.x.normalized().dot(Vector3.BACK) < 0.99:
		why = "Out of the wall is not the strip's own way out."
	GameSettings.set_reduced_effects(true)
	for stage: String in ["open", "found", "told"]:
		_put(GameState, stage, 0b11111)
		GameState.side_changed.emit()
		for hour: float in [9.0, 15.0, 22.0]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(12, hour)
			await tree.process_frame
			await tree.process_frame
			var want: float = 0.0 if stage == "open" else SilkStrip.lean(hour)
			if not is_equal_approx(strip._shown, want) or strip._part.rotation.x != 0.0:
				why = "At '%s', %s o'clock, the strip shows %s, not %s." % [stage, hour, strip._shown, want]
			for i: int in HillQuests.GAPS:
				var other: SilkStrip = scene.find_child("Strip%d" % i, true, false)
				if other != strip and other._shown != 0.0:
					why = "At '%s', %s o'clock, the strip of gap %d leans, and nothing blows there." % [stage, hour, i + 1]
	GameSettings.set_reduced_effects(held[1])
	GameClock.elapsed_days = held[0]
	return why
