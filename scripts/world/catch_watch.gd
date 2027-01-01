class_name CatchWatch
extends SwingWatch
## The player as the catcher (slice 1035). They swing from their bar, call Zaza, and close their hands when
## she is there. CatcherTurn says what comes of it. After a miss everything starts again by itself, and
## after a few of them Flip says when to get ready.

const SAID_S: float = 6.0
## After she has come down, and how long the view goes dark before the next try.
const AFTER_S: float = 1.6
const DARK_S: float = 0.3

var turn: CatcherTurn
var misses: int = 0
## Whether the guests are watching.
var night: bool = false
var _sent: int = OpeningNightQuest.NOTHING
var _ready_said: int = 0
var _over_s: float = 0.0
var _dark: ColorRect


func _ready() -> void:
	night = OpeningNightQuest.is_due(_row())
	_dark = ColorRect.new()
	_dark.color = Color(0.05, 0.03, 0.06, 0.0)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dark)
	super()
	_clock.add_theme_font_size_override(&"font_size", size_for(32))
	_clock.custom_minimum_size.x = size_for(200)
	_begin()


func _begin() -> void:
	room.stage.hang_ropes(GusWaitsQuest.hung_short(GameState.side_state[GusWaitsQuest.ID]))
	turn = CatcherTurn.new(room.stage.ropes, MinigameSettings.sweet_factor(MinigameSettings.mode()))
	_sent = OpeningNightQuest.NOTHING
	_ready_said = 0
	_over_s = 0.0
	room.opening.hang(turn, GameState.local_player_id, night)
	_said_s = 0.0
	_show()


func quest() -> String:
	return OpeningNightQuest.ID


func job() -> String:
	if by_zaza():
		return OpeningNightQuest.line("no_hands")
	return OpeningNightQuest.line("job_call" if turn == null or turn.called_s == CatcherTurn.NEVER else "job_hands")


func holds_still() -> bool:
	return true


func _chat_plan() -> Array:
	return []


func _friend_words() -> String:
	return OpeningNightQuest.line("friend_first")


## The first press calls Zaza, and the second one closes the hands.
func press() -> void:
	if turn == null or _leaving_s > 0.0 or _sent != OpeningNightQuest.NOTHING:
		return
	if by_zaza():
		turn.let_her_call()
	elif turn.called_s == CatcherTurn.NEVER:
		turn.call_out()
		_said_s = 0.0
	else:
		turn.close()
	_show()


func tick(delta: float) -> void:
	_said_s -= delta
	turn.tick(delta)
	if _leaving_s > 0.0:
		_leaving_s -= delta
		if _leaving_s <= 0.0:
			_leave()
		return
	var kind: int = turn.kind()
	if _sent == OpeningNightQuest.NOTHING and _over():
		_leaving_s = READ_S
		say(_friend_words())
	elif _sent == OpeningNightQuest.NOTHING and kind != OpeningNightQuest.NOTHING:
		_sent = kind
		_tell(kind)
	elif misses >= int(OpeningNightQuest.tune().tries) and not by_zaza():
		_get_ready()
	_after(delta)
	_show()


## Flip sees both of them coming, a second ahead.
func _get_ready() -> void:
	var ahead: float = OpeningNightQuest.tune().ready_s
	if turn.called_s == CatcherTurn.NEVER:
		var left: float = turn.next_ideal_s() - turn.t
		if left <= ahead and _said_s <= 0.0:
			say(OpeningNightQuest.line("ready_call"), left + 0.4)
	elif turn.meet() and _ready_said == 0 and turn.meets_s() - turn.t <= ahead:
		_ready_said = 1
		say(OpeningNightQuest.line("ready_hands"), ahead)


func _tell(kind: int) -> void:
	_busy = true
	_show()
	var answer: Variant = await FarmCommands.request(&"side_answer", [quest(), -float(kind)])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	say(WellUI.said_by(answer), SAID_S)
	_show()


## Once she has come down: back to the page after a catch, and up again after a miss.
func _after(delta: float) -> void:
	if not turn.over() or _busy or _sent == OpeningNightQuest.NOTHING:
		_dark.color.a = move_toward(_dark.color.a, 0.0, delta / DARK_S)
		return
	_over_s += delta
	if _sent == OpeningNightQuest.CAUGHT:
		if _over_s >= (OpeningNightQuest.tune().clap_s if night else AFTER_S):
			_leaving_s = 0.01
		return
	_dark.color.a = clampf((_over_s - AFTER_S) / DARK_S, 0.0, 1.0)
	if _over_s >= AFTER_S + DARK_S:
		misses += 1
		_begin()


## Whoever swung here gets the page back, even if a friend did something meanwhile.
func _leave() -> void:
	(finished if _sent != OpeningNightQuest.NOTHING else put_away).emit()


func _show() -> void:
	super()
	_clock.text = ""
	if turn == null:
		return
	var left: float = turn.next_beat_s() - turn.t
	if left < INF:
		_clock.text = PlayerText.glue(OpeningNightQuest.line("beat_in", {"s": SP811.number(maxf(left, 0.0), 1)}))
	var what: String = "zaza_calls" if by_zaza() else "hup" if turn.called_s == CatcherTurn.NEVER else "close"
	start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), OpeningNightQuest.line(what)]
	start_stop.disabled = _leaving_s > 0.0 or _sent != OpeningNightQuest.NOTHING or turn.closed_s < INF or turn.by_itself
