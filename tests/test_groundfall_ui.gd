extends RefCounted
## Bad Air, Good Ground (slice 416) on the real farm scene: the prompt, E, the Air Card
## played through to the camp, and the pod's solids.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Offers: GDScript = preload("res://tests/test_load_offers.gd")
const READS: Array[String] = ["shelter", "zero", "span", "here", "card"]
const FIT: Array[String] = ["offset", "gain"]


## `before` runs just before the farm scene opens, as a load does.
func _on_the_farm(body: Callable, before: Callable = Callable()) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.groundfall_state = {}
	GameState.quest_state.erase(GroundfallCase.QUEST)
	if before.is_valid():
		before.call()
	var farm: Node = await world._open_farm()
	var problem: String = await body.call(world, farm)
	for screen: Node in world._tree().get_nodes_in_group(GroundfallUI.GROUP):
		screen.free()
	GameState.groundfall_state = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func _call() -> void:
	GameState.quest_state[GroundfallCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.quests_changed.emit()


func _screen(world: ClaimWorld) -> GroundfallUI:
	return world._tree().get_first_node_in_group(GroundfallUI.GROUP) as GroundfallUI


func _live(screen: GroundfallUI) -> Array[String]:
	var live: Array[String] = []
	for key: String in screen._buttons:
		if screen.button_for(key) != null:
			live.append(key)
	live.sort()
	return live


func _sorted(keys: Array) -> Array[String]:
	var out: Array[String] = []
	out.assign(keys)
	out.sort()
	return out


## Presses `key` and says what is wrong with the screen after it, or "".
func _press(world: ClaimWorld, screen: GroundfallUI, key: String, live: Array, sound: String = "") -> String:
	var button: Button = screen.button_for(key)
	if button == null:
		return "'%s' can't be pressed; live: %s" % [key, _live(screen)]
	screen._sound.stream = null
	button.pressed.emit()
	await world._frames(3)
	if _live(screen) != _sorted(live):
		return "After %s these are live: %s, not %s. (%s)" % [key, _live(screen), _sorted(live), screen._message.text]
	if (sound == "" and screen._sound.stream != null) or (sound != "" and screen._sound.stream != GroundfallUI.SOUNDS[sound]):
		return "%s should sound '%s'." % [key, sound]
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "After %s the screen is larger than the window: %s in %s" % [key, screen._panel.size, extent]
	return ""


## The same wrong answer pressed again shows its hint again and costs nothing.
func _again(world: ClaimWorld, screen: GroundfallUI, key: String, live: Array) -> String:
	var hint: String = screen._message.text
	var hour: float = GameClock.elapsed_days
	screen._message.text = ""
	var why: String = await _press(world, screen, key, live, "bad")
	if why == "" and (GameClock.elapsed_days - hour) * GameClock.HOURS_PER_DAY > 0.5:
		why = "'%s' pressed again should not cost another hour." % key
	return why if why != "" or screen._message.text == hint else "'%s' pressed again should give the same hint." % key


func test_e_at_the_hatch_opens_the_card_and_plays_it_through() -> String:
	return await _on_the_farm(_play)


func _play(world: ClaimWorld, farm: Node) -> String:
	await world._stand(GroundfallCase.HATCH_AT)
	if farm.verb_target().has("groundfall") or GroundfallUI.open_for(farm) or farm._groundfall_camp._called.visible:
		return "Nothing stands there before Odalys calls."
	_call()
	await world._frames(3)
	if farm.verb_target().get("verb", "") != GroundfallUI.verb() or not farm.verb_target().has("groundfall"):
		return "The hatch should have a prompt: %s" % farm.verb_target()
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	var screen: GroundfallUI = _screen(world)
	if screen == null or not RoverController.input_blocked:
		return "E should open the hatch and hold the controls."
	if _live(screen) != ["meet"] or screen._said.text == "" or screen._card_page.visible:
		return "First there are four faces and one thing to ask: %s" % [_live(screen)]
	var why: String = await _press(world, screen, "meet", READS, "page")
	if why == "" and GroundfallUI.true_text("shelter") != GroundfallCase.line("ui_unknown"):
		why = "The air's real reading should start unknown."
	var left: Array = READS.duplicate()
	for what: String in ["span", "shelter", "here", "card"]:
		left.erase(what)
		if why == "":
			why = await _press(world, screen, what, left + (FIT if "shelter" not in left else []), "read")
		if why == "" and screen._shown[what].text.is_empty():
			why = "%s should stay on the card." % what
	if why != "":
		return why
	var hour: float = GameClock.elapsed_days
	why = await _press(world, screen, "gain", ["zero"] + FIT, "bad")
	if why == "" and (GameClock.elapsed_days <= hour or screen._message.text == ""):
		why = "A wrong answer should cost time and say why."
	if why == "":
		why = await _again(world, screen, "gain", ["zero"] + FIT)
	if why == "":
		why = await _press(world, screen, "zero", FIT, "read")
	if why == "" and (not screen._bottles.visible or screen.button_for("send") != null):
		why = "Compare both bottles and pick once."
	if why == "":
		why = await _press(world, screen, "gain", GroundfallCase.WHYS, "good")
	if why == "" and (not GroundfallUI.true_text("shelter").contains("3990 ± 200") or not screen._result.visible):
		why = "The card should show the corrected reading: %s" % GroundfallUI.true_text("shelter")
	if why == "":
		why = await _press(world, screen, "battery", GroundfallCase.WHYS, "bad")
	if why == "":
		why = await _again(world, screen, "battery", GroundfallCase.WHYS)
	if why == "":
		why = await _press(world, screen, "pressure", ["sign"], "good")
	if why == "":
		why = await _press(world, screen, "sign", GroundfallCase.PEOPLE, "good")
	if why != "":
		return why
	var camp: GroundfallCamp = farm._groundfall_camp
	if GameState.groundfall_stage != "landed" or not camp._after.visible or camp._before.visible:
		return "Signing should bring the camp down."
	for id: String in GroundfallCase.PEOPLE:
		if not camp._people[id].is_visible_in_tree():
			return "%s should be standing at the camp." % id
		why = await _press(world, screen, id, GroundfallCase.PEOPLE)
		if why == "" and screen._said.text != PlayerText.glue(VoteCase.daily_line(GameState, id, GameClock.get_day_index())):
			why = "%s said something else: %s" % [id, screen._said.text]
		if why != "":
			return why
	await world._stand(GroundfallCase.HATCH_AT + Vector2(0, 12))
	await world._frames(3)
	if is_instance_valid(screen) or RoverController.input_blocked:
		return "Walking off should close the screen and give the controls back."
	await world._stand(GroundfallCase.HATCH_AT)
	for way: String in ["escape", "button", "busy"]:
		if way == "busy":
			GameState.groundfall_state = {}
		GroundfallUI.open_for(farm)
		await world._frames(3)
		screen = _screen(world)
		if screen == null or not RoverController.input_blocked:
			return "The screen should open again (%s)." % way
		if way == "busy":
			screen.button_for("meet").pressed.emit()
		if way == "button":
			screen._close.pressed.emit()
		else:
			world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		if is_instance_valid(screen) or RoverController.input_blocked:
			return "Closing by %s should give the controls back." % way
	return ""


func test_the_camp_shows_what_the_farm_has() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var camp: GroundfallCamp = farm._groundfall_camp
		_call()
		await world._frames(3)
		if not camp._called.visible or not camp._before.visible or camp._after.visible:
			return "After the call: the pod, the cross and the fallen sheets."
		if not camp._people["tamsin"].is_visible_in_tree() or camp._people["ferro"].is_visible_in_tree():
			return "Before the landing only Tamsin looks out."
		var peek: Vector3 = camp._people["tamsin"].position
		var ajar: float = camp._hatch.rotation.y
		var tag: String = camp._label.text
		# As a guest, a late joiner or a load gets it: the whole state at once.
		GameState.groundfall_state = { "step": 9, "reads": READS.duplicate(), "air": 3990, "why": true, "day": 7 }
		GameState.groundfall_changed.emit()
		await world._frames(3)
		if not camp._after.visible or camp._before.visible or camp._people["tamsin"].position == peek or camp._hatch.rotation.y == ajar or camp._label.text == tag:
			return "The landed camp should open the hatch, step Tamsin out and rename the place."
		return ""
	)


