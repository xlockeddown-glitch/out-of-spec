class_name ClearedSpots
extends Node
## A small game that everybody has played today leaves the ground: its things stay a moment, then
## shrink away. Everyone on the farm sees the same, so they stay out (with no ring and no prompt)
## while somebody here still has a turn left. Tomorrow's games are put out as usual.
## A view owns one of these and calls `tidy` at the end of its refresh.

const STAY_S: float = 1.0  # the finished look first
const SHRINK_S: float = 0.45
const LOOK_S: float = 0.25

var _count: int
var _today: Callable  # () -> the game's book for today
var _prop: Callable  # (slot) -> its Node3D, or null
var _out: Dictionary[int, bool] = {}  # slots we have seen standing
var _going: Dictionary[int, float] = {}  # slot -> how long its goodbye has run
var _hid: Dictionary[int, bool] = {}
var _wait: float = 0.0


static func of(view: Node3D, count: int, today: Callable, prop: Callable) -> ClearedSpots:
	var out := ClearedSpots.new()
	out.name = "ClearedSpots"
	out._count = count
	out._today = today
	out._prop = prop
	view.add_child(out)
	return out


## Whether everybody on the farm has finished `slot` in `book`, one day's page of a small game.
static func finished(book: Dictionary, slot: int) -> bool:
	var done: Dictionary = book.get("done", {})
	return GameState.players_present().all(func(who: String) -> bool: return slot in done.get(who, []))


## Whether the things of `slot` are off the ground, or on their way.
func cleared(slot: int) -> bool:
	return slot in _hid or slot in _going


## `slot` was finished in the same moment its thing came up, so it still gets its goodbye.
func stood(slot: int) -> void:
	_out[slot] = true


## The view has just put its things where they belong today. A view that only builds a thing when it
## has a place, and keeps it between refreshes, passes `keeps`: it never shows again what we hid.
func tidy(keeps: bool = false) -> void:
	for slot: int in _hid if keeps else {}:
		var prop: Node3D = _prop.call(slot)
		if prop != null:
			prop.show()
	_hid.clear()
	_look(0.0)


# A friend coming, leaving or ending a turn has no signal of its own, so look now and then.
func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 and _going.is_empty():
		return
	_wait = LOOK_S
	_look(delta)


func _look(delta: float) -> void:
	var book: Dictionary = _today.call()
	for slot: int in _count:
		var prop: Node3D = _prop.call(slot)
		if prop == null or (not prop.visible and slot not in _hid):
			_out.erase(slot)
			_going.erase(slot)
			continue
		if not finished(book, slot):
			if cleared(slot):
				_size(prop, 1.0)
				prop.show()
			_going.erase(slot)
			_hid.erase(slot)
			_out[slot] = true
			continue
		if slot in _out and not _in_hand(prop):
			_out.erase(slot)
			_going[slot] = 0.0
		if slot in _going:
			_going[slot] += delta
			var t := (_going[slot] - STAY_S) / SHRINK_S
			if t < 1.0 and not GameSettings.reduced_effects():
				_size(prop, maxf(0.01, Tween.interpolate_value(1.0, -1.0, maxf(0.0, t), 1.0, Tween.TRANS_BACK, Tween.EASE_IN)))
				continue
			_going.erase(slot)
		if slot not in _out:
			_size(prop, 1.0)
			prop.hide()
			_hid[slot] = true


# Somebody is still holding up what they won here, or playing the last of it.
func _in_hand(prop: Node3D) -> bool:
	var at: Vector2 = prop.at if prop is PuffBoatView.Run else Vector2(prop.position.x, prop.position.z)
	return CoopWalkers.gathering.values().any(func(play: Dictionary) -> bool:
		return play.get("find", {}).get("at", Vector2.INF) is Vector2 and play.find.get("at", Vector2.INF).distance_to(at) < 0.1)


# The boats' things lie apart from each other, so each shrinks where it stands.
func _size(prop: Node3D, part: float) -> void:
	for thing: Node in prop.get_children() if prop is PuffBoatView.Run else [prop]:
		if not thing.has_meta(&"full_size"):
			thing.set_meta(&"full_size", thing.scale)
		thing.scale = thing.get_meta(&"full_size") * part
