extends SideCardUI
## Rick's page about the river (slice 1212). In the middle of it the player tries out two speeds until they
## fit both times, so its keys change the picture and nothing is typed.

var from: Node


func _init() -> void:
	quest = RiverSpeedQuest.ID
	describe = _card


func _card(row: Dictionary) -> Dictionary:
	var card: Dictionary = RiverSpeedQuest.card(row)
	var extra: Dictionary = {}
	if row.stage == "sums":
		for nudge: Array in [["boat_down", -1, 0], ["boat_up", 1, 0], ["river_down", 0, -1], ["river_up", 0, 1]]:
			extra[RiverSpeedQuest.line(nudge[0])] = func(page: Node) -> void:
				RiverSpeedQuest.nudge(nudge[1], nudge[2])
				page.redraw()
	extra[RiverSpeedQuest.line("other")] = RiverSpeedQuest.chat.bind(from)
	card.extra = extra
	return card


func redraw() -> void:
	for section: Node in _lines.get_parent().get_children():
		if section.has_method(&"show_speeds"):
			section.show_speeds()


## Less room beside the words, so that none of them breaks on a phone.
static func _slim(key: Control) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box: StyleBox = key.get_theme_stylebox(state).duplicate()
		box.content_margin_left = 6.0
		box.content_margin_right = 6.0
		key.add_theme_stylebox_override(state, box)


## The keys for the two speeds stand side by side, over the one that answers.
func _refresh() -> void:
	super()
	if GameState.side_state[quest].stage != "sums" or _actions.has_node("Speeds"):
		return
	var held: Control = get_viewport().gui_get_focus_owner()
	var grid := GridContainer.new()
	grid.name = "Speeds"
	grid.columns = 2
	_actions.add_child(grid)
	_actions.move_child(grid, 0)
	var keys: Array[Control] = []
	for i: int in range(2, 6):
		keys.append(_stops[i])
	for key: Control in keys:
		key.reparent(grid)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_slim(key)
	# Close, the four speeds, the answer and the other talk: the order that the page shows.
	_stops.assign([_stops[0]] + keys + [_stops[1]] + _stops.slice(6))
	(held if held in _stops and held != _close else keys[0]).grab_focus()
