extends RefCounted
## Slice 443: the first hour. The tractor errand is played on the real farm, walked by the real
## walker along the dots the player sees, and every screen line on the way is read.

const PATH: String = "user://test_first_hour.save"
const HOST: String = "player_1"
const GUEST: String = "player_2"
const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const PIN_PATH: String = "user://test_first_hour_pin.cfg"
const SETTINGS_PATH: String = "user://test_first_hour_settings.cfg"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _entry(steps_done: Array = []) -> Dictionary:
	return {"accepted": 1, "steps_done": steps_done, "base": {}, "shown": {}, "players": [], "done": -1}


func _table() -> Dictionary:
	return DataManager.get_raw(QuestGuide.TABLE)


## Runs `body` with this file's own pin and settings files and nothing open or pinned.
func _apart(body: Callable) -> String:
	var held: Dictionary = {
		"pin": QuestPin.path, "settings": GameSettings.path, "farm": GameState.quest_state, "own": GameState.player_quest_state,
		"job": GameState.tractor_job, "local": GameState.local_player_id, "days": GameClock.elapsed_days, "rounds": GameState.npc_rounds,
		"table": _table(), "out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true),
	}
	for file: String in [PIN_PATH, SETTINGS_PATH]:
		DirAccess.remove_absolute(file)
	QuestPin.path = PIN_PATH
	QuestPin.reset()
	GameSettings.path = SETTINGS_PATH
	GameSettings.reset()
	GameState.quest_state = {}
	GameState.player_quest_state = {}
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.local_player_id = HOST
	GameState.npc_rounds = {}
	var out: Variant = await body.call()
	for file: String in [PIN_PATH, SETTINGS_PATH]:
		DirAccess.remove_absolute(file)
	QuestPin.path = held["pin"]
	GameSettings.path = held["settings"]
	GameSettings.reset()
	GameState.quest_state = held["farm"]
	GameState.player_quest_state = held["own"]
	GameState.tractor_job = held["job"]
	GameState.local_player_id = held["local"]
	GameState.npc_rounds = held["rounds"]
	GameClock.elapsed_days = held["days"]
	CoopWalkers.out = held["out"]
	CoopWalkers.riding = held["riding"]
	DataManager._raw[QuestGuide.TABLE] = held["table"]
	QuestPin.reset()
	return out if out is String else "The test stopped early or did not return a String."


## Runs `body` on the farm scene with its guide, the host on foot at (0, 40) on day 1 at 11:00.
func _on_farm(body: Callable) -> String:
	return await _apart(func() -> Variant:
		var held: Dictionary = SaveGame.snapshot()
		var before: Dictionary = {"guest": FarmCommands.guest, "paused": GameClock.paused, "in_area": CoopWalkers.in_area.duplicate(true)}
		FarmCommands.guest = false
		GameClock.paused = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11.0)
		GameState.ensure_player_rover(HOST)
		CoopWalkers.out.clear()
		CoopWalkers.riding.clear()
		CoopWalkers.in_area.clear()
		_stand(Vector2(0.0, 40.0))
		var farm: Node = FarmScene.instantiate()
		_tree().root.add_child(farm)
		await _tree().physics_frame
		await _settle()
		var guide: QuestGuide = farm.find_child("QuestGuide", true, false) as QuestGuide
		var out: Variant = "The farm has no guide." if guide == null else await body.call(farm, guide)
		farm.get_parent().remove_child(farm)
		farm.free()
		SaveGame.restore(held)
		FarmCommands.guest = before["guest"]
		GameClock.paused = before["paused"]
		CoopWalkers.in_area = before["in_area"]
		Clickable.hovered = null
		return out)


func _stand(at: Vector2) -> void:
	CoopWalkers.out[HOST] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]


func _settle() -> void:
	await _tree().physics_frame
	await _tree().physics_frame
	await _frames()


func _text(guide: QuestGuide) -> String:
	return (guide.get(&"_label") as Label).text


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _open() -> Node:
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	await _settle()
	await _look(farm)
	return farm


func _shut(farm: Node) -> void:
	farm.get_parent().remove_child(farm)
	farm.free()
	Clickable.hovered = null


## Lets the farm take its twice-a-second look at the dots now.
func _look(farm: Node) -> void:
	farm.set(&"_tractor_look_left", 0.0)
	await _frames(3)


