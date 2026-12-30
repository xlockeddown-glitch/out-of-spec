class_name UmbraCalendar
extends VBoxContainer
## The eclipse calendar on the field phone (slice 567): the coming passes with day, hour, number and
## where the shadow's middle goes, signed by those who set the flag. It only shows; UmbraEdge knows.
## The words it needs are in data/umbra.json, "edge/calendar".

var _shown: String = ""
var _until: float = 0.0
var _make_label: Callable  # The phone's own: (text, muted) -> Label


func _init(make_label: Callable) -> void:
	name = "UmbraCalendar"
	_make_label = make_label
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameState.umbra_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)


static func words(key: String) -> String:
	return UmbraEdge.line("calendar/" + key)


static func lines(farm: Node, days: float) -> Array[String]:
	var out: Array[String] = []
	if not UmbraEdge.has_calendar(farm):
		return out
	for row: Dictionary in UmbraEdge.calendar(days, int(UmbraEdge.num("rows"))):
		out.append("%s   ·   %s\n%s" % [words("row").format(row), words("pass").format({"pass": SP811.integer(row.pass)}), row.side])
	return out


func _ready() -> void:
	refresh()


func _process(delta: float) -> void:
	_until -= delta
	if _until <= 0.0:
		_until = UmbraMeters.num("look_every_s")
		refresh()


## The card round this column hides with it.
func refresh() -> void:
	var rows: Array[String] = lines(GameState, GameClock.elapsed_days)
	var by: String = UmbraEdge.signed_by(GameState) if not rows.is_empty() else ""
	var key: String = "\n".join(rows) + by
	if get_parent() is Control:
		var frame: Control = get_parent().get_parent() as Control
		if frame != null:
			frame.visible = not rows.is_empty()
	if key == _shown:
		return
	_shown = key
	for old: Node in get_children():
		remove_child(old)
		old.queue_free()
	if rows.is_empty():
		return
	add_child(_make_label.call(words("where"), true))
	for row: String in rows:
		add_child(_make_label.call(row, false))
	add_child(_make_label.call(PlayerText.glue(by), false))
	add_child(_make_label.call(words("lin"), true))
