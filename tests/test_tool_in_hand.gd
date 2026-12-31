extends "res://tests/smith_screen_rig.gd"

var _walker: WalkerModel


func _make(kind: String, who: String, gem: String = "") -> int:
	GameState.forge_tool(kind, 795, 332, 75, who)
	var id: int = Smithing.rows(GameState, who).back().id
	if gem != "":
		var stone := {"gem": gem, "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": id,
			"clean": true, "named": gem, "cut_tenths": 18, "cut_grade": 80, "density": 400}
		GameState.gem_state[who] = {"stones": [stone]}
		GameState.set_gem(id, Gems.stamp(stone), who)
	GameState.carry_tool(id, who)
	return id


func _on_foot(body: Callable) -> String:
	return await _run(func() -> String:
		_walker = WalkerModel.new(_who)
		_root.add_child(_walker)
		var result: String = await body.call()
		_walker.free()
		return result)


func _matches(walker: WalkerModel, kind: String, gem: String) -> bool:
	var model := walker._tool
	if not model or model.get_parent() != walker._hands[1] or not model.is_visible_in_tree():
		return false
	if model.tool.scene_file_path != "res://assets/voxels_cute/smith_%s.glb" % kind:
		return false
	var spec: Dictionary = SmithStand.models["smith_" + kind]
	var grip := Vector3(spec.grip[0], spec.grip[1], spec.grip[2])
	if not model.tool.to_global(grip).is_equal_approx(walker._hands[1].global_position):
		return false
	if gem == "":
		return model.stone == null
	if not model.stone or model.stone.scene_file_path != "res://assets/voxels_cute/gem_cut_%s.glb" % gem:
		return false
	var body := model.stone.find_child("body", true, false) as MeshInstance3D
	var center := model.tool.to_local(body.to_global(body.get_aabb().get_center()))
	return center.distance_to(Vector3(spec.setting[0], spec.setting[1], spec.setting[2])) < 0.0001 \
		and model.stone.scale.is_equal_approx(Vector3.ONE * float(spec.stone_scale)) \
		and model.stone.basis.z.normalized().is_equal_approx(Vector3(spec.facing[0], spec.facing[1], spec.facing[2]))


func test_each_player_sees_the_right_tool_even_on_join() -> String:
	return await _on_foot(func() -> String:
		GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
		_make("hoe", FRIEND, "ruby")
		_make("lantern", _who, "emerald")
		var friend := WalkerModel.new(FRIEND)
		_root.add_child(friend)
		var both := _matches(friend, "hoe", "ruby") and _matches(_walker, "lantern", "emerald")
		GameState.unset_gem(SmithToolModel.carried_id(FRIEND), FRIEND)
		both = both and _matches(friend, "hoe", "") and _matches(_walker, "lantern", "emerald")
		friend.free()
		if not both or CoopWalkers.hands_busy(_who):
			return "Each player needs a separate tool that leaves their hands free."
		return "" if _walker._tool.find_children("*", "Light3D", true, false).is_empty() else "The lantern should only glow.")


func test_swapping_and_putting_away_free_the_old_model() -> String:
	return await _on_foot(func() -> String:
		var first := _make("hoe", _who, "ruby")
		var old := _walker._tool
		_make("watering_can", _who, "opal")
		if is_instance_valid(old) or not _matches(_walker, "watering_can", "opal"):
			return "The can did not replace the hoe."
		GameState.carry_tool(first, _who)
		if not _matches(_walker, "hoe", "ruby"):
			return "The first stone did not come back with its tool."
		old = _walker._tool
		GameState.carry_tool(0, _who)
		if is_instance_valid(old) or _walker._hands[1].get_child_count() != 0:
			return "Putting the tool away left a model behind."
		return "")


func test_the_mining_swing_and_swap() -> String:
	return await _on_foot(func() -> String:
		var pick := _make("pickaxe", _who, "ruby")
		_walker.mine_pose("ready", 0, Vector3.FORWARD)
		if _walker._pick.visible or not _matches(_walker, "pickaxe", "ruby"):
			return "The smith pick should take the plain pick's place."
		var start := _walker._tool.basis
		_walker.mine_pose("split", 0.39, Vector3.FORWARD)
		var shaft := _walker._tool.basis.y.normalized()
		if not shaft.is_equal_approx(_walker._pick.basis.y) or (not GameSettings.reduced_effects() and start == _walker._tool.basis):
			return "The smith pick lost the wrist motion."
		_walker.put_away_pick()
		for kind: String in ["hoe", "watering_can", "lantern"]:
			_make(kind, _who)
			_walker.mine_pose("ready", 0, Vector3.FORWARD)
			if not _walker._pick.visible or _walker._tool.visible:
				return "Mining should put away the " + kind
			_walker.put_away_pick()
			if _walker._pick.visible or not _matches(_walker, kind, ""):
				return "Mining did not give back the " + kind
		_walker.mine_pose("ready", 0, Vector3.FORWARD)
		GameState.carry_tool(pick, _who)
		if _walker._pick.visible or not _walker._tool.visible:
			return "An update mid-swing should swap the pick."
		GameState.carry_tool(0, _who)
		return "" if _walker._pick.visible else "The plain pick did not come back.")