## Runs `body` on a farm just started from the title.
func _new_game(body: Callable) -> String:
	return await _apart(func() -> Variant:
		var held: Dictionary = SaveGame.snapshot()
		var before: Array = [FarmCommands.guest, GameClock.paused, SaveGame.farm_open]
		FarmCommands.guest = false
		CoopWalkers.forget()
		_clean()
		var out: Variant = SaveGame.start_new(PATH)
		SaveGame.farm_open = false
		GameClock.paused = true
		if out == "":
			out = await body.call()
		_clean()
		SaveGame.restore(held)
		CoopWalkers.forget()
		FarmCommands.guest = before[0]
		GameClock.paused = before[1]
		SaveGame.farm_open = before[2]
		return out)


func _walker(farm: Node) -> Walker:
	return (farm.get(&"_walkers") as FarmWalkers).get(&"_own") as Walker


func _me(farm: Node) -> Vector2:
	return (farm.get(&"_walkers") as FarmWalkers).own_at()


func _hint(farm: Node) -> String:
	return (farm.get(&"_hover_hint") as Label).text


func _arrow(farm: Node) -> String:
	var guide: QuestGuide = farm.find_child("QuestGuide", true, false)
	return _text(guide) if guide.visible else ""


## Walks the real walker along `way` as the keys would, telling the farm each tick. "" or why not.
func _follow(farm: Node, way: Array[Vector2], done: Callable) -> String:
	var walker: Walker = _walker(farm)
	walker.set_physics_process(false)
	for corner: Vector2 in way.slice(1):
		var left: int = 900
		while Vector2(walker.position.x, walker.position.z).distance_to(corner) > 0.3 and not done.call():
			await _tree().physics_frame
			for tick: int in 6:
				var to: Vector2 = corner - Vector2(walker.position.x, walker.position.z)
				walker.walk(Vector3(to.x, 0.0, to.y).normalized(), 1.0 / 60.0)
				CoopWalkers.moved(walker.global_position, 0.0, walker.model.speed_mps)
				left -= 1
			if left <= 0:
				walker.set_physics_process(true)
				return "Something stops the walker at %s on the way to %s." % [walker.position, corner]
	walker.set_physics_process(true)
	await _look(farm)
	return ""


## Saves, loads and opens the farm again. The same farm when `saves` is false.
func _again(farm: Node, saves: bool) -> Node:
	if not saves:
		return farm
	var step: int = GameState.tractor_job
	_shut(farm)
	var problem: String = SaveGame.write(PATH)
	if problem == "":
		problem = SaveGame.read(PATH)
	SaveGame.farm_open = false
	GameClock.paused = true
	if problem != "" or GameState.tractor_job != step:
		push_error("Save and load at step %d: '%s', now %d" % [step, problem, GameState.tractor_job])
	return await _open()


## The whole errand, saying what is wrong at the first wrong moment.
func _play(runs: bool, saves: bool) -> String:
	var farm: Node = await _open()
	var out: String = await _play_on([farm], runs, saves)
	Input.action_release(&"walk_run")
	return out


func _play_on(held: Array, runs: bool, saves: bool) -> String:
	var out: String = await _errand(held, runs, saves)
	_shut(held[0])
	return out


