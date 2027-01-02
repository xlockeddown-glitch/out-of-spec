class_name HomeDecor
extends RefCounted
## What the players put in the tarantulas' homes (slice 1247): a hide, plants, soil and a background.
## It is only for looks, so no care number reads it. The pieces and their prices are in
## data/home_decor.json. The farm owns a piece once and may use it in every home.
##
## Only the host changes it: {"have": [pieces that were bought], "tanks": {tank: {kind: piece}}}, where a
## tank is "main" or a species id (SpiderCare). A kind that is not there is the one the home came with.

## Saved and synced inside gem_state, because SAVED_LATER may not grow.
const KEY := "@homes"
const HIDE := "hide"
const PLANTS := "plants"
const SOIL := "soil"
const BACKDROP := "backdrop"

const NOT_HERE := "Go to a tarantula's home in the dome to do that."
const NO_HOME := "No tarantula lives in that home."
const NO_PIECE := "That is not a piece for a home."
const NOT_FOR_HER := "%s can't go in this home."
const NOT_YET := "You don't have %s yet."
const HAVE := "You already have %s."
const NOT_SOLD := "%s is not for sale."
const TOO_DEAR := "%s costs %s CR. You have %s CR."
const ALREADY := "That is already in this home."

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/home_decor.json"))


static func kinds() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in data.kinds:
		out.append(row.id)
	return out


static func kind_row(kind: String) -> Dictionary:
	for row: Dictionary in data.kinds:
		if row.id == kind:
			return row
	return {}


static func piece(id: String) -> Dictionary:
	for row: Dictionary in data.pieces:
		if row.id == id:
			return row
	return {}


## Whether this piece belongs in the home of this species.
static func fits(id: String, species: String) -> bool:
	var row: Dictionary = piece(id)
	return not row.is_empty() and not TankRoom.climate_of(species) in row.get("not_climates", [])


## The pieces of one kind that this species' home can have, in the data's order.
static func offered(kind: String, species: String) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in data.pieces:
		if row.kind == kind and fits(row.id, species):
			out.append(row.id)
	return out


static func _state(farm: Node) -> Dictionary:
	return farm.gem_state.get(KEY, {})


## How often the farm has done what `after` counts.
static func done(farm: Node, after: String) -> int:
	match after:
		"tarantulas":
			return farm.enclosures.size()
		"crops":
			return LinBasket.sold_in_spec(farm)
	return 0


static func owns(farm: Node, id: String) -> bool:
	var row: Dictionary = piece(id)
	if row.is_empty():
		return false
	if row.has("after"):
		return done(farm, row.after) >= int(row.count)
	return int(row.price) == 0 or id in _state(farm).get("have", [])


## Credits for one that can be bought now, or 0.
static func price(farm: Node, id: String) -> int:
	return 0 if owns(farm, id) else int(piece(id).get("price", 0))


## How a piece that comes by itself is earned, or "".
static func way(farm: Node, id: String) -> String:
	var row: Dictionary = piece(id)
	if not row.has("after") or owns(farm, id):
		return ""
	return str(data.ways[row.after]) % [SP811.integer(int(row.count)), SP811.integer(done(farm, row.after))]


## What a home has now, kind -> piece, without what its spider's home can't have: the main home keeps its
## pieces when another spider moves in.
static func picks(farm: Node, tank: String) -> Dictionary:
	var out: Dictionary = {}
	var here: Dictionary = _state(farm).get("tanks", {}).get(tank, {})
	var species: String = SpiderCare.species_of(farm, tank)
	for kind: String in here:
		if fits(here[kind], species):
			out[kind] = here[kind]
	return out


## Host: buys a piece for the farm. "" when it worked.
static func buy(farm: Node, id: String) -> String:
	var row: Dictionary = piece(id)
	if row.is_empty():
		return NO_PIECE
	if owns(farm, id):
		return HAVE % _in_line(row.name)
	if row.has("after"):
		return NOT_SOLD % row.name
	if farm.credits < int(row.price):
		return TOO_DEAR % [row.name, SP811.integer(int(row.price)), SP811.integer(farm.credits)]
	var next: Dictionary = _state(farm).duplicate(true)
	next["have"] = next.get("have", []) + [id]
	farm.add_credits(-int(row.price))
	_keep(farm, next)
	return ""


## Host: puts a piece in a home, or with "" the one it came with. "" when it worked.
static func put(farm: Node, tank: String, kind: String, id: String) -> String:
	if not SpiderCare.lives_here(farm, tank):
		return NO_HOME
	if kind_row(kind).is_empty():
		return NO_PIECE
	if id != "":
		var row: Dictionary = piece(id)
		if row.is_empty() or row.kind != kind:
			return NO_PIECE
		if not fits(id, SpiderCare.species_of(farm, tank)):
			return NOT_FOR_HER % row.name
		if not owns(farm, id):
			return NOT_YET % _in_line(row.name)
	if picks(farm, tank).get(kind, "") == id:
		return ALREADY
	var next: Dictionary = _state(farm).duplicate(true)
	var tanks: Dictionary = next.get_or_add("tanks", {})
	var here: Dictionary = tanks.get_or_add(tank, {})
	if id == "":
		here.erase(kind)
	else:
		here[kind] = id
	if here.is_empty():
		tanks.erase(tank)
	_keep(farm, next)
	return ""


static func _keep(farm: Node, next: Dictionary) -> void:
	farm.gem_state[KEY] = next
	farm.gem_pouch_changed.emit()


## A piece's name inside a sentence: "the mushroom house". Mars keeps its capital.
static func _in_line(words: String) -> String:
	return "the " + (words if words.begins_with("Mars") else words[0].to_lower() + words.substr(1))


## Saved choices without what this version can't use, so they never stop a save.
static func mended(saved: Variant) -> Dictionary:
	if not saved is Dictionary:
		return {}
	var have: Array = []
	var bought: Variant = saved.get("have")
	for id: Variant in bought if bought is Array else []:
		if id is String and not have.has(id) and int(piece(id).get("price", 0)) > 0:
			have.append(id)
	var tanks: Dictionary = {}
	var homes: Variant = saved.get("tanks")
	for tank: Variant in homes if homes is Dictionary else {}:
		if not tank is String or not homes[tank] is Dictionary or not (tank == SpiderCare.MAIN or TankRoom.HABITS.has(tank)):
			continue
		var here: Dictionary = {}
		for kind: String in kinds():
			var id: Variant = homes[tank].get(kind)
			if id is String and piece(id).get("kind") == kind:
				here[kind] = id
		if not here.is_empty():
			tanks[tank] = here
	return {} if have.is_empty() and tanks.is_empty() else {"have": have, "tanks": tanks}
