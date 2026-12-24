extends RefCounted
## The camp table and its yard (slice 418) on the real farm scene: the prompt, E, the two
## presses, the night, both endings' camps, and the ring going over.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const Rules: GDScript = preload("res://tests/test_vote_case.gd")
const BODY_R: float = 0.45  # [PLACEHOLDER] a walker's half width, with room to spare.
const VOICES: Array = ["quade", "dov"]


func _on_the_farm(body: Callable, state: Dictionary = Rules.LANDED) -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	Rules.at(Rules.DAY)
	GameClock.morning_waits = false
	GameState.groundfall_state = state.duplicate(true)
	GameState.quest_state[VoteCase.QUEST] = Rules.entry()
	var farm: Node = await world._open_farm()
	var problem: String = await body.call(world, farm)
	for screen: Node in world._tree().get_nodes_in_group(VoteUI.GROUP):
		screen.free()
	GameState.groundfall_state = {}
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func _card(more: Dictionary) -> Dictionary:
	return Rules.LANDED.merged({ "vote": { "step": 3, "quade": true, "dov": true, "choice": "", "who": "", "day": -1, "met": -1 }.merged(more, true) })


func _settled(choice: String) -> Dictionary:
	return _card({ "choice": choice, "who": "player_1", "day": Rules.DAY - 1, "met": Rules.DAY })


func _open(world: ClaimWorld) -> VoteUI:
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	return world._tree().get_first_node_in_group(VoteUI.GROUP) as VoteUI


func _live(screen: VoteUI) -> Array:
	var out: Array = screen._buttons.keys().filter(func(key: String) -> bool: return screen.button_for(key) != null)
	out.sort()
	return out


func _words(screen: VoteUI) -> String:
	var out: PackedStringArray = []
	for kind: String in ["Label", "Button"]:
		for part: Control in screen.find_children("*", kind, true, false):
			if part.is_visible_in_tree():
				out.append(part.get("text"))
	return "\n".join(out)


## What is wrong with the screen as it is, or "".
func _wrong(screen: VoteUI, live: Array, has: String) -> String:
	var want: Array = live.duplicate()
	want.sort()
	if _live(screen) != want:
		return "Live: %s, not %s. (%s)" % [_live(screen), want, screen._message.text]
	var extent: Vector2 = screen.get_viewport().get_visible_rect().size
	if screen._panel.size.x > extent.x or screen._panel.size.y > extent.y:
		return "The screen is larger than the window: %s in %s" % [screen._panel.size, extent]
	var words: String = _words(screen)
	if words.contains("%s") or words.contains("[PLACEHOLDER]"):
		return "A line isn't filled in: " + words
	return "" if words.contains(PlayerText.glue(has)) else "'%s' should be on show: %s" % [has, words]


func _press(world: ClaimWorld, screen: VoteUI, key: String) -> void:
	screen.button_for(key).pressed.emit()
	await world._frames(3)


