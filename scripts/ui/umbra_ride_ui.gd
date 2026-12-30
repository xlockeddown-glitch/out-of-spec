class_name UmbraRideUI
extends UmbraPage
## The page of the Society's rover (slice 565): where to? Three stones, the flag once it is set, and Close. It only asks; the
## farm sends the command (`ride`), so the answer can change the scene.

var _ride: Callable
var _outs: Dictionary[int, Label] = {}
var _gone: bool = false


func _init(ride: Callable) -> void:
	_ride = ride


static func open_for(from: Node, ride: Callable) -> bool:
	return _open(UmbraRideUI.new(ride), from)


func _spot() -> Vector2:
	return UmbraStone.stand_spot()


func _harmless() -> Button:
	return _buttons["close"]


func _build(column: VBoxContainer) -> void:
	# The press that opened the page must not close it again.
	_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	_text(column, UmbraStone.line("title"), _layout.title)
	for post: int in UmbraStone.ID:
		var row: HBoxContainer = _row(column)
		_button(row, "stone_%d" % post, _named(post), _go.bind(post))
		_buttons["stone_%d" % post].visible = post != UmbraSky.FLAG
		if post != UmbraSky.FLAG:
			_outs[post] = _text(row, "")


static func _named(post: int) -> String:
	return UmbraStone.line("stone").format({ "name": UmbraStone.word(post, "place"), "km": SP811.integer(UmbraStone.km(post)) })


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(_layout.ride_width, get_viewport().get_visible_rect().size.x - _layout.inset)


func _refresh() -> void:
	# A friend may set the flag while this page is open.
	var flag: Button = _buttons["stone_%d" % UmbraSky.FLAG]
	flag.visible = UmbraEdge.is_set(GameState)
	flag.text = PlayerText.glue(_named(UmbraSky.FLAG))
	for post: int in _outs:
		var out: bool = int(GameState.umbra_state["out"]) & (1 << post) != 0
		_outs[post].text = PlayerText.glue(UmbraStone.line("is_out").format({ "letter": UmbraStone.word(post, "meter") })) if out else ""


## The page goes from sight at once, but takes every press a little longer: the second half of a
## double press must not land on the farm.
func _go(post: int) -> void:
	if _closing or Time.get_ticks_msec() < _hold_until:
		return
	_closing = true
	_gone = true
	_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	(get_child(0) as ColorRect).color = Color.TRANSPARENT
	_panel.hide()
	_ride.call(post)


func _process(delta: float) -> void:
	super(delta)
	if _gone and Time.get_ticks_msec() >= _hold_until:
		_gone = false
		queue_free()
