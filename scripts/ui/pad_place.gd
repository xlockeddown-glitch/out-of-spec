class_name PadPlace
extends RefCounted
## Keeps a gamepad's place in a panel whose rows are thrown away and built again, or whose
## buttons go grey. The one rule, for every panel that uses it:
##   1. The same button again, by its key and not by its words.
##   2. If that one is gone or grey: the nearest one that can be pressed. Keys are words, and a
##      button that shares the first words is nearer ("eat stew" goes to "eat soup" before
##      "cook soup"). Then the next one down, then the next one up.
##   3. If there is none: the fallback, which is the panel's tab or its CLOSE.
## The D-pad also stops on grey buttons. Somebody who went to one stays there: only a button
## that goes grey under the pad is left.
## A button marked CAREFUL (it takes something away, spends, signs or lets a robot sign) is never landed on in
## step 2, so a second press by habit can't do it to the neighbour.
## Nothing happens when the focus was not on one of the rows: a friend's act never pulls it out
## of another panel.

## The key of a control in the rows.
const KEY: StringName = &"focus_key"
const CAREFUL: StringName = &"pad_careful"
## On a grey button that keeps the focus only until the host has answered.
const WAITS: StringName = &"pad_waits"
## off_grey(): the button could be pressed when it last looked.
const WAS_ON: StringName = &"pad_was_on"


## Gives a control its key, and says whether the focus may only come back to it, never land on it.
static func tag(control: Control, key: String, careful: bool = false) -> void:
	control.set_meta(KEY, key)
	if careful:
		control.set_meta(CAREFUL, true)


## Where the focus is in `rows`, to be handed to put_back() once they are built again. Empty when
## it is not in there. Call it before the first row is freed.
static func note(rows: Control) -> Dictionary:
	var owner: Control = rows.get_viewport().gui_get_focus_owner() if rows.is_inside_tree() else null
	if owner == null or not rows.is_ancestor_of(owner):
		return {}
	var order: Array[String] = []
	for control: Control in _tagged(rows):
		order.append(str(control.get_meta(KEY)))
	var place: Dictionary = { "key": str(owner.get_meta(KEY, "")), "order": order, "owner": owner,
		"grey": not can_press(owner) and not owner.has_meta(WAITS),
		# A mouse click gives a button the focus without its ring, and it stays that way.
		"hidden": not owner.has_focus(true) }
	if owner is LineEdit:
		place["caret"] = (owner as LineEdit).caret_column
		place["editing"] = (owner as LineEdit).is_editing()
	return place


## Puts the focus where the rule says. With `busy` a grey button counts too: the panel waits for
## the host, and calls this again with the answer.
static func put_back(rows: Control, place: Dictionary, fallback: Control, busy: bool = false) -> void:
	if place.is_empty():
		return
	var owner: Control = place["owner"]
	if rows.is_ancestor_of(owner) and (can_press(owner) or place["grey"]):
		return  # This one was not built again.
	var target: Control = _find(rows, place, busy)
	if target != null and busy and not can_press(target):
		target.set_meta(WAITS, true)
	_take(rows, target if target != null else fallback, place["hidden"])
	if target is LineEdit and place.has("caret") and str(target.get_meta(KEY)) == place["key"]:
		if place["editing"]:
			(target as LineEdit).edit()
		(target as LineEdit).caret_column = place["caret"]


## For a panel that keeps its buttons: moves the focus off one that has just gone grey. Call it
## after each refresh, but not while the panel waits for the host.
static func off_grey(rows: Control, fallback: Control) -> void:
	var place: Dictionary = note(rows)
	if not place.is_empty() and place["grey"] and place["owner"].get_meta(WAS_ON, false):
		place["grey"] = false
		put_back(rows, place, fallback)
	for control: Control in _tagged(rows):
		control.set_meta(WAS_ON, not (control is BaseButton and (control as BaseButton).disabled))


static func can_press(control: Control) -> bool:
	return control.is_visible_in_tree() and not control.is_queued_for_deletion() \
		and control.focus_mode != Control.FOCUS_NONE and not (control is BaseButton and (control as BaseButton).disabled)


static func _tagged(rows: Control) -> Array[Control]:
	var out: Array[Control] = []
	for node: Node in rows.find_children("*", "Control", true, false):
		if node.has_meta(KEY):
			out.append(node as Control)
	return out


static func _find(rows: Control, place: Dictionary, busy: bool) -> Control:
	var order: Array[String] = place["order"]
	var words: PackedStringArray = str(place["key"]).replace(":", " ").split(" ")
	var at: int = order.find(place["key"])
	var best: Control = null
	var best_score := Vector2i(-1, 0)  # words shared, then how far away (less is better)
	for control: Control in _tagged(rows):
		var key: String = str(control.get_meta(KEY))
		if not can_press(control) and not (control.is_visible_in_tree() and (busy or (place["grey"] and key == place["key"]))):
			continue
		if key == place["key"]:
			return control
		if control.has_meta(CAREFUL):
			continue
		var theirs: PackedStringArray = key.replace(":", " ").split(" ")
		var shared: int = 0
		while shared < mini(words.size(), theirs.size()) and words[shared] == theirs[shared]:
			shared += 1
		var index: int = order.find(key)
		# Down counts a little less than up; a row that wasn't there before comes last.
		var far: int = 2 * order.size() + 1 if index < 0 else (2 * (index - at) if index > at else 2 * (at - index) + 1)
		if shared > best_score.x or (shared == best_score.x and far < best_score.y):
			best = control
			best_score = Vector2i(shared, far)
	return best


## The rows have no size until the next layout, and a list that follows the focus would jump to
## its top. So it stays where it is now, and follows once the rows have their places.
static func _take(rows: Control, target: Control, hidden: bool) -> void:
	var list: ScrollContainer = null
	var node: Node = rows
	while node != null and list == null:
		list = node as ScrollContainer
		node = node.get_parent()
	if list == null:
		target.grab_focus(hidden)
		return
	var follows: bool = list.follow_focus
	list.follow_focus = false
	target.grab_focus(hidden)
	list.follow_focus = follows
	if hidden or not follows:
		return
	await list.get_tree().process_frame
	if is_instance_valid(list) and is_instance_valid(target) and target.has_focus() and list.is_ancestor_of(target):
		var was: int = list.scroll_vertical
		list.ensure_control_visible(target)
		# A list that stays where the player left it isn't moved for the ring alone.
		for room: Node in list.get_children():
			if room is FieldPanel.RingRoom and list.scroll_vertical != was:
				(room as FieldPanel.RingRoom).show_ring()


## A text field or another panel can own focus while these buttons redraw.
static func button_index(buttons: Array[Button], focused: Control) -> int:
	return buttons.find(focused) if focused is Button else -1
