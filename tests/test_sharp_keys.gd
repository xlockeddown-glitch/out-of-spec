extends RefCounted
## The words on a quest page are sharp on a small screen, and its keys answer a press.

const PhonePages := preload("res://tests/test_phone_readable.gd")
const LegacyPage := preload("res://tests/test_phone_zoom.gd").Page
const PHONE := Vector2i(844, 390)
const LAPTOP := Vector2i(1280, 720)
const FORMS: Array[Array] = [
	[SunshineQuest.ID, "turn", "mirror"],
	[TrolleyQuest.ID, "plate", "trolley", TrolleyQuest.BOTH],
	[TeacupsQuest.ID, "sweep", "fan"],
	[NightVisitorQuest.ID, "tape", "track"],
	[PenhallowDoubleNine.ID, "gain", ""],
	[PenhallowWindowJam.ID, "cold", ""],
	[UpshawStoolMark.ID, "lean", ""],
	[RiverSpeedQuest.ID, "sums", ""],
	[SpeedingQuest.ID, "rolled", ""],
]

class Dock extends Node:
	func _talk_to_nana() -> void:
		pass

	func _open_rope() -> void:
		pass

var _root: Window
var _dock: Dock
var _zoom: PhoneZoom
var _replies: int = 0


func _on_phone(check: Callable) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	_root = tree.root
	var kept: Array = [_root.size, _root.content_scale_size, _root.content_scale_aspect,
		_root.content_scale_factor, _root.oversampling_override, GameState.side_state,
		FarmCommands.guest, FarmCommands.remote]
	var others: Dictionary[Node, Node.ProcessMode] = {}
	for node: Node in _root.find_children("*", "CanvasLayer", true, false):
		if node is PhoneZoom:
			others[node] = node.process_mode
			node.process_mode = Node.PROCESS_MODE_DISABLED
	_root.content_scale_factor = 1.0
	_root.oversampling_override = 0.0
	_resize(PHONE)
	GameState.side_state = SideCase.clean()
	_zoom = PhoneZoom.new()
	_root.add_child(_zoom)
	_dock = Dock.new()
	_root.add_child(_dock)
	var why: String = await check.call()
	_dock.free()
	_zoom.free()
	GameState.side_state = kept[5]
	FarmCommands.guest = kept[6]
	FarmCommands.remote = kept[7]
	_root.size = kept[0]
	_root.content_scale_size = kept[1]
	_root.content_scale_aspect = kept[2]
	_root.content_scale_factor = kept[3]
	_root.oversampling_override = kept[4]
	for node: Node in others:
		node.process_mode = others[node]
	return why


func _resize(dim: Vector2i) -> void:
	_root.size = dim
	GameSettings.fill(_root)


func _open(at: Array) -> SideCardUI:
	var id: String = at[0]
	GameState.side_state[id].stage = at[1]
	GameState.side_state[id].found = at[3] if at.size() > 3 else 0
	var page: SideCardUI
	match id:
		RiverSpeedQuest.ID:
			page = preload("res://scripts/ui/river_page.gd").new()
		SpeedingQuest.ID:
			page = preload("res://scripts/ui/rover_dial.gd").new()
		_:
			page = SideCardUI.new()
			page.quest = id
			page.set_meta(&"spot", at[2])
			var rule: SideRules = SideCase.rules(id)
			page.describe = func(row: Dictionary) -> Dictionary: return rule.call(&"card", row)
	_dock.add_child(page)
	return page


func _host_of(page: SideCardUI) -> Control:
	return page._shell.panel.get_parent().get_parent() as Control


## The letters are made for the scale they are seen at, and finer where that is less than one pixel to a unit.
func _scale_problem(page: SideCardUI, key: Control) -> String:
	var host: Control = _host_of(page)
	var raster: float = _root.get_oversampling()
	if host.oversampling_with_scale == CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED:
		raster *= host.scale.y
	var on_screen: float = (_root.get_final_transform() * key.get_global_transform_with_canvas()).get_scale().y
	var least: float = on_screen * (PhoneZoom.FINE if host.has_meta(PhoneZoom.OWN_LETTERS) else 1.0)
	if not is_equal_approx(raster, least):
		return "Letters made at %.3f for a screen scale of %.3f, viewport override %.3f." % [raster, on_screen, _root.oversampling_override]
	return ""


