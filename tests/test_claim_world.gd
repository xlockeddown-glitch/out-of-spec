extends RefCounted
## The Marmalade Patch on the farm (slice 381): E's prompt and E's press agree at every
## spot in order, V reads for the claim or the ore, and Roz is someone to talk to.
## Every global touched is saved first and put back.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


func _press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _saved() -> Dictionary:
	return {
		"held": SaveGame.snapshot(), "days": GameClock.elapsed_days, "rounds": GameState.npc_rounds.duplicate(true),
		"moods": GameState.npc_moods.duplicate(true), "talked": GameState._talked_on.duplicate(true),
		"claim": GameState.claim_state.duplicate(true), "secret": GameState.claim_secret.duplicate(true),
		"guest": FarmCommands.guest, "local": GameState.local_player_id, "tractor_job": GameState.tractor_job,
		"out": CoopWalkers.out.duplicate(true), "riding": CoopWalkers.riding.duplicate(true),
		"in_area": CoopWalkers.in_area.duplicate(true), "device": Controls.last_device, "pad": Controls.pad_present_override,
	}


func _put_back(saved: Dictionary) -> void:
	for node: Node in _tree().get_nodes_in_group(ConversationUI.GROUP):
		node.get_parent().remove_child(node)
		node.free()
	SaveGame.restore(saved["held"])
	GameState.npc_moods = saved["moods"]
	GameClock.elapsed_days = saved["days"]
	GameState.npc_rounds = saved["rounds"]
	GameState._talked_on = saved["talked"]
	GameState.claim_state = saved["claim"]
	GameState.claim_secret = saved["secret"]
	FarmCommands.guest = saved["guest"]
	GameState.local_player_id = saved["local"]
	GameState.tractor_job = saved["tractor_job"]
	CoopWalkers.out = saved["out"]
	CoopWalkers.riding = saved["riding"]
	CoopWalkers.in_area = saved["in_area"]
	Controls.last_device = saved["device"]
	Controls.pad_present_override = saved["pad"]
	Clickable.hovered = null


func _open_farm() -> Node:
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.tractor_job = GameState.TRACTOR_JOB_DONE
	GameState.ensure_player_rover("player_1")
	CoopWalkers.out.clear()
	CoopWalkers.riding.clear()
	CoopWalkers.in_area.clear()
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	GameState.claim_state = ClaimCase.clean()
	GameState.claim_secret = ClaimCase.draw_secret(GameState.world_seed)
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	_tree().root.gui_release_focus()
	await _frames()
	return farm


func _end_farm(farm: Node) -> void:
	CoopWalkers.out.erase("player_1")
	if farm.is_inside_tree():
		farm.get_parent().remove_child(farm)
	farm.free()


func _stand(at: Vector2) -> void:
	CoopWalkers.out["player_1"] = [at.x, Terrain.height(at, GameState.dug), at.y, 0.0, 0.0]
	await _frames()


func _park(farm: Node, at: Vector2) -> void:
	var rover: RoverController = farm.get(&"_rover")
	rover.global_position = Vector3(at.x, Terrain.height(at, GameState.dug) + 0.4, at.y)
	rover.velocity = Vector3.ZERO
	await _frames()


func _verb(farm: Node) -> String:
	return str(farm.verb_target().get("verb", ""))


func _log(farm: Node) -> Array:
	return Array((farm.get(&"_hud") as FieldPhoneHUD)._log_lines)


## Stands at `at`, checks the prompt is the `kind` claim verb, presses E and checks E did it.
func _e_does(farm: Node, at: Vector2, kind: String) -> String:
	await _stand(at)
	var want: String = ClaimCase.line("verb_" + kind)
	if _verb(farm) != want:
		return "At %s the prompt should be '%s', got %s." % [at, want, farm.verb_target()]
	farm.set(&"_claim_used", "")
	_tree().root.push_input(_press(KEY_E))
	await _frames(3)
	if str(farm.get(&"_claim_used")) != kind:
		return "At %s E should %s like its prompt says, did '%s'." % [at, kind, farm.get(&"_claim_used")]
	if kind in ["hook", "board"]:
		var screen: Node = _tree().get_first_node_in_group(ClaimUI.GROUP)
		if screen == null:
			return "E for the %s should open the claim screen." % kind
		screen.queue_free()
		await _frames(2)
	return ""


