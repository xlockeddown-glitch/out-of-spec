extends RefCounted
## Read the controls a player sees, including the faces Godot uses during a press.

var _tree: SceneTree = Engine.get_main_loop() as SceneTree
var _view: SkillsUI
var _who: String
var _port: SubViewport


func _run(check: Callable, scale: float = 1.0) -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var calm: bool = GameSettings.reduced_effects()
	_who = GameState.local_player_id
	GameState.player_skill_xp = {_who: {"driving": GameState.xp_for_level(64)}}
	GameState.skill_picks = {}
	_port = SubViewport.new()
	_port.size = Vector2i(1280, 720)
	_port.size_2d_override = Vector2i(Vector2(_port.size) / scale)
	_port.size_2d_override_stretch = true
	_port.disable_3d = true
	_tree.root.add_child(_port)
	_view = SkillsUI.new()
	_port.add_child(_view)
	_view.open()
	var result: Variant = await check.call()
	_port.free()
	GameSettings.set_reduced_effects(calm)
	var back: String = SaveGame.restore(saved)
	if not result is String:
		return "Skills check stopped early."
	return back if result == "" else result


func _face(control: Control, state: StringName = &"panel") -> StyleBoxFlat:
	return control.get_theme_stylebox(state) as StyleBoxFlat


func _contrast(ink: Color, background: Color) -> float:
	var a: float = ink.srgb_to_linear().get_luminance() + 0.05
	var b: float = background.srgb_to_linear().get_luminance() + 0.05
	return maxf(a, b) / minf(a, b)


func test_path_threads_and_pins() -> String:
	return await _run(_threads)


func _threads() -> String:
	_view._flip()
	var colors: Array[Color] = []
	for path: Dictionary in SkillPaths.book().paths:
		var track: SkillsUI.PathTrack = _view._tracks[path.name]
		var strip: StyleBoxFlat = _face(track.get_parent().get_parent() as Control)
		var thread := Color(path.color)
		if strip.border_color != thread or thread in colors or strip.bg_color in [NotebookPaper.PAPER, Color.WHITE]:
			return "%s needs its own strip and tinted card." % path.name
		colors.append(thread)
		var title := track.pin.get_parent().get_child(1) as Label
		if title.text != path.name or _contrast(title.get_theme_color(&"font_color"), strip.bg_color) < 4.5:
			return "Can't read %s on the tinted card." % path.name
		if track.path.shape != path.shape or track.stitch.bg_color != thread:
			return "Wrong stitches for %s." % path.pin
		if _contrast((track.pin.get_parent().get_child(2) as Label).get_theme_color(&"font_color"), strip.bg_color) < 4.5:
			return "Dim purpose on " + path.name
		for count: int in [0, 1, 2, 3, 4, 3]:
			GameState.skill_picks = {_who: path.steps.slice(0, count)}
			_view._refresh_paths()
			if track.stitch.draw_center != (count == 4):
				return "%s filled at the wrong time (%d)." % [path.pin, count]
	return "" if colors.size() == 6 else "Expected six path colors."


func test_line_stops_at_last_held_step() -> String:
	return await _run(_lines)


func _lines() -> String:
	_view._flip()
	for path: Dictionary in SkillPaths.book().paths:
		var track: SkillsUI.PathTrack = _view._tracks[path.name]
		var card: StyleBoxFlat = _face(track.card)
		if _contrast(track.line, card.bg_color) < 3.0 or not is_equal_approx(track.line.h, Color(path.color).h):
			return "The line of %s should show on its card, in its color." % path.name
		for count: int in range(5):
			GameState.skill_picks = {_who: path.steps.slice(0, count)}
			_view._refresh_paths()
			for i: int in path.steps.size():
				if (track.segment_color(i) == track.line) != (i < count):
					return "%s segment %d with %d held." % [path.name, i + 1, count]
	return ""


func test_selected_held_mark_and_step_contrast() -> String:
	return await _run(_steps)


