class_name SwingWatch
extends CanvasLayer
## The stopwatch for "Ten Swings" (slice 1031). It lies over the circus room while the player walks
## around freely and decides when to start and when to stop. It runs on the same clock as the swing in
## the room, so a dropped frame costs nobody a tenth.
##
## A stop sends the reading to the host, who says what it was. CircusTankRoom opens and closes this.
## RopeWatch is the same stopwatch for the quest after this one. GusWatch and CutWatch belong to the
## quest after that, RopeCutWatch and LanternWatch to the one with the lanterns, and PlankWatch and
## CatchWatch to the last one.

## The player has read what the last reading made, and the page should come back.
signal finished
signal put_away

const READ_S: float = 3.2
const CHAT_S: float = 5.0
## A watch that was forgotten still sends a time.
const LONGEST_S: float = 9999.0
const KEY := Vector2(170, 64)

var room: CircusTankRoom
var running: bool = false
var seconds: float = 0.0
var start_stop: Button
var away: Button
var _clock: Label
var _caption: Label
var _stage: String
var _talk: Array
var _busy: bool = false
var _leaving_s: float = 0.0
## Seconds for which the caption keeps what was said before it names the job again.
var _said_s: float = 0.0
## Whether the walker stood still already before this one held it.
var _blocked: bool = false
var _held_until: int = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS


func _ready() -> void:
	layer = 60
	if holds_still():
		_blocked = RoverController.input_blocked
		RoverController.input_blocked = true
	_stage = _row().stage
	_talk = _chat_plan()
	var plate := PanelContainer.new()
	plate.theme = ScopeTheme.theme()
	var box: StyleBox = ScopeTheme.chip_box(ScopeTheme.GLASS_LINE)
	box.set_content_margin_all(12)
	plate.add_theme_stylebox_override(&"panel", box)
	plate.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(plate)
	if holds_still():
		plate.add_to_group(QuestsUI.MODAL_GROUP)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 16)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	plate.add_child(column)
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override(&"separation", 14)
	column.add_child(keys)
	_clock = ScopeTheme.label("", ScopeTheme.AMBER, size_for(44))
	_clock.autowrap_mode = TextServer.AUTOWRAP_OFF
	_clock.custom_minimum_size.x = size_for(160)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	keys.add_child(_clock)
	start_stop = _key(keys, press)
	away = _key(keys, put_away.emit)
	away.text = "%s  %s" % [Controls.prompt(&"ui_cancel"), TenSwingsQuest.line("watch_away")]
	_caption = ScopeTheme.label("", ScopeTheme.INK, size_for(20))
	_caption.custom_minimum_size = Vector2(size_for(620), size_for(54))
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_caption)
	_show()


## Words and widths are larger on a phone, where the whole screen is only 390 pixels high.
static func size_for(units: float) -> int:
	return roundi(units * (1.9 if PhoneZoom.is_small() else 1.0))


## The keys never hold the focus: Space is still a hop, and the walker keeps the arrow keys.
func _key(parent: Control, on_press: Callable) -> Button:
	var key: Button = ScopeTheme.button("", size_for(24))
	key.custom_minimum_size = Vector2(size_for(KEY.x), maxf(KEY.y, PhoneZoom.key_height()))
	key.focus_mode = Control.FOCUS_NONE
	key.pressed.connect(on_press)
	parent.add_child(key)
	return key


func _exit_tree() -> void:
	if holds_still():
		RoverController.input_blocked = _blocked


## Whether the player can't walk meanwhile, because they lie on the plank or hang from the bar.
func holds_still() -> bool:
	return false


func quest() -> String:
	return TenSwingsQuest.ID


## What there is to time now.
func job() -> String:
	return TenSwingsQuest.job(_row())


## [seconds, words] said while a long timing runs.
func _chat_plan() -> Array:
	return TenSwingsQuest.chat(_stage)


