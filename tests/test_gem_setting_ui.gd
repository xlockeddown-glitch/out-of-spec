extends "res://tests/smith_screen_rig.gd"

var _forge: SmithForgeUI:
	get: return _screen
var _page: GemSettingPage:
	get: return _forge._setting


func _cut(id: String = "ruby", day: int = 3) -> Dictionary:
	return {"gem": id, "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": day,
		"clean": true, "named": id, "cut_tenths": 18, "cut_grade": 80, "density": 400}


func _open(turn: bool = true) -> void:
	_shut()
	_sent.clear()
	SmithForgeUI.open_for(_root.get_child(0))
	_screen = _root.get_tree().get_first_node_in_group(SmithForgeUI.GROUP)
	if turn:
		_forge._tabs[2].pressed.emit()


func _stock(kind: String = "hoe") -> void:
	GameState.gem_state = {_who: {"stones": [_cut()]}}
	GameState.forge_tool(kind, 795, 332, 75, _who)


func _choose() -> void:
	_forge._stones.front().pressed.emit()
	_forge._stones.back().pressed.emit()


func test_at_both_sizes_with_all_four_inputs() -> String:
	return await _run(func() -> String:
		for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			_root.size = dim
			_root.content_scale_size = GameSettings.units_for(dim)
			for i: int in 4:
				var device: String = ["mouse", "touch", "keyboard", "controller"][i]
				_stock(Smithing.numbers().kinds.keys()[i])
				_open(false)
				await _wait()
				var problem := await _work(device)
				if problem != "":
					return "%s at %s: %s" % [device, dim, problem]
		return "")


func _work(device: String) -> String:
	var row: Dictionary = _tools()[0]
	if not await _use(_forge._tabs[2], device) or not _forge._setting_gem():
		return "Could not turn to the setting page."
	if not await _use(_forge._stones[0], device) or _page.tool_id != row.id:
		return "Could not pick the tool."
	if not await _use(_forge._stones[1], device) or _page.stamp != Gems.stamp(_cut()) or _layout() != "":
		return "Could not pick the stone. " + _layout()
	if _forge._stones[1].icon == null or not _words(_forge).contains("1.8 carats") or not _words(_forge).contains("80"):
		return "The stone needs its picture, weight and grade."
	if not await _use(_page.mount, device) or _sent != [[&"set_gem", [row.id, Gems.stamp(_cut())], ""]] or row.get("gem") != _cut():
		return "Setting once did not move one stone. " + str(_sent)
	if not _words(_forge).contains("whole stone back") or not Gems.pouch(GameState, _who).is_empty() or _layout() != "":
		return "The set tool did not explain removal. " + _layout()
	if not await _use(_page.carry, device) or _sent.size() != 2 or SmithToolModel.carried_id(_who) != row.id or not _words(_forge).contains("carrying"):
		return "The tool was not carried once."
	if not await _use(_page.mount, device) or _sent.size() != 3 or row.has("gem") or Gems.pouch(GameState, _who) != [_cut()]:
		return "The whole stone did not come back."
	if device in ["keyboard", "controller"] and not _forge._stones[0].has_focus():
		return "Taking the gem out must leave you on the same tool."
	if not await _use(_page.carry, device) or _sent.size() != 4 or SmithToolModel.carried_id(_who) != 0:
		return "The tool stayed in hand."
	return _layout()


func test_empty_rack_uncut_stones_and_other_players() -> String:
	return await _run(func() -> String:
		GameState.player_places[FRIEND] = [ZonePresence.DOME, 0]
		GameState.forge_tool("hoe", 795, 332, 75, FRIEND)
		GameState.gem_state[FRIEND] = {"stones": [_cut()]}
		_open()
		if not _forge._stones.is_empty() or not _words(_forge).contains("Make a tool") or not _words(_forge).contains("no cut stones"):
			return "An empty rack or pouch needs directions."
		GameState.gem_state[_who] = {"stones": [{"gem": "ruby"}]}
		GameState.forge_tool("hoe", 795, 332, 75, _who)
		_forge._stones[0].pressed.emit()
		if _forge._stones.size() != 1 or not _words(_forge).contains("gem wheel") or _page.mount.visible:
			return "The uncut stone needs the gem wheel."
		return "")