func _errand(held: Array, runs: bool, saves: bool) -> String:
	var farm: Node = held[0]
	var pad: Vector2 = GameState.tractor_errand_at()
	if GameState.tractor_job != GameState.TRACTOR_JOB_WALK or _hint(farm) != "Use W, A, S and D to walk to the field cal pad  ·  " + GameState.TRACTOR_LOCK_TEXT and _hint(farm) != "Use W, A, S and D to walk to the field cal pad":
		return "The first line reads '%s'." % _hint(farm)
	if not _arrow(farm).begins_with("Field cal pad  "):
		return "The first arrow reads '%s'." % _arrow(farm)
	if runs:
		Input.action_press(&"walk_run")
	var way: Array[Vector2] = farm.get(&"_tractor_way")
	var problem: String = await _follow(farm, way, func() -> bool: return GameState.tractor_job != GameState.TRACTOR_JOB_WALK)
	if problem != "" or GameState.tractor_job != GameState.TRACTOR_JOB_RUN:
		return "Walking the dots: '%s', step %d." % [problem, GameState.tractor_job]
	if not _hint(farm).contains("to run to the field cal pad"):
		return "On the way the line reads '%s'." % _hint(farm)
	farm = await _again(farm, saves)
	held[0] = farm
	way = farm.get(&"_tractor_way")
	problem = await _follow(farm, way, func() -> bool: return GameState.tractor_job != GameState.TRACTOR_JOB_RUN)
	if problem != "" or GameState.tractor_job != GameState.TRACTOR_JOB_PICK_UP:
		return "Arriving at the pad: '%s', step %d." % [problem, GameState.tractor_job]
	if _hint(farm).contains("run") or _arrow(farm) != "":
		return "Standing on the pad: line '%s', arrow '%s'." % [_hint(farm), _arrow(farm)]
	farm = await _again(farm, saves)
	held[0] = farm
	# A load stands the player by the tractor: the dots and the arrow must lead out again.
	if _me(farm).distance_to(pad) > GameState.TRACTOR_REACH_M:
		if (farm.get(&"_tractor_way") as Array).is_empty() or not _arrow(farm).begins_with("Field cal pad") or not _hint(farm).begins_with("Go back to the field cal pad"):
			return "Loaded away from the pad: arrow '%s', line '%s'." % [_arrow(farm), _hint(farm)]
		way = farm.get(&"_tractor_way")
		problem = await _follow(farm, way, func() -> bool: return _me(farm).distance_to(pad) < GameState.TRACTOR_REACH_M - 0.5)
		if problem != "":
			return problem
	if farm.call(&"verb_target").get("verb", "") != "Pick up the drive coupling":
		return "On the pad E would do '%s'." % [farm.call(&"verb_target")]
	await farm.call(&"_tractor_interact")
	if GameState.tractor_job != GameState.TRACTOR_JOB_INVENTORY:
		return "E on the pad left step %d." % GameState.tractor_job
	farm = await _again(farm, saves)
	held[0] = farm
	await _frames(3)
	var asked: Dictionary = farm.call(&"verb_target")
	# The dome door is a real target by the tractor now; it is never the tool roll's key.
	if (farm.get(&"_verb_prompt") as VerbPrompt).visible and asked.get("verb", "") != "Fit the drive coupling" and not asked.get("dome_door", false):
		return "With the tool roll to open, another key is asked for: %s" % [farm.call(&"verb_target")]
	var roll: ToolRollUI = farm.find_children("*", "ToolRollUI", true, false)[0]
	roll.open()
	await _frames()
	var tab: StringName = roll.get(&"_tab")
	roll.close()
	await _frames(3)
	if tab != ToolRollUI.TAB_SUPPLIES or GameState.tractor_job != GameState.TRACTOR_JOB_FIT:
		return "The tool roll opened on %s, step %d." % [tab, GameState.tractor_job]
	farm = await _again(farm, saves)
	held[0] = farm
	var rover_at: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
	if not farm.get(&"_walkers").rover_in_reach():
		if _hint(farm) != "Take the drive coupling back to the tractor" or not _arrow(farm).begins_with("Your tractor  "):
			return "Carrying the part: line '%s', arrow '%s'." % [_hint(farm), _arrow(farm)]
		var home: Array[Vector2] = ErrandPath.find(farm.call(&"_walking_space"), _me(farm), Vector2(rover_at.x, rover_at.z))
		problem = await _follow(farm, home, func() -> bool: return farm.get(&"_walkers").rover_in_reach())
		if problem != "":
			return problem
	if farm.call(&"verb_target").get("verb", "") != "Fit the drive coupling":
		return "At the tractor E would do '%s'." % [farm.call(&"verb_target")]
	await farm.call(&"_tractor_interact")
	if GameState.tractor_job != GameState.TRACTOR_JOB_BOARD:
		return "E at the tractor left step %d." % GameState.tractor_job
	farm = await _again(farm, saves)
	held[0] = farm
	problem = str(await FarmCommands.request(&"get_into_rover"))
	await _frames(3)
	if GameState.tractor_job != GameState.TRACTOR_JOB_DONE or CoopWalkers.on_foot():
		return "Getting in: '%s', step %d." % [problem, GameState.tractor_job]
	if not _hint(farm).contains("to till"):
		return "In the seat the line reads '%s'." % _hint(farm)
	return ""


func test_the_errand_walked_only() -> String:
	return await _new_game(func() -> String: return await _play(false, false))


func test_the_errand_run_only() -> String:
	return await _new_game(func() -> String: return await _play(true, false))


func test_the_errand_with_a_save_and_load_at_every_step() -> String:
	return await _new_game(func() -> String: return await _play(false, true))