func _tick() -> bool:
	_walker._process(0.02)
	_walker._tool._process(0.02)
	return _walker._tool.visible


func test_shovel_fuel_can_meter_and_seat() -> String:
	return await _on_foot(func() -> String:
		_make("hoe", _who)
		_walker.shovel_pose({"phase": "hold", "age": 0.0, "cell": Vector2i.ZERO}, null)
		var hidden := not _tick()
		_walker.shovel_pose({}, null)
		if not hidden or not _tick():
			return "The shovel should take the tool's place until put away."
		GameState.fuel_in_hand[_who] = 5.0
		GameState.fuel_changed.emit()
		hidden = not _tick() and _walker._fuel_can.visible
		GameState.fuel_in_hand.erase(_who)
		GameState.fuel_changed.emit()
		if not hidden or not _tick():
			return "The can and tool shared a glove."
		_walker.set_seated(true)
		hidden = not _tick()
		_walker.set_seated(false)
		if not hidden or not _tick():
			return "The seat should leave the glove free."
		_walker._motion.read()
		hidden = not _tick()
		_walker._process(4)
		return "" if hidden and _tick() else "The meter and tool appeared together.")


func test_each_hand_use_releases_the_tool_again() -> String:
	return await _on_foot(func() -> String:
		_make("lantern", _who, "ruby")
		var now := Time.get_ticks_msec()
		var checks := [
			["pole", CoopWalkers.lines, {"water": Vector3.FORWARD, "phase": "cast", "start": now}],
			["find", CoopWalkers.gathering, {"find": {"marble": true, "at": Vector3.FORWARD}, "phase": "pick", "start": now}],
			["pet", CoopWalkers.pet_poses, PetMoment.new(_who, "goat", "pat", Mode.STANDARD, false)],
			["turn", GameState._mug_turns, {}],
			["ride", CoopWalkers.rolling, FirstWheels.BOARD],
			["passenger", CoopWalkers.riding, "field"],
			["driver", CoopWalkers.driving, true],
			["kite", GameState.kite_air, {"id": "diamond", "start": now, "day": 0, "side": 0, "height": 0}],
			["gnat jar", GameState.gnat_jars, {"day": 0, "mask": 0, "seen": 0}],
		]
		var missed: Array[String] = []
		for check: Array in checks:
			var states: Dictionary = check[1]
			states[_who] = check[2]
			var hidden := not _tick()
			states.erase(_who)
			if not hidden or not _tick():
				missed.append(check[0])
		_walker.both_hands_held = true
		var held := not _tick()
		_walker.both_hands_held = false
		if not held or not _tick():
			missed.append("both hands")
		CoopBeds.in_bed.append(_who)
		var asleep := not _tick()
		CoopBeds.in_bed.erase(_who)
		if not asleep or not _tick():
			missed.append("sleep")
		GameState.player_places[_who] = [ZonePresence.FARM, 0]
		var out := CoopWalkers.out.duplicate()
		CoopWalkers.out[_who] = [0, 0, 0, 0, 0]
		CoopWalkers._cups[_who] = now
		var cup := not _tick() and _walker._cup != null and _walker._cup.visible
		CoopWalkers.drop_cup(_who)
		CoopWalkers.out.assign(out)
		if not cup or not _tick():
			missed.append("cup")
		return "" if missed.is_empty() else "Failed to make room and return for " + ", ".join(missed))


func test_grip_and_ground_through_a_stride() -> String:
	return await _on_foot(func() -> String:
		_walker.set_poncho("plum")
		for kind: String in Smithing.numbers().kinds:
			_make(kind, _who, "ruby")
			for speed: float in [0.0, Walker.SPEED_MPS, Walker.SPEED_MPS * Walker.RUN_MULTIPLIER]:
				_walker.speed_mps = speed
				for i: int in 48:
					_walker.position.y = sin(PI * i / 47) if speed > Walker.SPEED_MPS else 0
					if not _tick() or not _matches(_walker, kind, "ruby"):
						return "The grip moved on the " + kind
					var model := _walker._tool
					var bounds := model.tool.global_transform * model.bounds
					if bounds.position.y < _walker.position.y:
						return "The %s went below the boots." % kind
		return "")