func test_second_stone_and_full_pouch() -> String:
	return await _run(func() -> String:
		_stock()
		_open()
		_choose()
		_page.mount.pressed.emit()
		GameState.gem_state[_who] = {"stones": [_cut("opal", 4)]}
		_forge._refresh()
		_forge._stones.back().pressed.emit()
		if _page.mount.text != "Take the gem out" or not _words(_forge).contains(Smithing.ALREADY_SET) or _page.view.model.gem != "ruby":
			return "The second stone should not replace the first."
		var pouch := Gems.pouch(GameState, _who)
		while pouch.size() < Gems.limit():
			pouch.append(_cut("opal", 4 + pouch.size()))
		_forge._refresh()
		_page.mount.pressed.emit()
		await _wait()
		if not _words(_forge).contains(GemCase.FULL) or _tools()[0].gem != _cut() or _layout() != "":
			return "The full pouch lost a stone or the refusal. " + _layout()
		pouch.pop_back()
		_page.mount.pressed.emit()
		return "" if pouch.back() == _cut() else "Making room did not allow another try.")


func test_only_the_best_benefit_is_shown() -> String:
	return await _run(func() -> String:
		_stock()
		_open()
		var row: Dictionary = _tools()[0]
		for id: String in Smithing.numbers().gem_benefits.gems:
			GameState.gem_state[_who] = {"stones": [_cut(id)]}
			_forge._refresh()
			_choose()
			var words := _visible_details()
			var best := Smithing.benefit_best(id)
			if not words.contains("up to %d %%" % roundi(100 * best.share)) or words.count("%") != 1:
				return "The page should show just the upper limit for " + id
			row.hard_tenths = 631
			_forge._refresh()
			if words != _visible_details() or words.contains("63.1"):
				return "The steel gave away its hardness."
			row.hard_tenths = 520
			_page.mount.pressed.emit()
			_page.carry.pressed.emit()
			var carried := _visible_details()
			row.hard_tenths = 631
			_forge._refresh()
			if carried != _visible_details() or carried.count("%") != 1 or not carried.contains("up to %d %%" % roundi(100 * best.share)):
				return "The carried tool disclosed the actual benefit."
			_page.mount.pressed.emit()
			row.hard_tenths = 520
		return "")


func _center(model: SmithToolModel) -> Vector3:
	var body := model.stone.find_child("body", true, false) as MeshInstance3D
	return model.to_local(body.to_global(body.get_aabb().get_center()))


func test_preview_motion_and_reduced_effects() -> String:
	var kept := GameSettings.reduced_effects()
	var result := await _run(func() -> String:
		for reduced: bool in [false, true]:
			GameSettings.set_reduced_effects(reduced)
			_stock()
			_open()
			_choose()
			var view := _page.view
			var preview := _center(view.model)
			if preview.z <= view.model.setting.z:
				return "The preview should float in front."
			_page.mount.pressed.emit()
			var model := view.model
			var target := model.setting
			if not reduced:
				view._process(0.45)
				if not (target.z < _center(model).z and _center(model).z < preview.z):
					return "The stone did not slide home."
				view._process(0.6)
				if view._glint <= 0:
					return "The setting did not glint."
				view._process(1.8)
			if not _center(model).is_equal_approx(target) or view._glint != 0:
				return "The gem did not settle."
		return "")
	GameSettings.set_reduced_effects(kept)
	return result