func test_the_dots_start_at_the_player_and_take_the_short_way() -> String:
	return await _new_game(func() -> String:
		var farm: Node = await _open()
		var way: Array[Vector2] = farm.get(&"_tractor_way")
		var dots: Array[Node] = (farm.get(&"_tractor_markers") as Node3D).get_children()
		var me: Vector2 = _me(farm)
		var long_m: float = 0.0
		for i: int in range(way.size() - 1):
			long_m += way[i].distance_to(way[i + 1])
		var straight: float = me.distance_to(GameState.tractor_errand_at())
		var nearest: float = INF
		for dot: Node3D in dots:
			nearest = minf(nearest, me.distance_to(Vector2(dot.position.x, dot.position.z)))
		var space: PhysicsDirectSpaceState3D = farm.call(&"_walking_space")
		var out: String = ""
		if nearest > 3.0:
			out = "The first dot is %.1f m from the player." % nearest
		elif long_m > straight * 1.4:
			out = "The dots go %.1f m to a place %.1f m away." % [long_m, straight]
		else:
			for i: int in range(way.size() - 1):
				if not ErrandPath.is_clear(space, way[i], way[i + 1]):
					out = "Something stands in the way between %s and %s." % [way[i], way[i + 1]]
		_shut(farm)
		return out)


func test_the_way_goes_round_what_stands_in_it() -> String:
	return await _on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		var wall := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		(box.shape as BoxShape3D).size = Vector3(6.0, 6.0, 1.0)
		wall.add_child(box)
		farm.get_node("WorldView/WorldViewport/World").add_child(wall)
		var from := Vector2(0.0, 40.0)
		var to := Vector2(0.0, 48.0)
		var space: PhysicsDirectSpaceState3D = farm.call(&"_walking_space")
		wall.global_position = Vector3(0.0, Terrain.height(Vector2(0.0, 44.0), GameState.dug), 44.0)
		await _settle()
		if ErrandPath.is_clear(space, from, to):
			return "The wall is not seen."
		var way: Array[Vector2] = ErrandPath.find(space, from, to)
		if way.size() < 3 or way[0] != from or way.back() != to:
			return "No way round the wall: %s" % [way]
		for i: int in range(way.size() - 1):
			if not ErrandPath.is_clear(space, way[i], way[i + 1]):
				return "The way goes through something: %s" % [way]
		return "")


## From all sides, with stone walls players built across the way: every start gets a way that can
## be walked, never through a wall.
func test_the_way_goes_round_players_walls_from_every_side() -> String:
	return await _on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		var to: Vector2 = GameState.tractor_errand_at()
		var middle := Vector2i((to / Terrain.CELL_M).floor())
		for step: int in range(-3, 4):
			for cell: Vector2i in [middle + Vector2i(step, -3), middle + Vector2i(step, 3), middle + Vector2i(-3, step)]:
				GameState.stone_pieces[cell] = StonePieces.WALL
		GameState.stone_changed.emit()
		await _settle()
		var space: PhysicsDirectSpaceState3D = farm.call(&"_walking_space")
		var round_a_wall: int = 0
		for turn: int in 8:
			var from: Vector2 = to + Vector2.from_angle(TAU * turn / 8.0) * 14.0
			if not ErrandPath.is_free(space, from):
				continue
			var way: Array[Vector2] = ErrandPath.find(space, from, to)
			round_a_wall += int(way.size() > 2)
			for i: int in range(way.size() - 1):
				if not ErrandPath.is_clear(space, way[i], way[i + 1]):
					return "From %s the way goes through something: %s" % [from, way]
		return "" if round_a_wall >= 3 else "Only %d ways went round a wall." % round_a_wall)


func test_the_arrow_obeys_show_the_way_and_the_seat() -> String:
	return await _new_game(func() -> String:
		var farm: Node = await _open()
		GameSettings.set_show_the_way(false)
		await _frames(3)
		var off: String = _arrow(farm)
		var line: String = _hint(farm)
		GameSettings.set_show_the_way(true)
		_shut(farm)
		if off != "" or not line.contains("Field cal pad: "):
			return "With SHOW THE WAY off: arrow '%s', line '%s'." % [off, line]
		var pad: Vector2 = GameState.tractor_errand_at()
		CoopWalkers.out.clear()
		var seated: Dictionary = QuestGuide.showing("cal_lab", Vector2.ZERO)
		_stand(pad)
		if not seated.is_empty():
			return "The errand's arrow is for someone on foot: %s" % [seated]
		GameState.tractor_job = GameState.TRACTOR_JOB_FIT
		var back: Dictionary = QuestGuide.showing("", pad)
		return "" if str(back.get("text", "")).begins_with("Your tractor  ") else "Carrying the part it shows %s." % [back])