func test_each_card_oversamples_and_releases_its_host() -> String:
	return await _on_phone(func() -> String:
		for at: Array in FORMS:
			var page: SideCardUI = _open(at)
			var host: Control = _host_of(page)
			var why: String = await PhonePages._until_the_phone_looks([page])
			var keys: Array[Control] = page._stops
			if why == "" and (keys.size() < 2 or is_equal_approx(host.scale.y, 1.0)):
				why = "Expected reachable keys on a scaled card."
			for key: Control in keys:
				if why != "":
					break
				why = _scale_problem(page, key)
				key.grab_focus()
				await _root.get_tree().process_frame
				await _root.get_tree().process_frame
				var pixels: Rect2 = _root.get_final_transform() * key.get_global_rect()
				if why == "" and (pixels.size.x < 47.99 or pixels.size.y < 47.99):
					why = "A key is only %s pixels." % pixels.size
				if why == "" and not Rect2(Vector2.ZERO, PHONE).grow(0.5).encloses(pixels):
					why = "The focused key is off screen at %s." % pixels
				if why == "" and page._scroll.is_ancestor_of(key) \
						and not page._scroll.get_global_rect().grow(0.5).encloses(key.get_global_rect()):
					why = "The focused key is clipped by the scroll panel."
			page._close.pressed.emit()
			await _root.get_tree().process_frame
			await _root.get_tree().process_frame
			if why != "":
				return "%s: %s" % [at[0], why]
			if is_instance_valid(host) or _root.oversampling_override != 0.0:
				return "%s left its host or the viewport override behind." % at[0]
		return "")


func test_phone_zoom_keeps_a_narrow_card_sharp() -> String:
	return await _on_phone(func() -> String:
		var page := SideCardUI.new()
		page._paper = {"title": "Paper", "text": "A line of words."}
		_dock.add_child(page)
		var why: String = await PhonePages._until_the_phone_looks([page])
		if why != "":
			return why
		if _zoom._host != _host_of(page) or _zoom._host.scale.y <= 1.0:
			return "PhoneZoom did not move the narrow card."
		why = _scale_problem(page, page._close)
		_resize(LAPTOP)
		await _root.get_tree().process_frame
		await _root.get_tree().process_frame
		if why == "" and (_zoom._on or _host_of(page).scale != Vector2.ONE):
			why = "The narrow card stayed zoomed when the window grew."
		if why == "" and _root.oversampling_override != 0.0:
			why = "The viewport override stayed when the window grew."
		return why if why != "" else _scale_problem(page, page._close))


## A laptop's window is not a phone, but the card makes itself larger there too.
func test_a_wide_card_is_sharp_in_a_laptop_window_and_plain_in_a_large_one() -> String:
	return await _on_phone(func() -> String:
		var page: SideCardUI = _open(FORMS[0])
		for dim: Vector2i in [LAPTOP, Vector2i(1920, 1080), LAPTOP]:
			_resize(dim)
			await PhonePages._until_the_phone_looks([page])
			await _root.get_tree().process_frame
			if dim == LAPTOP:
				var why: String = _scale_problem(page, page._close)
				if why != "":
					return why
			elif _root.oversampling_override != 0.0:
				return "A page that was sharp already is drawn in another way."
		page.free()
		await _root.get_tree().process_frame
		await _root.get_tree().process_frame
		return "" if _root.oversampling_override == 0.0 else "The viewport override leaked.")


func test_a_wide_card_suspends_a_legacy_viewport_override() -> String:
	return await _on_phone(func() -> String:
		var under := LegacyPage.new()
		_dock.add_child(under)
		var why: String = await PhonePages._until_the_phone_looks([under])
		if why != "" or _root.oversampling_override <= 0.0:
			return "The legacy page did not start zooming."
		var page: SideCardUI = _open(FORMS[0])
		why = await PhonePages._until_the_phone_looks([page])
		if why == "":
			why = _scale_problem(page, page._main_key)
		page.free()
		await PhonePages._until_the_phone_looks([under])
		if why == "" and (_zoom._host != under or _root.oversampling_override <= 0.0):
			why = "The page below did not get its zoom back."
		under.free()
		await _root.get_tree().process_frame
		await _root.get_tree().process_frame
		return why if why != "" or _root.oversampling_override == 0.0 else "The viewport override leaked.")


func _answer(_action: StringName, _args: Array) -> Dictionary:
	_replies += 1
	if _replies == 2:
		GameState.side_state[SunshineQuest.ID].stage = "why"
		GameState.side_changed.emit()
	return {"ok": true, "line": "Try recorded."}


func test_a_guest_key_moves_only_in_the_drawing_and_shows_the_answer() -> String:
	return await _on_phone(func() -> String:
		FarmCommands.guest = true
		FarmCommands.remote = _answer
		_replies = 0
		var page: SideCardUI = _open(FORMS[0])
		var why: String = await PhonePages._until_the_phone_looks([page])
		if why != "":
			return why
		var key: Button = page._main_key
		key.grab_focus()
		var at: Rect2 = key.get_global_rect()
		key.pressed.emit()
		var sink: float = key.offset_transform_position.y * key.get_screen_transform().get_scale().y
		if _replies != 1 or not is_equal_approx(sink, 2.0) or not at.is_equal_approx(key.get_global_rect()):
			return "The first press was delayed or moved the key's layout."
		if not key.has_meta(&"key_shake"):
			return "A free try that missed did not shake."
		page._hold_until = 0
		key.pressed.emit()
		if _replies != 2 or page._close.get_node_or_null(^"KeyGlow") == null:
			return "The accepted answer did not light the key on the new page."
		return "")