## How long one swing takes, if Flip should count along, or 0.
func _aloud_s() -> float:
	return TenSwingsQuest.swing_s() if _row().found & TenSwingsQuest.HELP else 0.0


## What Zaza reads when she takes the time.
func _zaza_s() -> float:
	return TenSwingsQuest.zaza_s(_row(), TenSwingsQuest.warm_s(GameState))


## Whether the watch can't be started yet.
func _held_up() -> bool:
	return false


func _row() -> Dictionary:
	return GameState.side_state[quest()]


## Whether there is nothing left to do with this watch: this reading was the last one needed, or a friend
## was quicker.
func _over() -> bool:
	return _row().stage != _stage


## What a player reads whose friend was quicker.
func _friend_words() -> String:
	return TenSwingsQuest.line("friend_first")


## Once the last words have been read.
func _leave() -> void:
	(finished if _mine() else put_away).emit()


## Whether the last thing written down came from this player.
func _mine() -> bool:
	return _row().by == GameState.local_player_id


func say(text: String, for_s: float = READ_S) -> void:
	_caption.text = PlayerText.glue(text)
	_said_s = for_s


## With the mini-games off, Zaza takes the time and one press is enough.
static func by_zaza() -> bool:
	return MinigameSettings.mode() == MinigameSettings.Mode.OFF


## Starts the watch, or stops it and sends what it shows.
func press() -> void:
	if _busy or _leaving_s > 0.0 or (not running and (_held_up() or _over())):
		return
	if not running and by_zaza():
		seconds = _zaza_s()
	elif not running:
		running = true
		seconds = 0.0
		_said_s = 0.0
		_show()
		return
	await _send()


## Tells the host what the watch shows.
func _send() -> void:
	running = false
	_busy = true
	_show()
	var answer: Variant = await FarmCommands.request(&"side_answer", [quest(), -clampf(seconds, 0.1, LONGEST_S)])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	say(WellUI.said_by(answer))
	_show()


## One frame of the room's clock.
func tick(delta: float) -> void:
	_said_s -= delta
	if running:
		var before: float = seconds
		seconds += delta
		_chat(before)
	if _leaving_s > 0.0:
		_leaving_s -= delta
		if _leaving_s <= 0.0:
			_leave()
		return
	if not _busy and _over():
		running = false
		_leaving_s = READ_S
		if not _mine():
			say(_friend_words())
	_show()


## What the family says while the watch runs. After a miscount Flip counts out loud instead.
func _chat(before: float) -> void:
	var one: float = _aloud_s()
	if one > 0.0:
		var swings: int = int(seconds / one)
		if swings > int(before / one):
			say(TenSwingsQuest.line("aloud", {"n": SP811.integer(swings)}))
		return
	for said: Array in _talk:
		if before < said[0] and seconds >= said[0]:
			say(said[1], CHAT_S)


func _show() -> void:
	_clock.text = PlayerText.glue(TenSwingsQuest.line("watch_reads", {"s": TenSwingsQuest.seconds_text(seconds)}))
	start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), TenSwingsQuest.line("watch_stop" if running else "watch_zaza" if by_zaza() else "watch_start")]
	start_stop.disabled = _busy or _leaving_s > 0.0 or (_held_up() and not running)
	if _said_s <= 0.0 and _leaving_s <= 0.0:
		_caption.text = PlayerText.glue(job())


func _takes_keys(event: InputEvent) -> bool:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or Controls.for_notes(event):
		return false
	if holds_still():
		return not PlaytestNotes.is_typing()
	return not (PlaytestNotes.is_typing() or RoverController.input_blocked or QuestsUI.other_panel_open(get_tree()))


func _input(event: InputEvent) -> void:
	if not _takes_keys(event):
		return
	var pressed: bool = event.is_action_pressed(&"interact")
	if not pressed and not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	# The press that took the watch is often still down.
	if Time.get_ticks_msec() < _held_until:
		return
	if pressed:
		press()
	else:
		put_away.emit()