func _steps() -> String:
	_view._flip()
	for path: Dictionary in SkillPaths.book().paths:
		for count: int in range(5):
			GameState.skill_picks = {_who: path.steps.slice(0, count)}
			_view._refresh_paths()
			for i: int in path.steps.size():
				var id: String = path.steps[i]
				var key: Button = _view._steps[id]
				_view._select(id)
				var normal: StyleBoxFlat = _face(key, &"normal")
				var ring := key.get_node("FocusRing") as Panel
				var mark := key.get_node("HeldMark") as Control
				if not ring.visible or _face(ring).draw_center or _face(ring).shadow_size > 0 or _face(ring).border_width_left == 0:
					return "No selection ring on " + id
				if mark.visible != (i < count):
					return "Selected step has the wrong held mark on " + id
				if i < count:
					if not key.text.contains("Held") or normal.bg_color != Color(path.color).lightened(0.5):
						return "Selected step lost its held mark or fill on " + id
				elif key.text.contains("Ready") != (i == count) or (normal.border_width_left > 1) != (i == count):
					return "Ready and later steps need different shapes and words on " + id
				if i == count and normal.border_color != (_view._tracks[path.name] as SkillsUI.PathTrack).line:
					return "Ready edge lost its thread on " + id
				for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
					var token: String = "font_color" if state == "normal" else "font_%s_color" % state
					var ink: Color = key.get_theme_color(token)
					var face: StyleBoxFlat = normal if state == "focus" else _face(key, state)
					if _contrast(ink, face.bg_color) < 4.5 or ink not in [PaperTheme.INK, PaperTheme.MUTED]:
						return "%s numbers need neutral, readable ink in %s with %d held." % [id, state, count]
	GameState.player_skill_xp = {}
	GameState.skill_picks = {}
	_view._refresh()
	for key: Button in _view._steps.values():
		if key.text.contains("Ready") or _face(key, &"normal").border_width_left > 1:
			return "An unaffordable step looks ready."
	return ""


func test_a_cards_ring_goes_around_its_words() -> String:
	return await _run(_card_ring)


func _card_ring() -> String:
	for ring: Node in _view._scroll.find_children("FocusRing", "Panel", true, false):
		var card := ring.get_parent() as PanelContainer
		if card == null:
			continue
		card.grab_focus()
		await _tree.process_frame
		await _tree.process_frame
		var line: StyleBoxFlat = _face(ring as Control)
		var around: Rect2 = (ring as Control).get_global_rect().grow_individual(line.expand_margin_left, line.expand_margin_top, line.expand_margin_right, line.expand_margin_bottom)
		if not (ring as Control).is_visible_in_tree() or not around.grow(-line.border_width_left).encloses((card.get_child(0) as Control).get_global_rect()):
			return "The ring lies on the words of a card."
		return ""
	return "test setup: no skill card with a ring"


func test_steps_keep_their_capitals() -> String:
	return await _run(func() -> String:
		_view._flip()
		for row: Array in [["trade_sell_", "5 % more Trading XP for selling"], ["suit_wear", "6 % less suit wear when mining"],
				["sweet", "6 % wider band in Zero and Hold"]]:
			if (_view._steps[row[0]] as Button).text.get_slice("\n", 1) != row[1]:
				return "%s says %s." % [row[0], _view._steps[row[0]].text]
		return "")


func test_glow_only_after_own_take() -> String:
	return await _run(_glow)


func _glow() -> String:
	GameSettings.set_reduced_effects(false)
	_view._flip()
	var track: SkillsUI.PathTrack = _view._tracks["Calibration"]
	GameState.skill_picks = {"player_2": ["as_left_residual"]}
	GameState.skill_picks_changed.emit()
	_view._process(0.01)
	if track.pulse != 0:
		return "Opening or a friend's step flashed."
	await _view._choose()
	_view._process(0.01)
	if track.pulse <= 0 or _view._action.disabled:
		return "Take should flash and leave Give back ready."
	track._process(0.4)
	_view._refresh()
	if track.pulse != 0:
		return "Refresh replayed a finished flash."
	_view._select("sweet")
	await _view._choose()
	_view._process(0.01)
	if track.pulse <= 0:
		return "Second Take did not flash."
	await _view._choose()
	_view._process(0.01)
	if track.pulse != 0 or GameState.skill_picks.get(_who, []) != ["as_left_residual"]:
		return "Give back failed during the flash."
	GameSettings.set_reduced_effects(true)
	await _view._choose()
	_view._process(0.01)
	if track.count != 2 or track.pulse != 0:
		return "Reduced effects should show the step without a flash."
	GameSettings.set_reduced_effects(false)
	_view.close()
	_view.open()
	_view._flip()
	if track.pulse != 0:
		return "Reopening flashed."
	GameState.skill_picks[_who].append("bench_time")
	GameState.skill_picks_changed.emit()
	_view._process(0.01)
	return "" if track.pulse == 0 and track.count == 3 else "A background refresh flashed or missed a step."


