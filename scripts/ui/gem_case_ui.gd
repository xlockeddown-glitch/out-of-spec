class_name GemCaseUI
extends GemScreen
## The collection and the pouch share a page. The two cards sent to the host
## are the ones shown when the player chose a stone.

const GROUP := &"gem_case_screen"
const SEARCH := {
	"ruby": "Look for rubies in the mine.",
	"star_sapphire": "Look for star sapphires in the ice caves.",
	"emerald": "Look for emeralds along the river.",
	"opal": "Look for black opals in the ice caves.",
	"alexandrite": "Look for alexandrite in the lava tubes.",
	"watermelon_tourmaline": "Look for watermelon tourmaline along the river.",
	"cats_eye": "Look for these when you dig on the farm.",
	"peridot": "Look for peridot in the lava tubes.",
}

var _ids: Array = Gems.data().gems.keys()
var _view := GemCaseView.new()
var _grid := GridContainer.new()
var _count: Label
var _name: Label
var _details: Label
var _choice: Label
var _previous: Button
var _next: Button
var _put: Button
var _take: Button
var _options: Array[Dictionary] = []
var _option := 0
var _displayed := ""
## A gem is in the window, so the line under it says how to turn it.
var _shows_gem := false


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return true, func() -> Node: return GemCaseUI.new())


func _ready() -> void:
	_index = maxi(0, _ids.find_custom(func(id: String) -> bool: return not GemCase.stone(GameState, id).is_empty()))
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build(GROUP, "Gem case", [], 0, 680)
	_close.custom_minimum_size.x = KEY_H
	_chart.add_theme_constant_override(&"separation", 10)
	_fallback().grab_focus()


func _center(parent: Control, pixels: int, color: Color = INK) -> Label:
	var label := _text(parent, "", color, pixels)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _build_middle(body: Control) -> void:
	var left := VBoxContainer.new()
	body.add_child(left)
	left.add_child(_view)
	_name = _center(left, 32, NotebookPaper.CLOTH_DARK)
	_details = _center(left, BODY)
	_details.custom_minimum_size.y = 86
	_count = _center(_chart, 30, NotebookPaper.CLOTH_DARK)
	_grid.columns = 7
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 8)
	_chart.add_child(_grid)
	for i: int in _ids.size():
		var id: String = _ids[i]
		var button := _button(_grid, "gem:" + id, "", _pick.bind(i))
		button.custom_minimum_size = Vector2(82, 92)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.accessibility_name = Gems.data().gems[id].name
		button.toggle_mode = true
		Art.paint(button, GemCaseView.velvet, 3)
		var ring := ScopeTheme.box(Color.TRANSPARENT, GemCaseView.BRASS, 5, 14, 0)
		ring.draw_center = false
		button.add_theme_stylebox_override(&"focus", ring)
		var art := Gems.thumbnail({"named": id, "cut_grade": 100}, 0)
		button.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art.offset_left = 7
		art.offset_right = -7
		art.offset_top = 7
		art.offset_bottom = -7
	var choose := HBoxContainer.new()
	choose.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chart.add_child(choose)
	_previous = _button(choose, "previous", "Previous", _cycle.bind(-1))
	_choice = _center(choose, 23)
	_choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next = _button(choose, "next", "Next", _cycle.bind(1))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 12)
	_chart.add_child(actions)
	_put = _button(actions, "put", "Put it in the case", _put_in)
	_take = _button(actions, "take", "Take it back", _take_out)
	for button: Button in [_put, _take, _previous, _next]:
		button.custom_minimum_size.x = KEY_H
		button.add_theme_color_override(&"font_disabled_color", INK.lightened(0.25))
		button.add_theme_stylebox_override(&"disabled", ScopeTheme.box(NotebookPaper.PAPER_EDGE, NotebookPaper.PAPER_EDGE, 2, 14, 5))
	_put.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_take.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _list_stones() -> void:
	_said = ""
	_stones.assign(_grid.get_children())
	_options.clear()
	for row: Dictionary in Gems.pouch(GameState, GameState.local_player_id):
		if row.gem == _ids[_index] and row.has("cut_tenths"):
			_options.append(row)
	_option = maxi(0, _options.find_custom(func(row: Dictionary) -> bool: return Gems.stamp(row) == _seen))
	_seen = "" if _options.is_empty() else Gems.stamp(_options[_option])
	var filled := 0
	for i: int in _ids.size():
		var occupied := not GemCase.stone(GameState, _ids[i]).is_empty()
		filled += int(occupied)
		var art := _stones[i].get_child(0) as TextureRect
		art.modulate = Color.WHITE if occupied else Color(ScopeTheme.GLASS_DEEP.darkened(0.8), 0.55)
		_stones[i].set_pressed_no_signal(i == _index)
	_count.text = "%d of %d gems %s in the case." % [filled, _ids.size(), "is" if filled == 1 else "are"]
	var gem: String = _ids[_index]
	var shown := GemCase.stone(GameState, gem)
	_displayed = "" if shown.is_empty() else Gems.stamp(shown)
	_view.display(gem, not shown.is_empty())
	_name.text = Gems.data().gems[gem].name
	if shown.is_empty():
		_details.text = Gems.data().gems[gem].get("home", SEARCH.get(gem, ""))
	else:
		_details.text = "It weighs %s carats. Its clarity is %d out of 1000.\n%s put it here. It was found on day %d." % [
			_weight(shown), shown.clarity, GameState.performer_name(shown.by), shown.day]


