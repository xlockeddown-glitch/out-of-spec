class_name ShowAndTell
extends RefCounted
## A pet and a spider can have the same ID. Keep the page with the ID everywhere.
const PAGES: Array[StringName] = [Notebook.FISH, Notebook.ANIMALS, Notebook.COLONY, Notebook.SPIDERS]
const TABLE: StringName = &"show_and_tell"
static var catalog: Dictionary = {}


static func entries(farm: Node, who: String, all_rows: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for page: StringName in PAGES:
		for section: Dictionary in Notebook.sections(page, farm, who):
			for row: Dictionary in section.rows:
				if all_rows or row.found:
					out["%s:%s" % [page, row.id]] = row.name
	if all_rows:
		# Bought pets have no row until they come home.
		for pet: StringName in DataManager.get_ids(Pets.TABLE, "species"):
			out["animals:" + String(pet)] = Notebook.UNKNOWN
	return out


static func problem(raw: Variant) -> String:
	var issue: String = NpcMoods._fields(raw, NpcMoods.IDS, ["_note"])
	if issue != "":
		return issue
	for npc: String in NpcMoods.IDS:
		var words: Variant = raw[npc]
		issue = NpcMoods._fields(words, ["fish", "animals", "colony", "tarantulas", "remember", "favorite", "reply", "things"])
		if issue != "":
			return npc + ": " + issue
		if not words.things is Dictionary or words.things.size() < 4 or words.things.size() > 6:
			return npc + " needs four to six particular things"
		for key: Variant in words.things.keys() + [words.favorite]:
			if not key is String or not catalog.has(key):
				return "%s: unknown notebook entry '%s'" % [npc, str(key)]
		if words.things.has(words.favorite):
			return npc + " has two replies for the favorite"
		for line: Variant in words.things.values() + [words.fish, words.animals, words.colony, words.tarantulas, words.remember, words.reply]:
			if not NpcMoods._text(line) or line.length() > 140:
				return npc + " needs nonblank lines up to 140 characters"
	return ""


static func shown_today(own: Dictionary) -> bool:
	return GameClock.get_day_index() in own.get("shown", {}).values()


static func available(farm: Node, npc: String, who: String) -> bool:
	if npc not in NpcMoods.IDS or who == "" or who == GameState.MANAGER_ID or farm.robots.has(who):
		return false
	if shown_today(NpcMoods.bond(farm, npc, who)):
		return false
	# The starting spider normally saves building four pages just to draw a button.
	return catalog.has("tarantulas:" + String(farm.dome_species_id)) or not entries(farm, who).is_empty()


## Rotate a fixed shuffle each day without touching the farm's dice.
static func choices(farm: Node, npc: String, who: String) -> Dictionary:
	if not available(farm, npc, who):
		return {}
	var shown: Dictionary = NpcMoods.bond(farm, npc, who).get("shown", {})
	var found: Dictionary = entries(farm, who)
	var ids: Array = found.keys()
	var seed_key: int = hash([farm.world_seed, who, npc])
	for i: int in range(ids.size() - 1, 0, -1):
		var j: int = posmod(hash([seed_key, i]), i + 1)
		var swap: String = ids[i]
		ids[i] = ids[j]
		ids[j] = swap
	var out: Dictionary = {}
	for repeat: bool in [false, true]:
		for i: int in ids.size():
			var key: String = ids[posmod(i + GameClock.get_day_index(), ids.size())]
			if shown.has(key) == repeat:
				out[key] = found[key]
				if out.size() == 4:
					return out
	return out


static func reply(npc: String, key: String, own: Dictionary) -> String:
	var words: Dictionary = DataManager.get_value(TABLE, npc)
	if own.get("shown", {}).has(key):
		return words.remember
	if words.favorite == key:
		return words.reply
	return words.things.get(key, words[key.get_slice(":", 0)])


static func mark(rows: Array[Dictionary], page: StringName, farm: Node, who: String) -> void:
	var bonds: Dictionary = farm.npc_bonds.get(who, {})
	for npc: String in bonds:
		var key: String = DataManager.get_value(TABLE, npc + "/favorite", "")
		if not key.begins_with(String(page) + ":") or not bonds[npc].get("shown", {}).has(key):
			continue
		for section: Dictionary in rows:
			for row: Dictionary in section.rows:
				if row.found and row.id == key.get_slice(":", 1):
					var names: Dictionary = {"rill": "Rick", "lin": "Dr. Lin", "nana": "Nana Bea"}
					row["favorite"] = "%s's favorite" % names.get(npc, npc.capitalize())