func test_bram_talks_about_the_tractor_until_it_runs() -> String:
	return await _new_game(func() -> String:
		var bram: Dictionary = NpcMoods.definition("bram")
		var lines: Dictionary = bram["errand_lines"]
		if not str(lines["fetch"]).contains("drive coupling") or not str(lines["fetch"]).contains("field cal pad"):
			return "Bram does not say what is missing and where: %s" % lines["fetch"]
		if NpcMoods.errand_line(GameState, "bram", HOST) != lines["fetch"] or NpcMoods.errand_line(GameState, "lin", HOST) != "" or NpcMoods.errand_line(GameState, "bram", GUEST) != "":
			return "Bram's errand line is for the host while the tractor is locked."
		GameState.tractor_job = GameState.TRACTOR_JOB_FIT
		if NpcMoods.errand_line(GameState, "bram", HOST) != lines["fit"]:
			return "With the part in hand Bram still sends the player out."
		# Ready to offer One Good Reading, he holds it until the tractor runs.
		NpcMoods.bond(GameState, "bram", HOST, true)["friendship"] = 2
		GameState.npc_moods["bram"] = {"mood": "cheerful", "strength": 40, "reason": "Test", "fired": {}}
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		if GameState.npc_mood_quest("bram", HOST).is_empty():
			return "With the tractor running Bram has nothing to offer."
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK
		if not GameState.npc_mood_quest("bram", HOST).is_empty():
			return "Bram offers a quest beside a dead tractor."
		var screen := ConversationUI.new()
		screen.npc_id = "bram"
		screen._character = bram
		_tree().root.add_child(screen)
		await _frames()
		var said: Array = screen.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		screen.free()
		return "" if lines["fetch"] in said else "The talk does not show it: %s" % [said])


func test_no_fuel_verbs_beside_a_locked_tractor() -> String:
	return await _new_game(func() -> String:
		var farm: Node = await _open()
		var out: String = ""
		for job: int in [GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_FIT, GameState.TRACTOR_JOB_BOARD]:
			GameState.tractor_job = job
			await _frames(3)
			for prompt: StringName in [&"_fuel_prompt", &"_dip_prompt", &"_calibrate_prompt"]:
				if (farm.get(prompt) as VerbPrompt).visible:
					out = "%s shows at step %d." % [prompt, job]
			if job > GameState.TRACTOR_JOB_WALK and not (farm.get(&"_verb_prompt") as VerbPrompt).visible:
				out = "At step %d no verb shows at the tractor." % job
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		await _frames(3)
		if out == "" and not (farm.get(&"_dip_prompt") as VerbPrompt).visible:
			out = "With the tractor running its tank can be dipped again."
		_shut(farm)
		return out)


func test_a_key_is_named_only_where_it_works() -> String:
	return await _new_game(func() -> String:
		var pad: Vector2 = GameState.tractor_errand_at()
		var rover: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
		for row: Array in [[GameState.TRACTOR_JOB_PICK_UP, pad, "to pick up"], [GameState.TRACTOR_JOB_FIT, Vector2(rover.x, rover.z), "to fit"], [GameState.TRACTOR_JOB_BOARD, Vector2(rover.x, rover.z), "to get in"]]:
			GameState.tractor_job = row[0]
			_stand(row[1] + Vector2(0.0, 8.5))
			var far: String = GameState.tractor_hint(HOST)
			_stand(row[1] + Vector2(0.0, 2.0))
			var near: String = GameState.tractor_hint(HOST)
			if far.contains("Press ") or not near.begins_with("Press ") or not near.contains(row[2]):
				return "Step %d: '%s' far off, '%s' close by." % [row[0], far, near]
		return "")


func test_the_dome_on_foot_says_it_takes_the_tractor() -> String:
	return await _new_game(func() -> String:
		var farm: Node = await _open()
		var hud: Node = farm.get(&"_hud")
		var button: Button = hud.get(&"_dome_button")
		var gray: bool = button.disabled
		var far_text: String = button.text
		farm.call(&"_go_to_dome")
		await _frames()
		var said: bool = _all_text(hud).contains("Dome door:") or str(hud.get(&"_log_lines")).contains("Dome door:")
		_stand(GameState.dome_door_spot())
		await _frames(3)
		var foot_lit: bool = not button.disabled and button.text.begins_with("ENTER DOME  [")
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		CoopWalkers.out.clear()
		var rover_id: String = GameState.rover_for(HOST)
		var door: Vector2 = GameState.dome_door_spot()
		GameState.park_rover(rover_id, Transform3D(Basis.IDENTITY, Vector3(door.x, 0.0, door.y)))
		(farm.get(&"_rover") as Node3D).global_position = Vector3(door.x, 0.0, door.y)
		await _frames(3)
		var lit: bool = not button.disabled and button.text.begins_with("ENTER DOME  [")
		_shut(farm)
		if not gray or not far_text.begins_with("Dome door:") or not foot_lit or not lit:
			return "ENTER DOME state wrong: gray=%s far='%s' foot_lit=%s lit=%s." % [gray, far_text, foot_lit, lit]
		return "" if said else "Dome from far away does not say where the door is.")