func test_lost_reply_then_selection_changes_elsewhere() -> String:
	return await _run(func() -> String:
		_stock()
		_open()
		_choose()
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
		_page.mount.pressed.emit()
		if not _words(_forge).contains(FarmCommands.MAYBE_DONE_TEXT) or not _page.mount.visible:
			return "A missing reply must allow a retry."
		FarmCommands.guest = false
		var id := _page.tool_id
		GameState.set_gem(id, _page.stamp, _who)
		if _page.stamp != "" or _page.mount.text != "Take the gem out":
			return "The page kept a stone set elsewhere."
		GameState.unset_gem(id, _who)
		GameState.scrap_tool(id, _who)
		return "" if _page.tool_id == 0 and not _page.view.model and not _page.carry.visible else "The page kept a scrapped tool.")


func test_guest_refusal_retry_and_all_three_commands() -> String:
	return await _run(func() -> String:
		var problem := _play(_guest_work)
		GameState.local_player_id = _who
		return problem)


func _guest_work(host: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who := copy.local_player_id
	host.owned_standards[Smithing.STANDARD_ID] = 1
	host.crystal_ore = 10
	host.stone = 10
	host.player_places[who] = [ZonePresence.DOME, 0]
	host.forge_tool("hoe", 795, 332, 75, who)
	host.gem_state[who] = {"stones": [_cut()]}
	GameState.local_player_id = who
	GameState.player_places[who] = [ZonePresence.DOME, 0]
	guest.state_received.connect(func(_data: Dictionary) -> void:
		GameState.gem_state = copy.gem_state.duplicate(true)
		GameState.gem_pouch_changed.emit())
	_host_sync.send_farm(who)
	if not _both(func() -> bool: return not Smithing.rows(GameState, who).is_empty()):
		return "The guest got no rack."
	_open()
	_choose()
	FarmCommands.remote = guest.commands.remote
	var id := _page.tool_id
	for step: int in 4:
		host.player_places[who] = [ZonePresence.FARM if step == 0 else ZonePresence.DOME, 0]
		FarmCommands.guest = true
		var button := _page.carry if step == 2 else _page.mount
		button.pressed.emit()
		button.pressed.emit()
		if not _forge._busy or not _words(_forge).contains(GemScreen.WAITING):
			return "The guest did not wait."
		if not _both(func() -> bool: return not _forge._busy) or _sent.size() != step + 1:
			return "The guest missed the answer or sent twice."
		var reply := Smithing.NOT_HERE if step == 0 else ""
		if _sent.back()[2] != reply or (step == 0 and not _words(_forge).contains(reply)):
			return "The guest got the wrong answer. " + str(_sent)
		for farm: GameStateScript in [host, copy, GameState]:
			var row: Dictionary = Smithing.rows(farm, who)[0]
			var carried: int = farm.gem_state[Smithing.KEY].get(Smithing.CARRIED, {}).get(who, 0)
			if carried != (id if step >= 2 else 0) or row.get("gem", {}) != (_cut() if step in [1, 2] else {}):
				return "The farms disagree about the tool after step %d." % step
			if Gems.pouch(farm, who) != ([] if step in [1, 2] else [_cut()]):
				return "The guest pouch did not match the host."
	return ""


func test_focus_follows_a_full_rack_and_a_long_pouch() -> String:
	return await _run(func() -> String:
		_stock()
		for i: int in int(Smithing.numbers().max_tools) - 1:
			GameState.forge_tool("hoe", 795, 332, 75, _who)
		for i: int in Gems.limit() - 1:
			Gems.pouch(GameState, _who).append(_cut("watermelon_tourmaline", 4 + i))
		_open()
		await _wait()
		var scroll := _forge._list.get_parent() as ScrollContainer
		for index: int in _forge._stones.size():
			if not await _reach(_root, _forge._stones[index], "controller"):
				return "Could not reach row %d." % index
			if index == _tools().size() - 1 or index == _forge._stones.size() - 1:
				_send(_root, KEY_ENTER, JOY_BUTTON_A, "controller")
			await _wait(2)
			var button := _forge._stones[index]
			if not button.has_focus() or not scroll.get_global_rect().grow(2).encloses(button.get_global_rect()):
				return "The focused row %d went out of sight." % index
		_forge._refresh()
		await _wait()
		return _layout())
