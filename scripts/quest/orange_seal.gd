class_name OrangeSeal
extends RefCounted
## The Orange Seal (slice 436). Before the first silk export launches, the crate can be
## closed with Bram's wax and pressed with the lab's mark. A whole seal is evidence that
## nobody opened the crate, not proof that the silk inside is in tolerance. The seal never
## blocks, costs nothing and pays nothing. It lives in larder_state: "seal" ("" or the wax
## used) and "seal_told" (Bram's phone line was sent). Words: data/orange_seal.json.

const TABLE: StringName = &"orange_seal"
const WAXES: Array[String] = ["clear", "cloudy"]
const LABELS: Array[String] = ["untouched", "perfect"]
## The label that says only what a seal can say.
const RIGHT_LABEL: String = "untouched"
const READY_STAGE: int = 6


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func sealed_with(state: Dictionary) -> String:
	return str(state.get("seal", ""))


## The farm has sold Bram a drum, so he has a jar back.
static func has_wax(farm: Node) -> bool:
	return not (farm.marmalade_state.get("sheet", {}) as Dictionary).is_empty()


## The waxes the farm has known: this sale's jar, and the one on the dome door.
static func waxes(farm: Node) -> Array[String]:
	var out: Array[String] = []
	if not has_wax(farm):
		return out
	out.append(DoorGrease.jar(farm))
	var door: String = str(farm.door_state.get("wax", ""))
	if door in WAXES and door not in out:
		out.append(door)
	return out


## Sealing is on offer: silk ready to export, wax in hand, not sealed yet.
static func opens(farm: Node) -> bool:
	return int(farm.larder_state.get("stage", 0)) == READY_STAGE and has_wax(farm) and sealed_with(farm.larder_state) == ""


## Why the seal is no longer on offer, for a screen that was open when that happened.
static func why_closed(farm: Node) -> String:
	if int(farm.larder_state.get("stage", 0)) > READY_STAGE:
		return line("flown")
	return line("already") if sealed_with(farm.larder_state) != "" else line("need_silk")


## Why `wax` and `label` cannot seal the crate, or "". A wrong label is not a refusal of
## the player but Lin's kind answer: the same text, and nothing changes.
static func problem(farm: Node, wax: String, label: String) -> String:
	var stage: int = int(farm.larder_state.get("stage", 0))
	if stage > READY_STAGE:
		return line("flown")
	if stage != READY_STAGE:
		return line("need_silk")
	if not has_wax(farm):
		return line("need_wax")
	if sealed_with(farm.larder_state) != "":
		return line("already")
	if wax not in waxes(farm):
		return line("bad_wax")
	if label not in LABELS:
		return line("bad_label")
	if label != RIGHT_LABEL:
		return line("wrong")
	return ""


## Host: seals the crate. Returns "" when sealed, else why not.
static func seal(farm: Node, wax: String, label: String) -> String:
	var said: String = problem(farm, wax, label)
	if said != "":
		return said
	farm.larder_state["seal"] = wax
	farm.post_phone(line("sealed_" + wax))
	farm.larder_changed.emit()
	return ""


## Bram's call, once, when sealing first opens (also for a save that was already waiting).
static func announce(farm: Node) -> void:
	if FarmCommands.guest or bool(farm.larder_state.get("seal_told", false)) or not opens(farm):
		return
	farm.larder_state["seal_told"] = true
	farm.post_phone(line("told"))
	farm.larder_changed.emit()


## Why `state` has bad seal keys, or "".
static func state_problem(state: Dictionary) -> String:
	var stage: int = int(state.get("stage", 0))
	if state.has("seal"):
		if not state["seal"] is String or str(state["seal"]) not in [""] + WAXES:
			return "'larder_state' seal is not a wax."
		if str(state["seal"]) != "" and stage < READY_STAGE:
			return "'larder_state' seal requires stage >= 6."
	if state.has("seal_told"):
		if typeof(state["seal_told"]) != TYPE_BOOL:
			return "'larder_state' seal_told is not true or false."
		if state["seal_told"] and stage < READY_STAGE:
			return "'larder_state' seal_told requires stage >= 6."
	return ""