## Every way in on foot: the keyboard's and the pad's own events, the phone's button and a
## click on the door. At the door each goes in, from afar none does.
func test_every_way_into_the_dome_on_foot() -> String:
	return await _new_game(func() -> String:
		var held: Array = [SceneSwitcher.swap_hook, SceneSwitcher.fake_scene_path, SceneSwitcher._busy, SceneSwitcher._airlock_pending]
		var went: Array[String] = []
		SceneSwitcher.swap_hook = func(path: String) -> void: went.append(path)
		SceneSwitcher.fake_scene_path = SceneSwitcher.FARM_SCENE
		SceneSwitcher._busy = false
		SceneSwitcher._airlock_pending = false
		var farm: Node = await _open()
		var hud: Node = farm.get(&"_hud")
		var ways: Dictionary = {}
		for action: StringName in [&"swap_scene", &"interact"]:
			for event: InputEvent in InputMap.action_get_events(action):
				if event is InputEventKey or event is InputEventJoypadButton:
					ways["%s %s" % [action, event.as_text()]] = event
		ways["the phone's button"] = null
		ways["a click on the door"] = null
		var door: Vector2 = GameState.dome_door_spot()
		var out: String = ""
		for near: bool in [false, true]:
			_stand(door + Vector2(0.0, 1.0 if near else 20.0))
			await _settle()
			await _frames(3)
			var line: String = str(GameState.dome_door_check(HOST).line)
			for way: String in ways:
				went.clear()
				hud.set(&"_log_lines", PackedStringArray())
				if ways[way] is InputEvent:
					for down: bool in [true, false]:
						var event: InputEvent = ways[way].duplicate()
						event.device = 0
						event.set(&"pressed", down)
						_tree().root.push_input(event)
				elif way.begins_with("the phone"):
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = true
					var button: Button = hud.get(&"_dome_button")
					if button.disabled:
						button.gui_input.emit(click)
					else:
						button.pressed.emit()
				else:
					(farm.get(&"_airlock") as Object).emit_signal(&"clicked")
				await _frames(1)
				GameState._in_transit.erase(HOST)
				GameState.dome_on_foot.erase(HOST)
				if (went == [SceneSwitcher.DOME_SCENE]) != near or went.size() > 1:
					out = "%s, near=%s, went to %s." % [way, near, went]
				elif not near and not way.begins_with("interact") and not str(hud.get(&"_log_lines")).contains(line):
					out = "%s from afar does not say '%s'." % [way, line]
		_shut(farm)
		SceneSwitcher.swap_hook = held[0]
		SceneSwitcher.fake_scene_path = held[1]
		SceneSwitcher._busy = held[2]
		SceneSwitcher._airlock_pending = held[3]
		return out)


## Opening the farm leaves a walker where they stood. Only someone who walked into the
## dome, and whose spot a load forgot, is put at its door.
func test_the_farm_puts_only_a_dome_walker_at_the_door() -> String:
	return await _new_game(func() -> String:
		var door: Vector2 = GameState.dome_door_spot()
		var away: Vector2 = door + Vector2(0.0, 20.0)
		for case: Array in [["out elsewhere", true, false, away], ["back from the dome", true, true, door], ["loaded in the dome", false, true, door]]:
			CoopWalkers.forget()
			GameState.dome_on_foot.clear()
			if case[1]:
				_stand(case[3])
			if case[2]:
				GameState.dome_on_foot[HOST] = true
				GameState._set_place(HOST, ZonePresence.DOME, 0)
			var farm: Node = await _open()
			var stands: bool = CoopWalkers.is_out_on_farm(HOST)
			var at: Array = CoopWalkers.out.get(HOST, [0.0, 0.0, 0.0])
			var off: float = Vector2(at[0], at[2]).distance_to(case[3])
			GameState.report_place(ZonePresence.FARM, 0, HOST)
			_shut(farm)
			if not stands or off > 1.0:
				return "%s: on foot=%s, %.1f m from the right spot." % [case[0], stands, off]
			if GameState.dome_on_foot.has(HOST):
				return "%s: still marked as in the dome on foot." % case[0]
		return "")


