class_name Winnings
extends RefCounted
## What a finished small game really gave its player. The host counts it around the
## farm's own finish, so an end card never guesses from the game's rules.

const FINISHES: Array[StringName] = [&"egg_finish", &"mug_finish", &"knock_finish", &"frost_finish", &"core_finish", &"asterisk_finish",
	&"display_finish", &"grit_finish", &"radio_finish", &"rabbit_finish", &"tortoise_finish", &"dew_finish", &"pollen_finish", &"bath_finish",
	&"wash_finish", &"wobble_finish", &"puff_finish", &"shape_finish", &"shape_quick", &"snow_finish", &"mend_crockery", &"marble_finish",
	&"cave_core_finish", &"cave_frost_finish", &"cave_sieve_finish", &"forage_finish", &"mine_finish", &"cook_finish", &"tame_finish"]
const NOTHING := "You didn't get anything this time."
## For a page that learned the turn counted without ever getting the host's answer.
const LOST := "Your turn counted, but the answer saying what you got was lost."
## For an answer from a host that does not send what was given.
const COUNTED := "Your turn counted."


## What `who` has now, to count a finish against.
static func held(farm: Node, who: String) -> Dictionary:
	var xp: Dictionary = (farm.player_skill_xp.get(who, {}) as Dictionary).duplicate()
	for skill: String in farm.farm_skill_xp:
		xp[skill] = int(xp.get(skill, 0)) + int(farm.farm_skill_xp[skill])
	var goods: Dictionary = {"stone": int(farm.stone), "crystal_ore": int(farm.crystal_ore)}
	for item: String in farm.walk_collectibles:
		goods[FabRules.COLLECTIBLE_INPUT + item] = int(farm.walk_collectibles[item])
	return {"xp": xp, "goods": goods, "credits": {"CR": farm.credits},
		"gems": {"gem": Gems.pouch(farm, who).size()}}


## What is there now that was not in `was`. Only what went up is listed.
static func since(farm: Node, who: String, was: Dictionary) -> Dictionary:
	var now := held(farm, who)
	var got: Dictionary = {}
	for kind: String in now:
		for id: String in now[kind]:
			var more := int(now[kind][id]) - int(was[kind].get(id, 0))
			if more > 0:
				got.get_or_add(kind, {})[id] = more
	return got


## The end card's sentences for a finish reply. "" when the reply did not say.
static func words(reply: Variant) -> String:
	if not reply is Dictionary or reply.is_empty():
		return LOST
	if not reply.has("got"):
		return COUNTED
	var got: Dictionary = reply.got
	var lines: PackedStringArray = []
	var xp := xp_words(reply)
	if xp != "":
		lines.append(xp)
	var goods: Array[String] = []
	for good: String in got.get("goods", {}):
		goods.append("%s %s" % [SP811.integer(got.goods[good]), TradeRules.good_name(good)])
	if not goods.is_empty():
		lines.append("%s went into the farm stores." % _list(goods))
	if got.has("credits"):
		lines.append("You were paid %s CR." % SP811.integer(got.credits.CR))
	if got.has("gems"):
		lines.append("You found a gem stone, and it's in your gem pouch.")
	return NOTHING if lines.is_empty() else " ".join(lines)


## Only the XP sentence, for a card that already names what was picked up. "" if none.
static func xp_words(reply: Variant) -> String:
	if not reply is Dictionary or not reply.has("got"):
		return ""
	var parts: Array[String] = []
	var xp: Dictionary = reply.got.get("xp", {})
	for skill: String in xp:
		var called := str(DataManager.get_record(&"skills", skill, "skills").get("display_name", skill.capitalize()))
		parts.append("%s %s XP" % [SP811.integer(xp[skill]), called])
	return "" if parts.is_empty() else "You earned %s." % _list(parts)


static func _list(parts: Array[String]) -> String:
	if parts.size() < 2:
		return "".join(parts)
	return ", ".join(parts.slice(0, -1)) + " and " + parts[-1]