func test_the_vote_plays_through_on_the_screen() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var camp: GroundfallCamp = farm._groundfall_camp
		await world._stand(VoteCase.TABLE_AT + Vector2(1.2, 1.2))
		await world._frames(3)
		if not camp._table.visible or world._verb(farm) != VoteCase.line("verb_called"):
			return "The table is there and asks: %s" % farm.verb_target()
		var screen: VoteUI = await _open(world)
		if screen == null or not RoverController.input_blocked:
			return "E should open the camp table."
		var why: String = _wrong(screen, VOICES, "aren’t overruling anybody")
		if why == "" and not _words(screen).contains("170"):
			why = "It says how many can stay."
		for who: String in VOICES:
			if why == "":
				await _press(world, screen, who)
				why = _wrong(screen, VOICES if who == "quade" else VOICES + ["stay", "down"], VoteCase.line("ui_again_" + who))
		if why != "":
			return why
		await _press(world, screen, "stay")
		if VoteCase.state_of(GameState).choice != "" or screen._buttons["stay"].text != VoteCase.line("ui_sure"):
			return "One press only asks if you're sure."
		await _press(world, screen, "down")
		if VoteCase.state_of(GameState).choice != "" or screen._buttons["stay"].text == VoteCase.line("ui_sure"):
			return "Pressing the other one starts over."
		await _press(world, screen, "down")
		if VoteCase.state_of(GameState).choice != "down":
			return "The second press says it."
		why = _wrong(screen, VOICES + ["stay"], VoteCase.line("picked_down"))
		if why != "":
			return why
		for i: int in 2:
			await _press(world, screen, "stay")
		if VoteCase.state_of(GameState).choice != "stay":
			return "The pick changes the same day."
		GameState.groundfall_state.vote.merge({ "step": 9, "who": "player_2" }, true)  # A friend's turn.
		GameState.groundfall_changed.emit()
		why = _wrong(screen, VOICES + ["down"], CoopUI.player_name("player_2"))
		if why != "" or camp._huts[0].visible:
			return "It names the friend, and no hut is up yet: " + why
		await _press(world, screen, "down")  # Armed, then the night falls on it.
		Rules.at(Rules.DAY + 1)
		GameClock.day_started.emit(Rules.DAY + 1)
		await world._frames(3)
		why = _wrong(screen, ["meet"], "Three huts went up")
		if why != "" or VoteUI.verb() != VoteCase.line("verb_meet"):
			return "In the morning there is a shuttle to meet: " + why
		if not camp._huts[2].visible or camp._huts[3].visible or camp._stay.visible:
			return "Three huts stand, and the rest waits for the shuttle."
		await _press(world, screen, "meet")
		why = _wrong(screen, [], VoteCase.daily_line(GameState, "quade", Rules.DAY + 1))
		if why == "" and (GameState.vote_choice != "stay" or not camp._stay.visible or camp._down.visible):
			why = "The ring stays up, and the camp shows it."
		return why
	)


func test_a_pad_reaches_every_button() -> String:
	for state: Dictionary in [Rules.LANDED, _card({}), _card({ "choice": "stay", "who": "player_1", "day": Rules.DAY }), _card({ "choice": "down", "who": "player_1", "day": Rules.DAY - 1 }), _settled("down")]:
		var why: String = await _on_the_farm(func(world: ClaimWorld, _farm: Node) -> String:
			await world._stand(VoteCase.TABLE_AT + Vector2(1.2, 1.2))
			await world._frames(3)
			var screen: VoteUI = await _open(world)
			if screen == null:
				return "The screen should open."
			var viewport: Viewport = world._tree().root
			for step: int in [1, -1]:
				var met: Dictionary = {}
				for i: int in screen._stops.size():
					var tap := InputEventJoypadButton.new()
					tap.button_index = JOY_BUTTON_DPAD_DOWN if step == 1 else JOY_BUTTON_DPAD_UP
					tap.pressed = true
					viewport.push_input(tap)
					met[viewport.gui_get_focus_owner()] = true
				if met.size() != _live(screen).size() + 1 or not met.has(screen._close):
					return "The pad reached %d of %d at '%s'." % [met.size(), _live(screen).size() + 1, VoteUI.page()]
			if VoteUI.page() == "called":
				screen.button_for("quade").grab_focus()
				var press := InputEventJoypadButton.new()
				press.button_index = JOY_BUTTON_A
				press.pressed = true
				viewport.push_input(press)
				await world._frames(3)
				if not VoteCase.state_of(GameState).get("quade", false):
					return "A should press the button."
			var back := InputEventJoypadButton.new()
			back.button_index = JOY_BUTTON_B
			back.pressed = true
			viewport.push_input(back)
			await world._frames(3)
			return "" if not is_instance_valid(screen) and not RoverController.input_blocked else "B should close it."
		, state)
		if why != "":
			return why
	return ""


func test_walking_off_or_loading_closes_the_screen() -> String:
	return await _on_the_farm(func(world: ClaimWorld, _farm: Node) -> String:
		for way: String in ["walk", "load"]:
			await world._stand(VoteCase.TABLE_AT + Vector2(1.2, 1.2))
			await world._frames(3)
			var screen: VoteUI = await _open(world)
			if screen == null:
				return "The screen should open (%s)." % way
			if way == "walk":
				await world._stand(VoteCase.TABLE_AT + Vector2(15, 10))
			else:
				GameState.groundfall_state = {}
				GameState.groundfall_changed.emit()
			await world._frames(3)
			if is_instance_valid(screen) or RoverController.input_blocked:
				return "Closing by %s should give the controls back." % way
		return ""
	)


# --- The yard -----------------------------------------------------------------

