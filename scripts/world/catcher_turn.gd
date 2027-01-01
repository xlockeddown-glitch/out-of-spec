class_name CatcherTurn
extends RefCounted
## One turn of the player as the catcher (slice 1035), as plain arithmetic. The player swings from their
## boots, and everything else waits for two presses: one calls Zaza off the platform, and one closes the
## hands. Zaza's way takes a little less time than the player's way back from the far end, so a good call
## comes just after the player has turned around there, and the two meet on one of Gus's beats.
##
## A good call may be off by a little. Zaza then flies that much faster or slower, so that she still meets
## the player exactly on the beat, and nobody sees two people catch hold of each other past an empty gap.

const NEVER: float = INF
## A friend's call that was wrong is shown this far off.
const SHOWN_OFF_S: float = 1.2

var on: Dictionary
## Seconds since the player began to swing.
var t: float = 0.0
## With the mini-games off Zaza calls for herself, and nothing can go wrong.
var by_itself: bool = false
var _calls_s: float = NEVER
var called_s: float = NEVER
var closed_s: float = NEVER
var _call_off_s: float
var _hands_off_s: float


func _init(ropes: Dictionary, sweet: float = 1.0) -> void:
	on = ropes
	_call_off_s = OpeningNightQuest.tune().call_off_s * sweet
	_hands_off_s = OpeningNightQuest.tune().hands_off_s * sweet


## A turn that ends like `kind`, for everybody who wasn't the one on the bar.
static func replay(ropes: Dictionary, kind: int) -> CatcherTurn:
	var out := CatcherTurn.new(ropes)
	out.called_s = out.ideal_s(0)
	match kind:
		OpeningNightQuest.CALL_EARLY:
			out.called_s -= SHOWN_OFF_S
		OpeningNightQuest.CALL_LATE:
			out.called_s += SHOWN_OFF_S
		OpeningNightQuest.HANDS_EARLY:
			out.closed_s = out.called_s
		OpeningNightQuest.CAUGHT:
			out.closed_s = out.meets_s()
	return out


func tick(delta: float) -> void:
	t += delta
	if t >= _calls_s and called_s == NEVER:
		called_s = _calls_s
		closed_s = meets_s()


func let_her_call() -> void:
	if not by_itself:
		by_itself = true
		_calls_s = next_ideal_s()


func call_out() -> void:
	if called_s == NEVER:
		called_s = t


func close() -> void:
	if called_s != NEVER and closed_s == NEVER and not _wrong_call():
		closed_s = t


## When to call, so that Zaza needs neither more nor less time than usual.
func ideal_s(swing: int) -> float:
	return CleanCatch.leaves_s(on) + swing * CleanCatch.period_s(on)


## The next moment to call, from now on.
func next_ideal_s() -> float:
	return ideal_s(maxi(ceili((t - ideal_s(0)) / CleanCatch.period_s(on)), 0))


## In which swing the call came, and how many seconds too late it was. Below zero it was too early.
func _swing() -> int:
	return maxi(roundi((called_s - ideal_s(0)) / CleanCatch.period_s(on)), 0)


func off_s() -> float:
	return called_s - ideal_s(_swing())


func _wrong_call() -> bool:
	return absf(off_s()) > _call_off_s


## When Zaza is where the two should meet.
func meets_s() -> float:
	if called_s == NEVER:
		return NEVER
	var way_s: float = CleanCatch.catch_s(on) - CleanCatch.leaves_s(on)
	return called_s + way_s if _wrong_call() else ideal_s(_swing()) + way_s


## How the turn ends, as far as anybody can see by now.
func kind() -> int:
	if t < meets_s():
		return OpeningNightQuest.NOTHING
	if _wrong_call():
		return OpeningNightQuest.CALL_EARLY if off_s() < 0.0 else OpeningNightQuest.CALL_LATE
	if closed_s < meets_s() - _hands_off_s:
		return OpeningNightQuest.HANDS_EARLY
	if closed_s <= meets_s() + _hands_off_s:
		return OpeningNightQuest.CAUGHT
	return OpeningNightQuest.HANDS_LATE if t > meets_s() + _hands_off_s else OpeningNightQuest.NOTHING


## Whether the two come near enough to reach for each other.
func meet() -> bool:
	return called_s != NEVER and not _wrong_call()


## How long Zaza's fingers stay in open hands before she falls. With a firm hold she doesn't.
func _slips_s() -> float:
	match kind():
		OpeningNightQuest.NOTHING, OpeningNightQuest.CAUGHT:
			return NEVER
		OpeningNightQuest.HANDS_LATE:
			return _hands_off_s
	return 0.0


## Where Zaza is in her act, in the seconds of CleanCatch.
func act_s() -> float:
	var leaves: float = CleanCatch.leaves_s(on)
	if t < called_s:
		return leaves * 0.999 * clampf(t, 0.0, 1.0)
	var catch: float = CleanCatch.catch_s(on)
	if t >= meets_s():
		return catch + t - meets_s()
	return leaves + (t - called_s) * (catch - leaves) / (meets_s() - called_s)


## Everything as in CleanCatch.at, with the player's own swing for Bruno's.
func now() -> Dictionary:
	var act: float = act_s()
	var slips: float = _slips_s()
	var out: Dictionary = CleanCatch.at(on, act) if slips == NEVER else CleanCatch.missed(on, act, slips)
	# Alone the player swings on evenly, and with Zaza in their hands a little slower.
	if not meet() or t < meets_s() or slips < NEVER:
		out.bruno = CleanCatch.swing_angle(on, t - CleanCatch.FIRST_S)
	return out


## When she comes down in the net, and when the turn is over.
func lands_s() -> float:
	return _after(CleanCatch.lands_s(on), 0)


func length_s() -> float:
	return _after(CleanCatch.length_s(on), 3)


func _after(caught_s: float, what: int) -> float:
	var slips: float = _slips_s()
	if t < meets_s():
		return NEVER
	if slips == NEVER:
		return meets_s() + caught_s - CleanCatch.catch_s(on)
	var fall: Array[float] = CleanCatch.miss_times(on, slips)
	return meets_s() + slips + fall[0] + (fall[3] if what == 3 else 0.0)


## How long the whole turn of a replay takes. Its presses are all known from the start.
func whole_s() -> float:
	var now_s: float = t
	t = meets_s() + 1.0
	var out: float = length_s()
	t = now_s
	return out


func over() -> bool:
	return t >= length_s()


## Gus's next beat. Once she hangs in the player's hands, he plays no more.
func next_beat_s() -> float:
	if called_s != NEVER and t >= meets_s():
		return NEVER
	var period: float = CleanCatch.period_s(on)
	return CleanCatch.FIRST_S + maxf(floorf((t - CleanCatch.FIRST_S) / period) + 1.0, 0.0) * period
