class_name ShowAndTell
extends RefCounted
## A pet and a spider can have the same ID. Keep the page with the ID everywhere.
const PAGES: Array[StringName] = [Notebook.FISH, Notebook.ANIMALS, Notebook.COLONY, Notebook.SPIDERS]
const TABLE: StringName = &"show_and_tell"
## The most keys one player can have shown to one person, and the longest key.
const MAX_SHOWN: int = 400
const MAX_KEY: int = 64
const START_SPIDER: StringName = &"curlyhair"
## The keys that can be shown. On the Colony page only these are finds; the rest are goals.
static var catalog: Dictionary = {}


## What the farm has found, for the player: "page:id" -> name. Only finds, from the farm as it is now.
static func entries(farm: Node, who: String) -> Dictionary:
	var out: Dictionary = {}
	for page: StringName in PAGES:
		for section: Dictionary in Notebook._sections(page, farm, who):
			for row: Dictionary in section.rows:
				var key: String = "%s:%s" % [page, row.id]
				# The Colony page also lists goals (kites, star pictures, lamps), and those are not finds.
				if row.found and (page != Notebook.COLONY or catalog.has(key)):
					var fetch: bool = page == Notebook.ANIMALS and row.id.begins_with("fetch_") and not row.id.begins_with("fetch_find_")
					out[key] = row.name + " (Fetch)" if fetch else row.name
	return out


## Every page entry the data can ever offer. It reads data only, never the live farm, so a
## reload in the middle of a game, or another starting spider, leaves it the same.
static func static_catalog() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in Fishing.species_ids():
		out["%s:%s" % [Notebook.FISH, id]] = Notebook.UNKNOWN
	for spider: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		var id: StringName = StringName(str(spider["id"]))
		if id == START_SPIDER or id in GameState.CATCHABLE:
			out["%s:%s" % [Notebook.SPIDERS, id]] = Notebook.UNKNOWN
	var animals: Array = []
	animals.append_array(DataManager.get_ids(GameState.ANIMALS_TABLE, "groups"))
	animals.append_array(Meetings.KINDS.keys() + Meetings.CAVES.keys() + Meetings.ROOMS.keys() + MoonMeetings.KINDS.keys())
	# Bought pets have no row until they come home, but they can be shown once they do.
	animals.append_array(DataManager.get_ids(Pets.TABLE, "species"))
	for id: Variant in animals:
		out["%s:%s" % [Notebook.ANIMALS, id]] = Notebook.UNKNOWN
	var colony: Array = []
	for area_id: String in WalkArea.ids():
		for entry: Dictionary in WalkArea.get_area(area_id).logs:
			colony.append(entry["id"])
	for id: String in Notebook._givers("items"):
		if id.begins_with(Notebook.OLD_STANDARD_PREFIX):
			colony.append(id)
	for piece: Dictionary in House.pieces():
		if str(piece.get("source", "")) in Notebook.FOUND_DECOR:
			colony.append(piece["id"])
	for paper: Dictionary in DataManager.get_records(&"shopping_lists", "lists"):
		colony.append(paper.id)
	colony.append_array(AiringCupboard.PAIRS)
	for id: Variant in colony:
		out["%s:%s" % [Notebook.COLONY, id]] = Notebook.UNKNOWN
	return out


## A key's shape: a known page, a colon and an id, short enough to send. Whether the data
## still has it is not asked, so an old save keeps loading when the data moves on.
static func key_shaped(key: Variant) -> bool:
	if not key is String or key.length() > MAX_KEY:
		return false
	var page: String = key.get_slice(":", 0)
	return StringName(page) in PAGES and key.length() > page.length() + 1 and key.count(":") == 1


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


static func _open(farm: Node, npc: String, who: String) -> bool:
	if npc not in NpcMoods.IDS or who == "" or who == GameState.MANAGER_ID or farm.robots.has(who):
		return false
	return not shown_today(NpcMoods.bond(farm, npc, who))


static func available(farm: Node, npc: String, who: String) -> bool:
	if not _open(farm, npc, who):
		return false
	# The starting spider normally saves building four pages just to draw a button.
	return catalog.has("tarantulas:" + String(farm.dome_species_id)) or not entries(farm, who).is_empty()


## Rotate a fixed shuffle each day without touching the farm's dice.
static func choices(farm: Node, npc: String, who: String) -> Dictionary:
	if not _open(farm, npc, who):
		return {}
	var shown: Dictionary = NpcMoods.bond(farm, npc, who).get("shown", {})
	var found: Dictionary = entries(farm, who)
	if found.is_empty():
		return {}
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


## Row id -> label for a page's rows a character has been shown as their favorite.
static func favorites(page: StringName, farm: Node, who: String) -> Dictionary:
	var out: Dictionary = {}
	var bonds: Dictionary = farm.npc_bonds.get(who, {})
	for npc: String in bonds:
		var key: String = DataManager.get_value(TABLE, npc + "/favorite", "")
		if not key.begins_with(String(page) + ":") or not bonds[npc].get("shown", {}).has(key):
			continue
		var names: Dictionary = {"rill": "Rick", "lin": "Dr. Lin", "nana": "Nana Bea"}
		out[key.get_slice(":", 1)] = "%s's favorite" % names.get(npc, npc.capitalize())
	return out


static func mark(rows: Array[Dictionary], page: StringName, farm: Node, who: String) -> void:
	var marks: Dictionary = favorites(page, farm, who)
	if marks.is_empty():
		return
	for section: Dictionary in rows:
		for row: Dictionary in section.rows:
			if row.found and marks.has(row.id):
				row["favorite"] = marks[row.id]