## A farm opened on a settled vote, as after a load: the ending's camp, and its solids on.
func test_each_ending_has_its_camp_after_a_reload() -> String:
	for choice: String in VoteCase.CHOICES:
		var why: String = await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
			for i: int in 20:
				await world._tree().physics_frame
			var camp: GroundfallCamp = farm._groundfall_camp
			var huts: int = camp._huts.filter(func(hut: Node3D) -> bool: return hut.visible).size()
			var solid: int = camp._solids.keys().filter(func(body: StaticBody3D) -> bool: return body.collision_layer != 0).size()
			if huts != VoteCase.HUTS[choice] or solid != 5 + huts + (2 if choice == "down" else 0):
				return "%s: %d huts, %d solids." % [choice, huts, solid]
			if camp._stay.visible != (choice == "stay") or camp._down.visible != (choice == "down") or camp._people["quade"].is_visible_in_tree() != (choice == "down"):
				return "%s has its own yard." % choice
			if QuestEngine.keepsakes_of(GameState, "player_1").count(VoteCase.KEEPSAKES[choice]) != 1:
				return "%s has its keepsake on the shelf." % choice
			return ""
		, _settled(choice))
		if why != "":
			return why
	return ""


## Everything drawn in the yard: [node, where, half diagonal].
func _things(camp: GroundfallCamp, down: bool) -> Array:
	var out: Array = []
	for body: StaticBody3D in camp._solids:
		var group: Node3D = camp._solids[body]
		if group == camp._stay or (group == camp._down and not down) or (group in camp._huts and camp._huts.find(group) >= (5 if down else 3)):
			continue
		var piece: Node3D = body.get_parent()
		out.append([piece, ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size])
	return out


func _hits(thing: Array, at: Vector2, grow: float) -> bool:
	var piece: Node3D = thing[0]
	var local: Vector2 = Vector2(at.x - piece.position.x, at.y - piece.position.z).rotated(piece.rotation.y)
	return absf(local.x) < thing[1].x * 0.5 + grow and absf(local.y) < thing[1].z * 0.5 + grow


func test_huts_and_people_can_be_walked_to_and_stand_clear() -> String:
	var camp: GroundfallCamp = GroundfallCamp.build()
	var problem: String = ""
	for down: bool in [false, true]:
		var things: Array = _things(camp, down)
		if things.size() != (12 if down else 8):
			problem = "%d solids stand with down=%s." % [things.size(), down]
		# A walk from outside on a 0.25 m grid, over both sites and 3 m round them.
		var area: Rect2 = GroundfallCamp.footprint().merge(GroundfallCamp.YARD).grow(3.0)
		var seen: Dictionary[Vector2i, bool] = { Vector2i.ZERO: true }
		var next: Array[Vector2i] = [Vector2i.ZERO]
		while not next.is_empty():
			var cell: Vector2i = next.pop_back()
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var there: Vector2i = cell + way
				var spot: Vector2 = area.position + Vector2(there) * 0.25
				if not seen.has(there) and area.has_point(spot) and not things.any(func(thing: Array) -> bool: return _hits(thing, spot, BODY_R)):
					seen[there] = true
					next.append(there)
		var near: Callable = func(at: Vector2, reach: float) -> bool:
			return seen.keys().any(func(cell: Vector2i) -> bool: return (area.position + Vector2(cell) * 0.25).distance_to(at) <= reach)
		var goals: Dictionary = { "the table": [VoteCase.TABLE_AT, VoteCase.num("REACH_M") - 0.5], "the radio": [RingCase.RADIO_AT, 1.0] }
		for i: int in 5 if down else 3:
			var front: Vector2 = Vector2(0, -GroundfallCamp.HUT_SIZE.z * 0.5 - 0.7).rotated(-ClaimPatch.yaw_for(GroundfallCamp.FACE_VIEW_DEG))
			goals["hut %d's door" % (i + 1)] = [GroundfallCamp.HUTS_AT[i] + front, 0.3]
		for id: String in GroundfallCase.PEOPLE + (["quade"] if down else []):
			var stand: Vector2 = GroundfallCamp.stand_at(id)
			goals[id] = [stand, 1.0]
			if things.any(func(thing: Array) -> bool: return _hits(thing, stand, 0.3)):
				problem = "%s stands inside something." % id
		for label: String in goals:
			if not near.call(goals[label][0], goals[label][1]):
				problem = "Nobody can walk to %s with down=%s." % [label, down]
		for i: int in things.size():
			for j: int in i:
				var corner: Vector3 = things[i][1] * 0.5
				for side: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2.ZERO]:
					var piece: Node3D = things[i][0]
					var at: Vector2 = Vector2(piece.position.x, piece.position.z) + (Vector2(corner.x, corner.z) * side).rotated(-piece.rotation.y)
					if _hits(things[j], at, 0.0):
						problem = "%s stands in %s." % [piece.name, things[j][0].name]
	camp.free()
	return problem


