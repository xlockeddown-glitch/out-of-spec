class_name GemGifts
extends RefCounted
## What each person says about a cut gem. The lines live in data/gem_gifts.json.

const TABLE: StringName = &"gem_gifts"
## A gift of a stone: this, then Gems.stamp of the row the player saw.
const MARK: String = "gem|"
## What a bond remembers. The stamp stays out of the save.
const REMEMBERED: String = "gem:"


## The gem id inside a gift id, or "" when it is not a real gem.
static func gem_of(item_id: String) -> String:
	if not item_id.begins_with(MARK):
		return ""
	var gem: String = item_id.substr(MARK.length()).get_slice("|", 0)
	return gem if Gems.data().gems.has(gem) else ""


## "gem:" plus the gem id, so two stones of one gem share a memory. Anything else is unchanged.
static func remembered(item_id: String) -> String:
	var gem: String = gem_of(item_id)
	return REMEMBERED + gem if gem != "" else item_id


## "liked" when this person is glad to get this gem, otherwise "neutral". No gem is disliked.
static func kind(npc_id: String, gem: String) -> String:
	var liked: Variant = DataManager.get_raw(TABLE).get("people", {}).get(npc_id, {}).get("liked", {})
	return "liked" if liked is Dictionary and liked.has(gem) else "neutral"


static func line(npc_id: String, gem: String) -> String:
	var person: Dictionary = DataManager.get_raw(TABLE).get("people", {}).get(npc_id, {})
	var liked: Variant = person.get("liked", {})
	if liked is Dictionary and liked.has(gem):
		return str(liked[gem])
	return str(person.get("neutral", ""))


## Why `table` cannot ship, or "". The same check runs on the loaded file and on a copy a test breaks.
static func problem(table: Variant) -> String:
	var issue: String = NpcMoods._fields(table, ["people"], ["_about"])
	if issue != "":
		return issue
	if table.has("_about") and not NpcMoods._text(table["_about"]):
		return "_about must be non-empty text"
	var people: Variant = table["people"]
	if not people is Dictionary:
		return "people must be an object"
	for npc: String in NpcMoods.IDS:
		if not people.has(npc):
			return "missing '%s'" % npc
	for npc: Variant in people:
		if npc not in NpcMoods.IDS:
			return "unknown character '%s'" % str(npc)
		var words: Variant = people[npc]
		issue = NpcMoods._fields(words, ["liked", "neutral"])
		if issue != "":
			return "%s: %s" % [str(npc), issue]
		if not NpcMoods._text(words["neutral"]):
			return "%s needs a neutral line" % str(npc)
		if not words["liked"] is Dictionary:
			return "%s: liked must be an object" % str(npc)
		for gem: Variant in words["liked"]:
			if not gem is String or not Gems.data().gems.has(gem):
				return "%s: unknown gem '%s'" % [str(npc), str(gem)]
			if not NpcMoods._text(words["liked"][gem]):
				return "%s needs a line for %s" % [str(npc), str(gem)]
	var fans: Dictionary = {}
	for gem_id: String in Gems.data().gems:
		fans[gem_id] = 0
	for npc_id: String in NpcMoods.IDS:
		for gem_id: String in people[npc_id]["liked"]:
			fans[gem_id] = int(fans[gem_id]) + 1
	for gem_id: String in fans:
		if int(fans[gem_id]) < 2:
			return "%s is liked by fewer than two people" % gem_id
	return ""