## The pod may not land on a parked rover: its solid waits for the rover to leave.
func test_solids_wait_for_a_rover_to_leave() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var tree: SceneTree = world._tree()
		var camp: GroundfallCamp = farm._groundfall_camp
		var pod: StaticBody3D = camp._called.get_node("LaundryPod/Solid")
		var shelter: StaticBody3D = camp._called.get_node("Shelter/Solid")
		var planter: StaticBody3D = camp._after.get_node("GeraldsPlanter/Solid")
		for body: StaticBody3D in [pod, shelter, planter]:
			if body.collision_layer != 0:
				return "Nothing is solid before the pod is there."
		await world._park(farm, GroundfallCamp.POD_AT)
		await tree.physics_frame
		await tree.physics_frame
		_call()
		for i: int in 4:
			await tree.physics_frame
		if pod.collision_layer != 0:
			return "The pod's solid should wait for the rover on its spot."
		if shelter.collision_layer != BigScatter.WORLD_LAYER or planter.collision_layer != 0:
			return "The shelter has room and the planter isn't there yet."
		await world._park(farm, GroundfallCamp.POD_AT + Vector2(30, 20))
		for i: int in 6:
			await tree.physics_frame
		if pod.collision_layer != BigScatter.WORLD_LAYER or not camp._waiting.is_empty():
			return "The pod should be solid once the rover has gone."
		GameState.groundfall_state = { "step": 9, "reads": READS.duplicate(), "air": 3990, "why": true, "day": 7 }
		GameState.groundfall_changed.emit()
		for i: int in 4:
			await tree.physics_frame
		return "" if planter.collision_layer == BigScatter.WORLD_LAYER else "Gerald's planter should be solid at the camp."
	)