## "" when PATHS is the main key just when `wanted`, both by its mark and by the face it draws.
func _paths_is_main(wanted: bool) -> String:
	if FieldPanel.is_primary(_view._page) != wanted:
		return "PATHS should be marked as the main key only with points to spend."
	var main := _view.get_theme_stylebox(&"normal", ScopeTheme.MAIN_KEY) as StyleBoxFlat
	if (_face(_view._page, &"normal").bg_color == main.bg_color) != wanted:
		return "PATHS should draw the main key's face only with points to spend."
	return ""


## The color of the paper the page's own words stand on.
func _sheet() -> Color:
	return _face(_view._panel).bg_color


func test_group_colors_and_level_bars() -> String:
	return await _run(_groups)


func _groups() -> String:
	var seen: Dictionary[Color, String] = {}
	for id: String in _view._cards:
		var group: String = "Lab" if id == SkillsUI.LAB else GameState.skill_group(id)
		var thread: Color = ScopeTheme.SKILL_GROUPS[group]
		var card: PanelContainer = _view._cards[id]
		var heading := _view._rows.get_node("Group_" + group.replace(" ", "_")) as Label
		var bar := card.get_child(0).get_node("LevelBar") as ProgressBar
		if bar.focus_mode != Control.FOCUS_NONE or bar.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			return "Level bar intercepted input on " + id
		var pictures: Array[Node] = heading.find_children("*", "Control", false, false).filter(func(child: Node) -> bool: return child is PaperSticker)
		if seen.get(thread, group) != group or pictures.size() != 1 or not is_equal_approx((pictures[0] as PaperSticker)._colour.h, thread.h):
			return "Missing or shared heading picture or color for " + group
		seen[thread] = group
		if _face(card).border_color != thread or _face(bar, &"fill").bg_color != thread:
			return "Strip and level bar should match " + group
		if _contrast(heading.get_theme_color(&"font_color"), _face(_view._scroll.get_parent() as Control).bg_color) < 4.5:
			return "Dim group heading for " + group
		for child: Node in card.get_child(0).get_children():
			if child is Label and _contrast(child.get_theme_color(&"font_color"), _face(card).bg_color) < 4.5:
				return "Dim skill text on " + id
	if seen.size() != 6:
		return "Expected six groups."
	if _paths_is_main(true) != "":
		return _paths_is_main(true)
	var words: Node = _view._cards["calibration"].get_child(0)
	var meter := words.get_node("LevelBar") as ProgressBar
	var top: int = GameState.xp_for_level(GameState.max_skill_level())
	var third: int = GameState.xp_for_level(3)
	var cases: Dictionary[int, float] = {0: 0.0, 25: 0.5, third: 0.0,
		third + 30: 30.0 / (GameState.xp_for_level(4) - third), top: 1.0}
	for xp: int in cases:
		GameState.player_skill_xp = {_who: {"calibration": xp}}
		_view._refresh()
		if not is_equal_approx(meter.ratio, cases[xp]) or (words.get_child(0) as Label).text.contains("top level") != (xp == top):
			return "Wrong bar or top level text at %d XP." % xp
		if _paths_is_main(xp == top) != "":
			return "At %d XP: %s" % [xp, _paths_is_main(xp == top)]
		var chip: StyleBoxFlat = _face(_view._points, &"normal")
		if (chip.bg_color == PaperTheme.HONEY) != (xp == top):
			return "The points chip should light up only with points to spend."
		if _contrast(_view._points.get_theme_color(&"font_color"), chip.bg_color) < 4.5:
			return "Unreadable points chip."
		if _contrast(_view._total_label.get_theme_color(&"font_color"), _sheet()) < 4.5:
			return "Unreadable total level."
		for state: String in ["normal", "pressed", "hover", "focus"]:
			var token: String = "font_color" if state == "normal" else "font_%s_color" % state
			var bg: StyleBoxFlat = _face(_view._page, &"normal" if state == "focus" else state)
			if _contrast(_view._page.get_theme_color(token), bg.bg_color) < 4.5:
				return "Unreadable PATHS in " + state
	return ""


