class_name GusWatch
extends SwingWatch
## What the player holds for Gus (slice 1033). First it is the stopwatch for the beats of his drum. Later
## it is the key that gives him a sign each time Bruno is nearest to the flyers, and the watch only counts
## along. Gus hits his drum on every sign.

## Two presses closer together than this were one sign.
const TWICE_S: float = 1.0

## Signs given so far, and when the last one was.
var signs: int = 0
var _last_s: float = 0.0
var _value: float


func _ready() -> void:
	_value = _row().value
	super()


func quest() -> String:
	return GusWaitsQuest.ID


func job() -> String:
	return GusWaitsQuest.job(_row())


func _chat_plan() -> Array:
	return []


func _aloud_s() -> float:
	return 0.0


func _zaza_s() -> float:
	return GusWaitsQuest.zaza_s(_row())


static func friend_words(row: Dictionary) -> String:
	return GusWaitsQuest.line("friend_back" if row.stage == "choose" else "friend_first")


func _friend_words() -> String:
	return friend_words(_row())


## Whether the key gives signs instead of starting and stopping a watch.
func signing() -> bool:
	return _stage in GusWaitsQuest.SIGNING


## Afterwards the same stage goes on every day, and only what is written down changes.
func _over() -> bool:
	return super() or (_stage == "done" and _row().value != _value)


## On later days somebody flies now, and the page comes after that.
func _leave() -> void:
	if _stage == "done":
		put_away.emit()
	else:
		super()


func press() -> void:
	if not signing() or by_zaza():
		await super()
		return
	if _busy or _leaving_s > 0.0 or _over() or (running and seconds - _last_s < TWICE_S):
		return
	room.gus_hits()
	var gap: float = seconds - _last_s
	if running and signs > 1 and absf(gap - _last_s / (signs - 1)) > GusWaitsQuest.tune().gap_off_s:
		say(GusWaitsQuest.line("sign_again", {"s": TenSwingsQuest.seconds_text(gap)}))
		running = false
	if not running:
		running = true
		seconds = 0.0
		signs = 0
	signs += 1
	_last_s = seconds
	if signs == int(GusWaitsQuest.tune().signs):
		await _send()
		return
	_show()


func _show() -> void:
	super()
	if not signing():
		return
	if by_zaza():
		start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), GusWaitsQuest.line("zaza_signs")]
		return
	_clock.text = PlayerText.glue(GusWaitsQuest.line("signs_given", {"n": SP811.integer(signs), "all": SP811.integer(int(GusWaitsQuest.tune().signs))}))
	start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), GusWaitsQuest.line("sign")]
