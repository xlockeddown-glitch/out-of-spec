class_name GemCase
extends RefCounted
## The farm keeps its case beside the players' pouches. An empty dictionary on a
## cushion means a stone was there once. Only a missing key can still earn XP.

const KEY := "@case"
const NOT_HERE := "Go to the gem case in the dome."
const UNCUT := "Cut the stone before you put it in the case."
const FULL := "Make room in your gem pouch first."
const MODEL := "res://assets/voxels_cute/gem_cut_%s.glb"

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gem_case.json"))


static func stone(farm: Node, gem: String) -> Dictionary:
	return farm.gem_case.get(gem, {})


static func _without_owner(row: Dictionary) -> Dictionary:
	var copy := row.duplicate()
	copy.erase("by")
	return copy


static func owner_problem(farm: Node, who: String, row: Dictionary) -> String:
	if row.is_empty() or who == farm.HOST_PLAYER_ID or who == row.by:
		return ""
	return "This stone belongs to %s. Only they or the host can take it out." % CoopUI.player_name(row.by, farm)


static func take_problem(farm: Node, who: String, row: Dictionary) -> String:
	if row.is_empty():
		return "This cushion is empty."
	var problem := owner_problem(farm, who, row)
	if problem != "":
		return problem
	if Gems.pouch(farm, who).size() >= Gems.limit():
		return FULL
	if not Gems.can_hold_pouch(farm, who):
		return "The farm has no room for another gem pouch."
	return ""


static func put(farm: Node, who: String, seen: String) -> String:
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	var rows := Gems.pouch(farm, who)
	var index := rows.find_custom(func(row: Dictionary) -> bool: return Gems.stamp(row) == seen)
	if index < 0:
		return Gems.STALE_TEXT
	var row: Dictionary = rows[index]
	if not row.has("cut_tenths"):
		return UNCUT
	var old := stone(farm, row.gem)
	var problem := owner_problem(farm, who, old)
	if problem != "":
		return problem
	var first: bool = not farm.gem_case.has(row.gem)
	# A swap reuses the same pouch slot, even at the limit.
	if old.is_empty():
		rows.remove_at(index)
		if rows.is_empty() and Gems.missed(farm, who) == 0:
			farm.gem_state.erase(who)
	else:
		rows[index] = _without_owner(old)
	farm.gem_state.get_or_add(KEY, {})[row.gem] = row.merged({"by": who})
	if first:
		farm.add_skill_xp(who, "prospecting", int(data.first_xp))
	farm.gem_pouch_changed.emit()
	return ""


static func take(farm: Node, who: String, gem: String, seen: String) -> String:
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	var row := stone(farm, gem)
	if row.is_empty() or Gems.stamp(row) != seen:
		return Gems.STALE_TEXT
	var problem := take_problem(farm, who, row)
	if problem != "":
		return problem
	farm.gem_state.get_or_add(who, {}).get_or_add("stones", []).append(_without_owner(row))
	farm.gem_case[gem] = {}
	farm.gem_pouch_changed.emit()
	return ""


static func state_problem(saved: Variant) -> String:
	if not saved is Dictionary or saved.size() > Gems.data().gems.size():
		return "has an invalid gem case."
	for id: Variant in saved:
		var row: Variant = saved[id]
		if not id is String or not Gems.data().gems.has(id) or not row is Dictionary:
			return "has an unknown cushion."
		if row.is_empty():
			continue
		if not row.get("by") is String or row.by.length() > CoopSession.MAX_TEXT or not row.by.begins_with("player_") \
				or not row.by.substr(7).is_valid_int() or int(row.by.substr(7)) < 1 or row.by != "player_%d" % int(row.by.substr(7)):
			return "has an invalid stone owner."
		var problem := Gems.row_problem(_without_owner(row))
		if problem != "":
			return problem
		if not row.has("cut_tenths") or row.gem != id:
			return "has the wrong stone on a cushion."
	return ""
