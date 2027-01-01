class_name LanternWatch
extends SwingWatch
## What the player holds while the lanterns swing (slice 1034). With three of them up it is a stopwatch
## that runs by itself, with a key that skips to the end. With all fifteen its key gives Gus the signs.
## The time is the lanterns' own, so it goes on when the watch is put away. RopeCutWatch is for the ropes.

## Two presses closer together than this were one sign.
const TWICE_S: float = 1.0

var _last_s: float = -INF
## Whether today's practice was already paid when the watch was taken.
var _had_paid: bool
## Where the lanterns were on the frame before, to say each thing once.
var _before_s: float = -INF


func _ready() -> void:
	_had_paid = FifteenSwingsQuest.practiced_today(_row())
	super()


func quest() -> String:
	return FifteenSwingsQuest.ID


func signing() -> bool:
	return _stage in FifteenSwingsQuest.SIGNING


func _row_of_lanterns() -> LanternRow:
	return room.lanterns


func job() -> String:
	var row: LanternRow = _row_of_lanterns()
	if not signing():
		return FifteenSwingsQuest.line("job_look" if row.in_photo() else "job_photo" if row.time_s >= FifteenSwingsQuest.tune().skip_s else "job_swing")
	if by_zaza():
		return FifteenSwingsQuest.line("no_hands")
	if not row.running():
		return FifteenSwingsQuest.line("job_wait")
	return FifteenSwingsQuest.line("job_" + FifteenSwingsQuest.kind(_next_sign()))


## The next sign that Gus still needs in this run.
func _next_sign() -> float:
	var left: Array[float] = FifteenSwingsQuest.missing(_row())
	for at: float in left:
		if at + FifteenSwingsQuest.tune().sign_off_s >= _row_of_lanterns().time_s:
			return at
	return left[-1]


func _chat_plan() -> Array:
	return []


func _friend_words() -> String:
	return FifteenSwingsQuest.line("friend_first")


## Afterwards the same stage goes on every day, and it is over when Gus has had his practice.
func _over() -> bool:
	return super() or (not _had_paid and FifteenSwingsQuest.practiced_today(_row()))


## On later days the player goes on with something else. The page would only say that it is done.
func _leave() -> void:
	if _stage == "done":
		put_away.emit()
	else:
		super()


func press() -> void:
	var row: LanternRow = _row_of_lanterns()
	if _busy or _leaving_s > 0.0 or _over():
		return
	if not signing():
		row.time_s = maxf(row.time_s, FifteenSwingsQuest.tune().skip_s)
		_show()
	elif by_zaza():
		await _zaza_gives_them()
	elif not row.running():
		_last_s = -INF
		await _tell(-FifteenSwingsQuest.LET_GO)
	elif row.time_s > row.begins_s and absf(row.time_s - _last_s) >= TWICE_S:
		_last_s = row.time_s
		room.gus_hits()
		await _tell(-clampf(row.time_s, 0.1, LONGEST_S))


## With the mini-games off, one press is enough for all the signs that are missing.
func _zaza_gives_them() -> void:
	var needed: Array[float] = FifteenSwingsQuest.missing(_row())
	if needed.size() == FifteenSwingsQuest.signs(_row()).size() and not _row_of_lanterns().running():
		await _tell(-FifteenSwingsQuest.LET_GO)  # So that today's signs begin anew, and everybody sees them swing.
	for at: float in needed:
		if not is_inside_tree() or is_queued_for_deletion() or _row().stage != _stage:
			return
		await _tell(-at - 0.1)


func _tell(number: float) -> void:
	_busy = true
	_show()
	var answer: Variant = await FarmCommands.request(&"side_answer", [quest(), number])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	if number != -FifteenSwingsQuest.LET_GO or not (answer as Dictionary).get("ok", false):
		say(WellUI.said_by(answer))
	_show()


func tick(delta: float) -> void:
	super(delta)
	var row: LanternRow = _row_of_lanterns()
	if not signing() and not row.running() and not _over():
		finished.emit()  # Flip's photo is done, and the page says what is on it.
		return
	if _leaving_s > 0.0 or not row.running():
		_before_s = -INF
		return
	var now: float = row.time_s
	if _before_s > -INF and signing() and not by_zaza():
		_comment(_before_s, now)
	_before_s = now


## What the others say on the way, and what happened to a sign that nobody gave.
func _comment(was: float, now: float) -> void:
	var t: Dictionary = FifteenSwingsQuest.tune()
	for at: float in FifteenSwingsQuest.not_given(_row()):
		var over: float = at + t.sign_off_s + 0.2
		if was < over and now >= over:
			say(FifteenSwingsQuest.line("missed"))
			return
		# Who has missed one gets a warning the next time.
		if _row_of_lanterns().begins_s > 0.0 and was < at - t.ready_s and now >= at - t.ready_s:
			say(FifteenSwingsQuest.line("ready"), 2.0)
			return
	for i: int in t.chat.size():
		if was < t.chat[i] and now >= t.chat[i]:
			say(FifteenSwingsQuest.line("wave_%d" % (i + 1)), CHAT_S)


func _show() -> void:
	super()
	var row: LanternRow = _row_of_lanterns()
	var key: String = "to_end"
	if signing():
		key = "zaza_signs" if by_zaza() else "sign" if row.running() else "let_go"
		var all: int = FifteenSwingsQuest.signs(_row()).size()
		var have: int = all - FifteenSwingsQuest.missing(_row()).size() if _row().stage == _stage else all
		if _stage == "done" and FifteenSwingsQuest.given(_row()) == 3:
			have = all
		_clock.text = PlayerText.glue(FifteenSwingsQuest.line("signs_given", {"n": SP811.integer(have), "all": SP811.integer(all)}))
	else:
		_clock.text = PlayerText.glue(TenSwingsQuest.line("watch_reads", {"s": TenSwingsQuest.seconds_text(clampf(row.time_s, 0.0, row.ends_s) if row.running() else row.ends_s)}))
		start_stop.disabled = start_stop.disabled or row.time_s >= FifteenSwingsQuest.tune().skip_s
	start_stop.text = "%s  %s" % [Controls.prompt(&"interact"), FifteenSwingsQuest.line(key)]