func test_both_pages_fit() -> String:
	for scale: float in [1.0, 1.15, 1.25]:
		var issue: String = await _run(_fit, scale)
		if issue != "":
			return "%s at %s" % [issue, scale]
	return ""


func _fit() -> String:
	_view._lay_out(_view._cards.size())
	GameState.skill_picks = {_who: SkillPaths.book().paths[0].steps.duplicate()}
	for page: Control in [_view._rows, _view._paths]:
		if page == _view._paths:
			_view._flip()
		await _tree.process_frame
		await _tree.process_frame
		var shell := _view._scroll.get_parent().get_parent().get_parent() as Control
		if not _view.get_viewport_rect().grow(1).encloses(shell.get_global_rect()):
			return "Shell outside viewport %s in %s" % [shell.get_global_rect(), _view.get_viewport_rect()]
		if page.size.x > _view._scroll.size.x:
			return "Page too wide."
		if page == _view._paths:
			for track: SkillsUI.PathTrack in _view._tracks.values():
				if track.ends.size() != 4:
					return "Missing step connections."
				for i: int in track.keys.size():
					var key: Button = track.keys[i]
					if absf(track.ends[i].x - key.get_rect().get_center().x) > 1:
						return "Line missed " + key.text
					if key.size.y > 115:
						return "Tall step " + key.text
					for art: Control in [key.get_node("HeldMark"), key.get_node("FocusRing"), track, track.pin]:
						if art.focus_mode != Control.FOCUS_NONE or art.mouse_filter != Control.MOUSE_FILTER_IGNORE:
							return "Decoration caught input."
		for child: Control in page.find_children("*", "Control", true, false):
			if not child.is_visible_in_tree():
				continue
			if child.size.y + 1 < child.get_combined_minimum_size().y or child.size.x + 1 < child.get_combined_minimum_size().x:
				return "Clipped %s" % child.get_path()
			if child is Label and child.get_visible_line_count() < child.get_line_count():
				return "Clipped label " + child.text
	return ""


func test_focus_shows_the_whole_path() -> String:
	return await _run(_whole_path, 1.25)


## Walk up from the last path, as a pad does. The path's name must come along with its step.
func _whole_path() -> String:
	_view._flip()
	await _tree.process_frame
	await _tree.process_frame
	var tracks: Array = _view._tracks.values()
	tracks.reverse()
	for track: SkillsUI.PathTrack in tracks:
		track.keys[0].grab_focus()
		await _tree.process_frame
		await _tree.process_frame
		var window: Rect2 = _view._scroll.get_global_rect().grow(1)
		if track.card.size.y > window.size.y:
			return "A path is taller than the list."
		if not window.encloses(track.card.get_global_rect()):
			return "%s is cut off: %s in %s" % [track.path.name, track.card.get_global_rect(), window]
	return ""


func test_held_words_clear_the_check_mark() -> String:
	return await _run(_clear_mark, 1.25)


func _clear_mark() -> String:
	_view._flip()
	GameState.skill_picks = {_who: SkillPaths.book().paths[0].steps.duplicate()}
	_view._refresh_paths()
	for id: String in SkillPaths.book().paths[0].steps:
		var key: Button = _view._steps[id]
		var mark := key.get_node("HeldMark") as Control
		if key.get_theme_stylebox(&"normal").content_margin_right < -mark.offset_left:
			return "Words can run under the mark on " + id
	return ""
