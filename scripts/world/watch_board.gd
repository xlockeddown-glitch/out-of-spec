class_name WatchBoard
extends Node3D
## Small billboard labels over the places where other players are at a mini-game:
## "SAM  [####----]" while they play and "SAM  FINE" when the grade lands, then it
## fades. Display only (CoopWatch has the data). A scene hands it the places it has:
## a place this screen has no node for shows nothing, and nobody sees their own.

## The label's text size in metres a pixel: the dome's, and the farm's for a viewer
## that is metres off [PLACEHOLDER].
const DOME_PIXEL: float = 0.004
const FARM_PIXEL: float = 0.012
## The last of the grade's time it fades in.
const FADE_MS: int = 1000
## Others at the same place stack this far apart, in labels.
const STACK: float = 1.2

## Place -> [node the label hangs over, height above it in metres, pixel size].
var places: Dictionary = {}
## Optional callback (player_id: String) -> Node3D for hanging CoopWatch.ROVER labels
## over that player's own rover on the farm.
var rover_for_player: Callable

## Player -> its Label3D, kept and reused.
var _labels: Dictionary = {}
## Player -> [the text shown, when the grade first showed (ms) or 0].
var _shown: Dictionary = {}


func _ready() -> void:
	top_level = true


## `with_places`: place -> [node, height, pixel size].
func setup(with_places: Dictionary) -> void:
	places = with_places


func _process(_delta: float) -> void:
	if CoopWatch.entries.is_empty() and _labels.is_empty():
		return
	var own: String = GameState.local_player_id
	var now: int = Time.get_ticks_msec()
	var at_place: Dictionary = {}
	for player_id: String in CoopWatch.entries:
		var entry: Array = CoopWatch.entries[player_id]
		if player_id == own or not places.has(entry[1]) or not is_instance_valid(places[entry[1]][0]):
			continue
		var spot: Array = places[entry[1]]
		var stack: int = at_place.get(entry[1], 0)
		at_place[entry[1]] = stack + 1
		var label: Label3D = _label_for(player_id, spot[2])
		# A label follows its node (the rover moves) with no new objects.
		var node: Node3D = spot[0]
		if entry[1] == CoopWatch.ROVER and rover_for_player.is_valid():
			var own_node: Variant = rover_for_player.call(player_id)
			if own_node is Node3D and is_instance_valid(own_node):
				node = own_node as Node3D
		label.global_position = node.global_position + Vector3(0.0, float(spot[1]) + stack * STACK * float(spot[2]) * 36.0, 0.0)
		_show(player_id, label, entry, now)
	for player_id: String in _labels.keys():
		var gone: bool = not CoopWatch.entries.has(player_id) or player_id == own
		if not gone:
			var entry: Array = CoopWatch.entries[player_id]
			gone = not places.has(entry[1]) or not is_instance_valid(places[entry[1]][0])
		if gone:
			_labels[player_id].queue_free()
			_labels.erase(player_id)
			_shown.erase(player_id)


## The text only changes when the entry did, and only a grade changes the colour.
func _show(player_id: String, label: Label3D, entry: Array, now: int) -> void:
	var shown: Array = _shown.get(player_id, ["", 0])
	var text: String = CoopWatch.label_text(CoopUI.player_name(player_id), entry)
	if text != shown[0]:
		var graded: bool = entry[3] != ""
		label.text = text
		label.modulate = _color(entry)
		label.outline_modulate = Color(0, 0, 0, 1)
		shown = [text, now if graded else 0]
		_shown[player_id] = shown
	if shown[1] != 0:
		var left: int = CoopWatch.CLEAR_MS - (now - int(shown[1]))
		if left >= FADE_MS:
			return
		var color: Color = _color(entry)
		color.a = clampf(float(left) / FADE_MS, 0.0, 1.0)
		label.modulate = color
		label.outline_modulate = Color(0, 0, 0, color.a)


static func _color(entry: Array) -> Color:
	if entry[3] == "":
		return ScopeTheme.TEAL
	return ScopeTheme.INK_MUTED if entry[3] == CoopWatch.SKIPPED_TEXT else ScopeTheme.GOLD


func _label_for(player_id: String, pixel: float) -> Label3D:
	if _labels.has(player_id):
		return _labels[player_id]
	var label := Label3D.new()
	label.pixel_size = pixel
	label.font_size = 36
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# Over what is in front, as the lab's labels are, so it reads.
	label.no_depth_test = true
	label.render_priority = 1
	label.outline_render_priority = 0
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 1)
	add_child(label)
	_labels[player_id] = label
	return label