## Only a paid wrong answer is remembered: a refused press isn't, and a new reading makes the
## same answer count again.
func test_the_card_forgets_a_wrong_answer_when_a_reading_changes_it() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		await world._stand(GroundfallCase.HATCH_AT)
		_call()
		await world._frames(3)
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		var screen: GroundfallUI = _screen(world)
		if screen == null:
			return "E should open the hatch."
		var why: String = ""
		var left: Array = READS.duplicate()
		for what: String in ["meet", "shelter", "span"]:
			left.erase(what)
			if why == "":
				why = await _press(world, screen, what, left + (FIT if "shelter" not in left and "span" not in left else []), "page" if what == "meet" else "read")
		if why != "":
			return why
		var morning: float = GameClock.elapsed_days
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(morning) + 1.0 - 0.5 / GameClock.HOURS_PER_DAY
		why = await _press(world, screen, "gain", left + FIT)
		if why == "" and (not screen._wrong.is_empty() or screen._message.text != PlayerText.glue(GameState.NO_TIME_TONIGHT)):
			why = "Too late tonight should be free and forgotten: %s" % screen._message.text
		GameClock.morning_waits = false
		GameClock.elapsed_days = morning
		if why == "":
			why = await _press(world, screen, "gain", left + FIT, "bad")
		left.erase("zero")
		if why == "":
			why = await _press(world, screen, "zero", left + FIT, "read")
		if why == "":
			why = await _press(world, screen, "gain", left, "good")
		return why if why != "" or GameState.groundfall_stage == "solved" else "The same pick is right once zero is read."
	)


## An old save, or one made while the pod waited: the quest is called before the scene is there.
func test_a_rover_on_the_spot_is_safe_when_a_called_farm_opens() -> String:
	var at: Vector2 = GroundfallCamp.POD_AT
	var kept: Dictionary = GameState.rover_transforms.duplicate()
	var ground: float = Terrain.height(at, GameState.dug)
	var before: Callable = func() -> void:
		GameState.ensure_player_rover("player_1")
		GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, Vector3(at.x, ground + 0.4, at.y))
		_call()
	var problem: String = await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var tree: SceneTree = world._tree()
		var rover: RoverController = farm.get(&"_rover")
		var pod: StaticBody3D = farm._groundfall_camp._called.get_node("LaundryPod/Solid")
		var shelter: StaticBody3D = farm._groundfall_camp._called.get_node("Shelter/Solid")
		for i: int in 60:
			await tree.physics_frame
		var now := Vector2(rover.global_position.x, rover.global_position.z)
		if now.distance_to(at) > 0.2 or rover.global_position.y < ground or not rover.is_on_floor():
			return "The rover should stay where it was parked, not go to %s (ground %s)." % [rover.global_position, ground]
		if pod.collision_layer != 0 or shelter.collision_layer != BigScatter.WORLD_LAYER:
			return "Only the pod should wait for the rover."
		await world._park(farm, at + Vector2(30, 20))
		for i: int in 6:
			await tree.physics_frame
		return "" if pod.collision_layer == BigScatter.WORLD_LAYER else "The pod should be solid once the rover has gone."
	, before)
	GameState.rover_transforms = kept
	return problem