func test_e_prompt_and_press_agree_at_every_spot_in_order() -> String:
	var saved: Dictionary = _saved()
	var farm: Node = await _open_farm()
	var problem: String = ""
	var rover: RoverController = farm.get(&"_rover")
	rover.global_position = Vector3(-60.0, Terrain.height(Vector2(-60.0, 60.0), GameState.dug) + 0.4, 60.0)
	await _stand(ClaimCase.PUDDLE_AT)
	if str(farm.verb_target().get("claim", "")) != "":
		problem = "Before Roz is met the puddle has no use."
	GameState.claim_state.met = true
	GameState.claim_changed.emit()
	if problem == "":
		problem = await _e_does(farm, ClaimCase.PUDDLE_AT, "scoop")
	if problem == "" and not bool(GameState.claim_state.scooped):
		problem = "E at the puddle should scoop."
	if problem == "" and not _log(farm).has(ClaimCase.line("scooped_log")):
		problem = "The scoop should be logged."
	if problem == "":
		problem = await _e_does(farm, ClaimCase.BOARD_AT, "hook")
	GameState.claim_state.weighed = true
	if problem == "":
		problem = await _e_does(farm, ClaimCase.BOARD_AT, "board")
	# Two lines crossing 5 m east of the first seam: a stake there is off.
	var seam := Vector2(float(GameState.claim_secret.seams[0][0]), float(GameState.claim_secret.seams[0][1]))
	var cross: Vector2 = seam + Vector2(5.0, 0.0)
	GameState.claim_state.lines = [{"from": [cross.x - 10.0, cross.y], "bearing": 90.0}, {"from": [cross.x, cross.y + 10.0], "bearing": 0.0}]
	GameState.claim_changed.emit()
	if problem == "" and not ClaimCase.crossing(GameState.claim_state.lines).is_equal_approx(cross):
		problem = "The test's lines should cross at %s." % cross
	if problem == "":
		await _stand(cross + Vector2(ClaimCase.PLANT_M + 0.5, 0.0))
		if str(farm.verb_target().get("claim", "")) == "plant":
			problem = "Out of reach of the crossing, no plant prompt."
	if problem == "":
		problem = await _e_does(farm, cross, "plant")
	var stake: Dictionary = GameState.claim_state.stake
	if problem == "" and (stake.is_empty() or bool(stake.good)):
		problem = "E at the crossing should plant a stake that is off, got %s." % [stake]
	if problem == "" and not _log(farm).has(ClaimCase.stake_line(stake)):
		problem = "The stake's verdict should be logged for everyone."
	if problem == "":
		problem = await _e_does(farm, cross, "pull")
	if problem == "" and not (GameState.claim_state.stake as Dictionary).is_empty():
		problem = "E at a bad stake should pull it."
	_end_farm(farm)
	_put_back(saved)
	return problem


func test_v_reads_for_the_claim_or_the_ore() -> String:
	var saved: Dictionary = _saved()
	var farm: Node = await _open_farm()
	var problem: String = ""
	await _park(farm, ClaimCase.MARK_AT)
	if str(farm.verb_target().get("action", "")) == "survey":
		problem = "Before Roz is met the mark is just ground: no claim V prompt."
	var lines_before: int = (GameState.claim_state.lines as Array).size()
	farm.call(&"_survey")
	await _frames(3)
	if problem == "" and (_log(farm).has(ClaimCase.line("roz_post")) or (GameState.claim_state.lines as Array).size() != lines_before):
		problem = "Before Roz is met V is the ore survey."
	GameState.claim_state.met = true
	GameState.claim_changed.emit()
	await _frames()
	if problem == "" and _verb(farm) != ClaimCase.line("verb_sight_post"):
		problem = "At the mark V's prompt should sight the post, got %s." % [farm.verb_target()]
	farm.call(&"_survey")
	await _frames(3)
	if problem == "" and not _log(farm).has(ClaimCase.line("roz_post")):
		problem = "V at the mark should read the check post."
	GameState.claim_state.scooped = true
	GameState.claim_state.weighed = true
	GameState.claim_changed.emit()
	await _park(farm, ClaimCase.CENTER + Vector2(14.0, 6.0))
	if problem == "" and _verb(farm) != ClaimCase.line("verb_sight_seam"):
		problem = "In Roz's field V's prompt should shoot a line, got %s." % [farm.verb_target()]
	farm.call(&"_survey")
	await _frames(3)
	if problem == "" and (GameState.claim_state.lines as Array).size() != 1:
		problem = "V in the field should shoot one line, have %s." % [GameState.claim_state.lines]
	await _park(farm, ClaimCase.CENTER + Vector2(ClaimCase.FIELD_M + 20.0, 0.0))
	if problem == "" and _verb(farm) == ClaimCase.line("verb_sight_seam"):
		problem = "Outside the field V is the ore survey again."
	_end_farm(farm)
	_put_back(saved)
	return problem