func _all_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.find_children("*", "", true, false):
		if child is Label or child is RichTextLabel:
			out += str(child.get(&"text")) + "\n"
	return out


func test_the_till_and_plant_hint_stays_until_the_first_planting() -> String:
	return await _new_game(func() -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_BOARD
		var farm := await _open()
		var problem: String = GameState.get_into_rover(HOST)
		var till: String = Controls.prompt(&"rover_till")
		var lines: PackedStringArray = farm._hud._log_lines
		var line: String = "" if lines.is_empty() else lines[-1]
		_shut(farm)
		if GameState.phone_log.back() != GameState.TRACTOR_BOARDED_LINE:
			return "The shared line should leave out the host's keys."
		if problem != "" or not line.begins_with(GameState.TRACTOR_CONTROLS_START) or not line.contains("Till the soil: %s" % till):
			return "The controls line reads '%s' (%s)." % [line, problem]
		var first: String = GameState.first_plant_hint(HOST, FarmGrid.Tile.SOIL_UNTILLED)
		if not first.contains(till) or not first.contains("till"):
			return "Before the first cell: '%s'." % first
		var cell := Vector3i(2, 0, 2)
		GameState.till(cell, HOST)
		var second: String = GameState.first_plant_hint(HOST, FarmGrid.Tile.SOIL_TILLED)
		if GameState.tilled_cells.is_empty() or not second.contains(till) or not second.contains("plant"):
			return "On the tilled cell: '%s'." % second
		# A farm from before this line, with a tilled cell, is never told.
		var log: Array = GameState.phone_log.duplicate()
		GameState.phone_log.assign([GameState.TRACTOR_OLD_CONTROLS_LINE])
		var old: String = GameState.first_plant_hint(HOST, FarmGrid.Tile.SOIL_TILLED)
		GameState.phone_log.assign(log)
		if old != "":
			return "A farm with a tilled cell already is told '%s'." % old
		problem = GameState.plant_crop(cell, "", GameState.OFFSET_CURRENT, HOST)
		if problem != "":
			return "Could not plant: %s" % problem
		if GameState.first_plant_hint(HOST, FarmGrid.Tile.SOIL_TILLED) != "":
			return "Planted, the hint still shows."
		GameState.plantings.clear()
		return "" if GameState.first_plant_hint(HOST, FarmGrid.Tile.SOIL_TILLED) == "" else "Harvested, the hint is back.")


func test_the_lines_use_the_players_own_keys() -> String:
	return await _new_game(func() -> String:
		var held: Dictionary = {}
		for action: StringName in [&"rover_till", &"rover_forward", &"interact"]:
			held[action] = InputMap.action_get_events(action)
			for event: InputEvent in held[action]:
				if event is InputEventKey:
					InputMap.action_erase_event(action, event)
			var key := InputEventKey.new()
			key.physical_keycode = {&"rover_till": KEY_K, &"rover_forward": KEY_U, &"interact": KEY_J}[action]
			InputMap.action_add_event(action, key)
		var walk: String = GameState.tractor_hint(HOST)
		var controls: String = GameState.tractor_controls_line()
		GameState.tractor_job = GameState.TRACTOR_JOB_PICK_UP
		var pad: Vector2 = GameState.tractor_errand_at()
		_stand(pad)
		var take: String = GameState.tractor_hint(HOST)
		for action: StringName in held:
			InputMap.action_erase_events(action)
			for event: InputEvent in held[action]:
				InputMap.action_add_event(action, event)
		if not walk.contains("Use U, A, S and D") or not controls.contains("Drive with U, A, S and D.") or not controls.contains("soil: K"):
			return "With other keys: '%s' and '%s'." % [walk, controls]
		return "" if take == "Press J to pick up the drive coupling" else "On the pad: '%s'." % take)


func test_a_friend_hears_what_they_can_do_until_the_part_is_fitted() -> String:
	return await _new_game(func() -> String:
		for job: int in range(GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_DONE):
			GameState.tractor_job = job
			var said: String = GameState.tractor_hint(GUEST)
			if job >= GameState.TRACTOR_JOB_BOARD:
				if said != "":
					return "The part is fitted and the friend still reads '%s'." % said
			elif not said.contains("Your own rover drives now") or not said.contains(Controls.prompt(&"rover_till")) or said.contains("earning"):
				return "At step %d the friend reads '%s'." % [job, said]
		return "")