## A side-quest offer makes a phone's words and keys bigger, only while it shows.
func test_an_offer_fits_and_leaves_normal_sizes_behind() -> String:
	var before := func() -> void:
		GameState.side_state = SideCase.clean()
		Offers._before_gerald(GameState)
		GameState.side_quests()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for job: Array in [["posy", GeraldQuest.ID], ["ferro", SorryBoltQuest.ID], ["ferro", TankQuest.ID]]:
			var why: String = await _on_the_farm(_offered.bind(size, job[0], job[1]), before)
			if why != "":
				return "%s %s: %s" % [size, job[0], why]
	return ""


func _offered(world: ClaimWorld, farm: Node, size: Vector2i, who: String, quest: String) -> String:
	var root: Window = world._tree().root
	var window: Array = [root.size, root.content_scale_size]
	root.size = size
	root.content_scale_size = GameSettings.units_for(size)
	var why: String = await _offer_page(world, farm, who, quest)
	root.size = window[0]
	root.content_scale_size = window[1]
	return why


func _offer_page(world: ClaimWorld, farm: Node, who: String, quest: String) -> String:
	await world._stand(GroundfallCamp.stand_at(who))
	GroundfallUI.open_for(farm)
	await world._frames(4)
	var screen: GroundfallUI = _screen(world)
	if screen == null or screen.button_for(quest) == null:
		return "No offer on the page."
	var why: String = await _fits(world, screen)
	if why != "":
		return why
	if screen._close.get_theme_font_size(&"font_size") < GroundfallUI.BODY:
		return "Close got smaller while the offer showed."
	var first: Button = screen._buttons[GroundfallCase.PEOPLE[0]]
	if world._tree().root.size.x == 844 \
			and (first.get_theme_font_size(&"font_size") <= GroundfallUI.SMALL or first.custom_minimum_size.y <= 50.0 \
			or screen._close.custom_minimum_size.y <= 52.0):
		return "A phone's offer should have bigger words and keys."
	if quest != GeraldQuest.ID:
		return ""  # Ferro's line stays for the whole quest, so only Posy's offer goes away.
	if not GameState.side_step(quest, "talk").ok:
		return "Could not take the offer."
	await world._frames(4)
	if screen.button_for(quest) != null:
		return "The offer stayed after it was taken."
	for id: String in GroundfallCase.PEOPLE:
		var key: Button = screen._buttons[id]
		if key.custom_minimum_size.y != 50.0 or key.get_theme_font_size(&"font_size") != GroundfallUI.SMALL:
			return "%s kept the big size: %s" % [id, key.custom_minimum_size]
	var wide: float = minf(screen.get_viewport().get_visible_rect().size.x, 1144.0) - 24.0
	if screen._close.custom_minimum_size.y != 52.0 or screen._close.get_theme_font_size(&"font_size") != GroundfallUI.BODY \
			or screen._said.get_theme_font_size(&"font_size") != GroundfallUI.BODY or screen._panel.custom_minimum_size.x != wide:
		return "Close, the words or the card kept the offer's size."
	return await _fits(world, screen)


## The card and every button are on the screen, and no two buttons share a spot.
func _fits(world: ClaimWorld, screen: GroundfallUI) -> String:
	var all: Rect2 = screen.get_viewport().get_visible_rect().grow(0.5)
	if not all.encloses(screen._panel.get_global_rect()):
		return "The card is off the screen: %s" % screen._panel.get_global_rect()
	var keys: Array = screen._stops.filter(func(stop: Control) -> bool: return stop is Button)
	for key: Button in keys:
		var inside: bool = screen._scroll.is_ancestor_of(key)
		if inside:
			screen._scroll.ensure_control_visible(key)
			await world._frames(2)
		var rect: Rect2 = key.get_global_rect()
		if not all.encloses(rect) or (inside and not screen._scroll.get_global_rect().grow(0.5).encloses(rect)):
			return "'%s' is out of view: %s" % [key.text, rect]
		for other: Button in keys:
			var theirs: Rect2 = other.get_global_rect()
			if screen._scroll.is_ancestor_of(other):
				theirs = theirs.intersection(screen._scroll.get_global_rect())
			if other != key and rect.intersects(theirs):
				return "'%s' overlaps '%s'." % [key.text, other.text]
	return ""