static func _weight(row: Dictionary) -> String:
	return SP811.number(Gems.tenths(row) / 10.0, 1)


func _pick(index: int) -> void:
	if _busy or _closing:
		return
	_index = index
	_seen = ""
	_refresh()
	if _displayed != "":
		_view.grab_focus()


func _cycle(by: int) -> void:
	if _busy or _options.is_empty():
		return
	_option = posmod(_option + by, _options.size())
	_seen = Gems.stamp(_options[_option])
	_changed()


func _update() -> void:
	var who := GameState.local_player_id
	var shown := GemCase.stone(GameState, _ids[_index])
	var owner := GemCase.owner_problem(GameState, who, shown)
	var reason := GemCase.take_problem(GameState, who, shown)
	_previous.visible = _options.size() > 1
	_next.visible = _previous.visible
	if _options.is_empty():
		_choice.text = "You need a cut %s in your pouch." % _name.text.to_lower()
	else:
		var row := _options[_option]
		var picked := "You have one cut %s in your pouch." % _name.text.to_lower()
		if _options.size() > 1:
			picked = "You chose stone %d of %d from your pouch." % [_option + 1, _options.size()]
		_choice.text = "%s\nIt weighs %s carats and is worth %s CR." % [picked, _weight(row), SP811.integer(Gems.price(row))]
	_put.text = "Put it in the case" if shown.is_empty() else "Swap the stones"
	_put.disabled = _busy or owner != "" or _options.is_empty()
	_take.text = "Take the stone" if shown.get("by", who) != who else "Take it back"
	_take.disabled = _busy or reason != ""
	var focused := get_viewport().gui_get_focus_owner()
	if not _busy and (focused == null or (_panel.is_ancestor_of(focused) and not focused in _stops())):
		_fallback().grab_focus()
	_message.text = _said if _said != "" else reason
	_message.visible = _message.text != "" or _busy
	_shows_gem = not shown.is_empty()
	_calibrated.text = turn_words() if _shows_gem else "Choose a cushion to see which gem goes there."


## How to turn the gem shown, for the device in use.
static func turn_words() -> String:
	if Controls.shown_pad():
		return "Turn the gem with the right stick."
	return "Drag the gem to turn it. With the gem selected, use the left and right arrows."


func _put_in() -> void:
	if _put.disabled:
		return
	var reply: Variant = await _ask(&"gem_case_put", [_seen])
	if reply != null:
		_tell(reply)


func _take_out() -> void:
	if _take.disabled:
		return
	var reply: Variant = await _ask(&"gem_case_take", [_ids[_index], _displayed])
	if reply != null:
		_tell(reply)


func _fallback() -> Control:
	return _stones[_index]


func _stops() -> Array[Control]:
	var stops: Array[Control] = []
	stops.append_array(_stones)
	if _displayed != "":
		stops.append(_view)
	for button: Button in [_previous, _next, _put, _take, _close]:
		if button.visible and not button.disabled:
			stops.append(button)
	return stops


func _knob() -> Control:
	return _view


func _step(by: int) -> void:
	_view.turn(Vector2(by * 0.09, 0))


func _go(from: Control, push: Vector2i) -> void:
	if from == _view:
		_fallback().grab_focus()
	else:
		super(from, push)


func _accept(focused: Control) -> void:
	if focused == _view:
		_fallback().grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		_view.stick[event.axis - JOY_AXIS_RIGHT_X] = event.axis_value
		get_viewport().set_input_as_handled()
	else:
		super(event)


func _process(delta: float) -> void:
	if not _here():
		close()
	elif not _closing:
		_run(delta)
		if _shows_gem:
			_calibrated.text = turn_words()  # The player may change device with the page open.
