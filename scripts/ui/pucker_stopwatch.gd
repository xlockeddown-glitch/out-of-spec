class_name PuckerStopwatch
extends CanvasLayer
## Slice 483: the short count after a stream at Pucker Lake is measured. The host already has
## the measurement, so this is only a show: minutes run by in two seconds, or the meter settles,
## and then the reading comes as a phone message. It takes no input and blocks nothing.
## Sizes and seconds are [PLACEHOLDER].

const GROUP: StringName = &"pucker_stopwatch"
const COUNT_S: float = 2.0
## The meter starts from here: what it reads in the bottle it was kept in.
const REST_PH: float = 7.0

var _job: String
var _id: String
var _spent: float = 0.0
var _panel := PanelContainer.new()
var _clock: Label
var _bar := ProgressBar.new()


## Starts the count for a stream just measured. One at a time.
static func play(from: Node, job: String, id: String) -> void:
	if not from.is_inside_tree() or running(from.get_tree()):
		return
	var watch := PuckerStopwatch.new()
	watch._job = job
	watch._id = id
	from.add_child(watch)


static func running(tree: SceneTree) -> bool:
	return tree.get_first_node_in_group(GROUP) != null


## What it shows when `part` (0..1) of the count has gone by.
static func shown(job: String, id: String, part: float) -> String:
	if job == "ph":
		var ph: float = PuckerCase.stream_ph(id)
		return "pH " + SP811.number(lerpf(REST_PH, ph, 1.0 - pow(1.0 - part, 3.0)), 1)
	var seconds: int = roundi(PuckerCase.bucket_minutes(id) * 60.0 * part)
	return PuckerCase.line("clock").format({"m": SP811.integer(seconds / 60), "s": "%02d" % (seconds % 60)})


func _ready() -> void:
	add_to_group(GROUP)
	layer = 40
	_panel.theme = ScopeTheme.theme()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PuckerBenchUI.PAPER, ScopeTheme.ENAMEL_LIP, 4, 14, 16))
	add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	for size: int in [PuckerBenchUI.SMALL, 40]:
		_clock = PlanBoardUI._label(PuckerCase.line("count_" + _job), ScopeTheme.CARD_INK, size)
		_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
		_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(_clock)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(320, 18)
	column.add_child(_bar)
	_show(0.0)


func _show(part: float) -> void:
	_clock.text = PlayerText.glue(shown(_job, _id, part))
	_bar.value = part
	_panel.reset_size()
	var extent: Vector2 = get_viewport().get_visible_rect().size
	_panel.position = Vector2((extent.x - _panel.size.x) * 0.5, extent.y * 0.6)


func _process(delta: float) -> void:
	_spent += delta
	_show(minf(1.0, _spent / COUNT_S))
	if _spent >= COUNT_S:
		set_process(false)
		GameState.phone_message.emit(PuckerCase.reading_line(_job, _id))
		queue_free()
