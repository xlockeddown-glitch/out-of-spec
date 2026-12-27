class_name SpecialPets
extends RefCounted
## The page PETS of Kestrel's Long List: what money alone buys that is alive, or thinks it is. Rules
## and data only. Two kinds:
##   - companions, each player's own, in data/pets.json (the rows with a price). They live in
##     player_pets like any pet, come out through the pets panel, help with nothing and pay no Taming XP.
##   - show tarantulas, the farm's, in data/show_tarantulas.json. GameState.show_tarantulas keeps who
##     bought her and when, and ShowTanks hangs her tank in the dome. They are no enclosures: no silk,
##     no breeding, no feeding, no climate, no audit.

const TABLE: StringName = &"show_tarantulas"
## What player_pets keeps as the source of one that was bought.
const BOUGHT: String = "bought"


static func companions() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
		if row.has("price"):
			out.append(str(row["id"]))
	return out


static func tarantulas() -> Array[String]:
	var out: Array[String] = []
	for id: StringName in DataManager.get_ids(TABLE, "species"):
		out.append(String(id))
	return out


## Everything on the page, in its order.
static func ids() -> Array[String]:
	return companions() + tarantulas()


static func is_companion(id: String) -> bool:
	return Pets.is_bought(id)


static func is_tarantula(id: String) -> bool:
	return not DataManager.get_record(TABLE, StringName(id), "species").is_empty()


static func row(id: String) -> Dictionary:
	return Pets.species(id) if is_companion(id) else DataManager.get_record(TABLE, StringName(id), "species")


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func title(id: String) -> String:
	return str(row(id).get("name", id))


static func price(id: String) -> int:
	return maxi(int(row(id).get("price", 0)), 0)


static func is_owned(farm: Node, id: String, player_id: String) -> bool:
	return farm.owned_pets(player_id).has(id) if is_companion(id) else farm.show_tarantulas.has(id)


## Why `player_id` can't buy `id`, or "".
static func buy_problem(farm: Node, id: String, player_id: String) -> String:
	if not is_companion(id) and not is_tarantula(id):
		return line("none")
	if is_owned(farm, id, player_id):
		return line("owned_companion" if is_companion(id) else "owned_tarantula")
	if farm.credits < price(id):
		return line("short") % [SP811.integer(price(id)), SP811.integer(farm.credits)]
	return ""


## What the phone says of a sale.
static func sold_line(id: String) -> String:
	return line("bought_companion" if is_companion(id) else "bought_tarantula") % [title(id), SP811.integer(price(id))]


## What the page says of it: her name in science, where she lives and one true thing.
static func blurb(id: String) -> String:
	var from: Dictionary = row(id)
	return str(from["blurb"]) if is_companion(id) else "%s. %s. %s" % [from["scientific"], from["home"], from["fact"]]


## "Bought by you on day 62.", or "" when nobody knows.
static func bought_text(farm: Node, id: String) -> String:
	var kept: Dictionary = farm.show_tarantulas.get(id, {})
	if str(kept.get("by", "")) == "":
		return ""
	var who: String = farm.performer_name(kept["by"])
	return "Bought by %s on day %s." % ["you" if who == farm.LEGACY_LOCAL_PERFORMER else who, SP811.integer(int(kept["day"]))]


## What a look at her tank says. Her Latin name, her home and who bought her are on the pets page.
static func look_text(id: String) -> String:
	return "%s, from %s. %s" % [title(id), row(id)["from"], row(id)["fact"]]


## Why `raw` can't be a save's show tarantulas, or "".
static func saved_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a dictionary."
	for id: Variant in raw:
		var kept: Variant = raw[id]
		if not id is String or not kept is Dictionary or not (kept as Dictionary).get("by") is String or not (kept as Dictionary).get("day") is int:
			return "has an entry that is not a show tarantula."
	return ""


## A save's show tarantulas with only the ones this game knows.
static func clean(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: String in raw:
		if is_tarantula(id):
			out[id] = { "by": str(raw[id]["by"]), "day": maxi(int(raw[id]["day"]), 0) }
	return out
