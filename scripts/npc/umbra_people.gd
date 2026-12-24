class_name UmbraPeople
extends RefCounted
## Slice 572: the Umbra Society in the cute look.

const IDS: Array[String] = ["hester", "desmond", "umbra_member"]
const MEMBER_IDS: Array[String] = ["umbra_member"]
const MEMBERS: Array[Dictionary] = [
	{"name": "Pip", "head": "a", "color": Color("#c8493c")},
	{"name": "Olu", "head": "b", "color": Color("#2f8f8b")},
	{"name": "Marta", "head": "b", "color": Color("#7a4468")},
	{"name": "Jane", "head": "a", "color": Color("#7a8a45")},
	{"name": "Jane", "head": "b", "color": Color("#7fb0cf")},
	{"name": "Bertrand", "head": "c", "color": Color("#a85a32")},
	{"name": "Soo-ah", "head": "b", "color": Color("#d98a98")},
	{"name": "Wick", "head": "a", "color": Color("#e6d7b0")},
	{"name": "Grandpa Teo", "head": "c", "color": Color("#5c6470")},
]
const BLINK_OFFSET_S: float = 0.45


static func make_member(index: int) -> NpcFigure:
	var safe_index: int = clampi(index, 0, MEMBERS.size() - 1)
	var member: Dictionary = MEMBERS[safe_index]
	return NpcFigure.make_member_umbra(String(member["name"]), String(member["head"]), member["color"] as Color, safe_index)