## Nothing that can come in the first four days says the player did something they may not have.
func test_the_first_offers_claim_nothing() -> String:
	var texts: String = JSON.stringify(DataManager.get_value(&"dialogue_dispatches", "npcs"))
	for claim: String in ["Saw your soil-probe log", "Your turnip disagrees", "you have seen the van", "Those blocks you keep turning up", "Check your Hanging Field Scale"]:
		if texts.contains(claim):
			return "Still said: %s" % claim
	return ""


func test_no_player_text_in_skills_names_a_file_or_a_key() -> String:
	var file := RegEx.create_from_string(r"\.json|\.gd|res://|data/|[a-z0-9]+_[a-z0-9_]+")
	var skills: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))
	var bad: PackedStringArray = []
	_seek(skills, "", file, bad)
	return "" if bad.is_empty() else "Written for a developer: %s" % ", ".join(bad)


## Every sentence (a text with a space) that is not a note.
func _seek(raw: Variant, at: String, file: RegEx, bad: PackedStringArray) -> void:
	if raw is Dictionary:
		for key: Variant in raw:
			if not str(key).begins_with("_"):
				_seek(raw[key], "%s/%s" % [at, key], file, bad)
	elif raw is Array:
		for i: int in raw.size():
			_seek(raw[i], "%s/%d" % [at, i], file, bad)
	elif raw is String and raw.contains(" ") and file.search(raw) != null:
		bad.append("%s '%s'" % [at, raw])


## The Manager's calibrations at the first audit finish nobody's quest, and the player can
## always calibrate the same instrument once more to finish it.
func test_the_manager_does_no_quest_and_nothing_gets_stuck() -> String:
	for id: String in ["masa_sticky_catch", "masa_audit_eve", "masa_as_found", "thirsty_probe", "masa_pulling_to_starboard", "masa_torque_tires_tier1"]:
		for step: Dictionary in DataManager.get_record(&"quests", id, "quests")["steps"]:
			if step.get("log", "") == "cal_log" and step["where"].get("not_performed_by", "") != GameState.MANAGER_ID:
				return "%s/%s counts the Manager's work." % [id, step["id"]]
	return await _new_game(func() -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		for id: String in ["masa_sticky_catch", "masa_audit_eve"]:
			GameState.quest_state[id] = _entry()
		for instrument: String in ["hygrometer", "soil_probe"]:
			GameState.calibrate(instrument, GameState.MANAGER_ID)
		GameState.update_quests()
		for id: String in ["masa_sticky_catch", "masa_audit_eve"]:
			if "calibrate" in GameState.quest_state[id]["steps_done"]:
				return "The Manager's work finished %s." % id
		for instrument: String in ["hygrometer", "soil_probe"]:
			var done: Dictionary = GameState.calibrate(instrument, HOST)
			if done.get("refused", false):
				return "The player cannot calibrate the %s after the Manager: %s" % [instrument, done]
		GameState.update_quests()
		for id: String in ["masa_sticky_catch", "masa_audit_eve"]:
			if not "calibrate" in GameState.quest_state[id]["steps_done"]:
				return "%s is stuck after the Manager's work: %s" % [id, GameState.quest_state[id]]
		return "")


## Slice 452: a search is only made for ends that are close; farther apart it is the straight line,
## even with a wall between, so no single search can run long.
func test_a_far_errand_is_pointed_at_straight_and_a_near_one_goes_round() -> String:
	return await _on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		var wall := StaticBody3D.new()
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		(box.shape as BoxShape3D).size = Vector3(6.0, 6.0, 1.0)
		wall.add_child(box)
		farm.get_node("WorldView/WorldViewport/World").add_child(wall)
		var space: PhysicsDirectSpaceState3D = farm.call(&"_walking_space")
		for span: float in [20.0, ErrandPath.MAX_SEARCH_M + 15.0, 100.0]:
			var from := Vector2(0.0, 40.0)
			var to := Vector2(0.0, 40.0 + span)
			wall.global_position = Vector3(0.0, Terrain.height(Vector2(0.0, 40.0 + span * 0.5), GameState.dug), 40.0 + span * 0.5)
			await _settle()
			var way: Array[Vector2] = ErrandPath.find(space, from, to)
			var round: bool = way.size() > 2
			if span <= ErrandPath.MAX_SEARCH_M and not round:
				return "No way round the wall over %d m: %s" % [int(span), way]
			if span > ErrandPath.MAX_SEARCH_M and way.size() != 2:
				return "Over %d m the way should be the straight line: %s" % [int(span), way]
		return "")