# --- The ring at night ----------------------------------------------------------

func _night(hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(Rules.DAY, hour)


func test_the_ring_crosses_the_view_and_reduced_effects_stop_it() -> String:
	var held: bool = GameSettings.reduced_effects()
	var problem: String = await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var camp: GroundfallCamp = farm._groundfall_camp
		var light := camp.get_node("RingLight") as RingLight
		var camera: Camera3D = light.get_viewport().get_camera_3d()
		var spots: Array[Vector2] = []
		for calm: bool in [false, true]:
			GameSettings.set_reduced_effects(calm)
			for hour: float in [20.2, 20.75, 21.3]:
				_night(hour)
				light._process(0.0)
				if not light.visible or not camera.is_position_in_frustum(light.global_position):
					return "At %s the ring should be in view: %s, %s of %s." % [hour, light.visible, camera.unproject_position(light.global_position), camera.get_viewport().get_visible_rect().size]
				spots.append(camera.unproject_position(light.global_position))
			if light._halo.visible == calm:
				return "Reduced effects drop the glow."
		if not (spots[0].x < spots[1].x and spots[1].x < spots[2].x) or spots[1].y > camera.get_viewport().get_visible_rect().size.y * 0.25:
			return "It crosses the top of the view: %s" % [spots]
		if not spots[3].is_equal_approx(spots[4]) or not spots[4].is_equal_approx(spots[5]):
			return "With reduced effects it stands still: %s" % [spots]
		camp._look_left_s = 0.0
		camp._process(0.01)
		if camp._radio_label.text != VoteCase.line("radio_pass"):
			return "The radio says so."
		_night(12.0)
		light._process(0.0)
		if light.visible:
			return "Not at noon."
		_night(20.75)
		GameState.player_places["player_1"] = [ZonePresence.FARM, 1]
		light._process(0.0)
		GameState.player_places.erase("player_1")
		if light.visible:
			return "Not underground."
		GameState.groundfall_state = _settled("down")
		light._process(0.0)
		return "" if not light.visible else "Nothing goes over once everyone is down."
	, _settled("stay"))
	GameSettings.set_reduced_effects(held)
	return problem


## On a guest's screen GameClock.day_started never comes: the host's clock alone has to put
## the huts up and move the open table on.
func test_the_night_shows_on_a_guests_farm() -> String:
	return await _on_the_farm(func(world: ClaimWorld, farm: Node) -> String:
		var camp: GroundfallCamp = farm._groundfall_camp
		await world._stand(VoteCase.TABLE_AT + Vector2(1.2, 1.2))
		await world._frames(3)
		var screen: VoteUI = await _open(world)
		if screen == null or camp._huts[0].visible:
			return "The table opens and there are no huts yet."
		var started: Array[int] = [0]
		var count: Callable = func(_day: int) -> void: started[0] += 1
		GameClock.day_started.connect(count)
		var clock: Dictionary = FarmSync.clock()
		clock["elapsed_days"] = GameClock.elapsed_at_hour(Rules.DAY + 1, 7.0)
		FarmCommands.guest = true
		var why: String = FarmSync.follow_clock(clock)
		await world._frames(3)
		var up: int = camp._huts.filter(func(hut: Node3D) -> bool: return hut.visible).size()
		var live: Array = _live(screen) if is_instance_valid(screen) else ["closed"]
		FarmCommands.guest = false
		GameClock.day_started.disconnect(count)
		if why != "" or started[0] != 0 or up != 5 or live != ["meet"]:
			return "A guest should wake to five huts and a shuttle: '%s', %d, %d, %s" % [why, started[0], up, live]
		return ""
	, _card({ "choice": "down", "who": "player_2", "day": Rules.DAY }))