func test_roz_is_reachable_by_talk() -> String:
	var saved: Dictionary = _saved()
	var farm: Node = await _open_farm()
	var problem: String = ""
	var rover: RoverController = farm.get(&"_rover")
	rover.global_position = Vector3(-60.0, Terrain.height(Vector2(-60.0, 60.0), GameState.dug) + 0.4, 60.0)
	await _stand(ClaimCase.ROZ_AT + Vector2(0.0, -1.5))
	var target: Dictionary = farm.verb_target()
	if str(target.get("npc", "")) != "roz" or str(target.get("verb", "")) != NpcTalk.verb("roz"):
		problem = "On foot beside Roz the prompt should talk to her, got %s." % [target]
	if problem == "":
		_tree().root.push_input(_press(KEY_E))
		await _frames(3)
		var with: Array[String] = []
		for node: Node in _tree().get_nodes_in_group(ConversationUI.GROUP):
			with.append((node as ConversationUI).npc_id)
		if not "roz" in with:
			problem = "E beside Roz should open her conversation, got %s." % [with]
		elif not bool(GameState.claim_state.met):
			problem = "Talking to Roz should count as meeting her."
	# East of her, out of talking reach: she still turns to look (a model's -Z east is yaw -90°).
	await _stand(ClaimCase.ROZ_AT + Vector2(ClaimCase.ROZ_TALK_M + 1.0, 0.0))
	if problem == "" and str(farm.verb_target().get("npc", "")) == "roz":
		problem = "Roz is out of reach past %s m." % ClaimCase.ROZ_TALK_M
	var patch: ClaimPatch = farm.get(&"_claim_patch")
	var waited_ms: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - waited_ms < 1500:
		await _tree().process_frame
	if problem == "" and absf(angle_difference(patch.roz.rotation.y, -PI * 0.5)) > 0.3:
		problem = "Roz should turn toward the player east of her, yaw %s." % patch.roz.rotation.y
	_end_farm(farm)
	_put_back(saved)
	return problem


func test_a_loaded_stake_is_silent_and_a_new_one_is_told_once() -> String:
	var saved: Dictionary = _saved()
	GameState.claim_state = ClaimCase.clean()
	var lines := ClaimLines.new()
	var told: Array[String] = []
	_tree().root.add_child(lines)
	lines.stake_judged.connect(func(text: String) -> void: told.append(text))
	var state: Dictionary = ClaimCase.clean()
	state.merge({"met": true, "scooped": true, "weighed": true, "hook": ["empty", "tin"],
		"readings": {"empty": 0.2, "tin": 1.9}, "tries": 1,
		"lines": [{"from": [-100.0, 78.0], "bearing": 90.0}, {"from": [-90.0, 95.0], "bearing": 0.0}],
		"stake": {"at": [-90.5, 78.0], "miss": 3.0, "cause": "encoder", "good": false}}, true)
	var farm: Dictionary = GameState.farm_to_dict()
	farm["claim_state"] = state
	var problem: String = GameState.farm_from_dict(farm)
	if problem == "" and (GameState.claim_state.tries != 1 or not (lines.get_node("ClaimStake") as Node3D).visible):
		problem = "The loaded stake should show."
	if problem == "" and not told.is_empty():
		problem = "Loading a farm told its old stake again: %s" % [told]
	if problem == "":
		GameState.claim_state.stake = {}
		GameState.claim_changed.emit()
		var stake: Dictionary = {"at": [-91.0, 78.0], "miss": 2.0, "cause": "planted", "good": false}
		GameState.claim_state.stake = stake
		GameState.claim_state.tries = 2
		GameState.claim_changed.emit()
		GameState.claim_changed.emit()
		if told != [ClaimCase.stake_line(stake)]:
			problem = "A new stake should be told once: %s" % [told]
	lines.free()
	_put_back(saved)
	return problem
