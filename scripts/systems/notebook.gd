class_name Notebook
extends RefCounted
## The field notebook's pages (NotebookUI draws them): what this farm and this player have
## found, caught, cooked and tamed, and "???" with a small hint for the rest. It only reads
## what the farm already keeps, and it adds nothing to a save. Totals come from the data
## files, so a new fish or recipe counts by itself. A hint says where to look, never what is
## there: no names, no coordinates. It is also the list behind the tool roll's FINDS tab
## (held). Every word here is a [PLACEHOLDER].

const FISH: StringName = &"fish"
const DEEP: StringName = &"deep"
const REGISTER: StringName = &"register"
const SPIDERS: StringName = &"tarantulas"
const RECIPES: StringName = &"recipes"
const ANIMALS: StringName = &"animals"
const COLONY: StringName = &"colony"
const JOKES: StringName = &"jokes"
const STORY: StringName = &"story"
const BLOCKS: StringName = &"blocks"
## The pages, in order: id and the words on the tab. Story sits ahead of the gauge blocks so the
## block tab stays last: turning back from the first page still lands on those blocks.
const PAGES: Array[Dictionary] = [
	{ "id": FISH, "label": "FISH" },
	{ "id": REGISTER, "label": "REGISTER" },
	{ "id": SPIDERS, "label": "TARANTULAS" },
	{ "id": RECIPES, "label": "RECIPES" },
	{ "id": ANIMALS, "label": "ANIMALS AND PETS" },
	{ "id": COLONY, "label": "COLONY FINDS" },
	{ "id": JOKES, "label": "JOKES" },
	{ "id": STORY, "label": "STORY" },
	{ "id": BLOCKS, "label": "GAUGE BLOCKS" },
]
const UNKNOWN: String = "???"
## Whose list a section is. In co-op some are each player's and some the whole farm's.
const YOURS: String = "yours alone"
## A page filled by a friend: this player can't cook the dish or call the pet themself.
const FARM_KNOWS: String = "A friend on this farm knows it"
const FARM_GIVEN: String = "Given to a friend on this farm"
const FARMS: String = "the whole farm's"

## Where to look for a spider the data gives no place or seller for.
const SPIDER_HINTS: Dictionary[String, String] = {
	"cobalt_sentinel": "Something down in the warm tunnels does not like headlights.",
	"terracotta_knee": "Someone who has walked the plateau for years may know.",
}
const SPIDER_FALLBACK: String = "Not met yet."
const SPIDER_SOLD_HINT: String = "Sold by someone who only calls on flare nights."
const PLACE_HINT: String = "Look around here: %s."
const HOMES: Dictionary[String, String] = {
	"scrub": "the scrub", "plateau_rim": "the plateau rim", "gulch": "the gulch",
}
const RECIPE_HINTS: Dictionary[String, String] = {
	"experiment": "Try things together at the experiment bench.",
	"card": "On a card in a cache, somewhere you go on foot.",
	"quest": "Someone gives it as thanks.",
}
## Colony decor is what these sources give. Shop and workshop pieces are not finds.
const FOUND_DECOR: Array[String] = ["ruin", "loot", "quest"]
const OLD_STANDARD_PREFIX: String = "old_standard"
const THANKS_HINT: String = "Someone gives it as thanks."


# --- The pages --------------------------------------------------------------------

## A page's sections: { title, whose, rows: [{ id, found, name, text }] }. A row that is not
## found has UNKNOWN for a name and its hint for a text.
static func sections(page: StringName, farm: Node, player: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = _sections(page, farm, player)
	if page in ShowAndTell.PAGES:
		ShowAndTell.mark(result, page, farm, player)
	if page == FISH:
		var fry: Array[Dictionary] = small_fry(farm, player)
		if not fry.is_empty():
			result.append(_section("SMALL FRY", YOURS, fry))
		var notes: Array[Dictionary] = []
		for i: int in Fishing.NOTES.size():
			var key: String = "note_%d" % i
			if farm.fish_paid.get(player, {}).has(key):
				notes.append(_row(key, true, "Bottle %d" % (i + 1), Fishing.NOTES[i], ""))
		if not notes.is_empty():
			result.append(_section("BOTTLE NOTES", YOURS, notes))
		var stones: Array[Dictionary] = []
		for kind: String in MiningBar.NOTES:
			if farm.fish_paid.get(player, {}).has("mine_" + kind):
				stones.append(_row("mine_" + kind, true, kind.capitalize(), MiningBar.NOTES[kind], ""))
		if not stones.is_empty():
			result.append(_section("INSIDE THE ROCK", YOURS, stones))
	return result


static func _sections(page: StringName, farm: Node, player: String) -> Array[Dictionary]:
	match page:
		JOKES:
			return _jokes(farm, player)
		FISH:
			return [_section("CATCH LOG", YOURS, _fish(farm, player))]
		REGISTER:
			var best: int = farm.skip_records.get("best", {}).get(player, 0)
			var whose: String = YOURS
			if best > 0:
				whose += "   Best skip  %d %s" % [best, "hop" if best == 1 else "hops"]
			return [_section("ODILE'S REGISTER", whose, _register(farm, player, "pucker"))]
		DEEP:
			if Fishing.knows_deep_water(farm, player):
				return [_section("Deep water", YOURS, _register(farm, player, "deep"))]
		SPIDERS:
			return [_section("MET AND KEPT", FARMS, _spiders(farm))]
		RECIPES:
			return [_section("COOKBOOK", YOURS, _recipes(farm, player))]
		ANIMALS:
			var book: Dictionary = farm.gnat_books.get(player, {})
			var n: int = book.get("total", 0)
			var line: String = "%s let go, %d of 12 kinds. Full nights %s." % [SP811.integer(n), mini(n, 12), SP811.integer(book.get("full", 0))]
			return [_section("WILD ANIMALS", FARMS, _animals(farm)), _section("COMPANIONS", YOURS, _pets(farm, player)),
				_section("GLOW GNATS", YOURS, [_row("glow_gnats", n > 0, "Glow gnats", line, "Look for jars by the house.")]),
				_fetch(farm.fetch_books.get(player, {}), farm.owned_pets(player))]
		COLONY:
			var music: Dictionary = farm.chimes.get("players", {}).get(player, {})
			var played: int = music.get("count", 0)
			var sets: int = music.get("sets", 0)
			var tally_line := "%s %s, %d of 15 titles, %s %s with all three." % [SP811.integer(played), "tune" if played == 1 else "tunes", mini(15, played), SP811.integer(sets), "day" if sets == 1 else "days"]
			var mail: PackedInt32Array = GameState.Bottles.receipts(farm.bottle_post, player)
			var bottles: Dictionary = _row("bottle_post", not mail.is_empty(), "Bottles", GameState.Bottles.summary(mail), "Look in the reeds on the West River.")
			var climbs: Dictionary = farm.slab_climbs.get(player, {})
			var line := _row("practice_slab", not climbs.is_empty(), "Practice slab",
				"%s, %s smooth" % [PracticeSlab.count(climbs.get("total", 0), "route"), SP811.integer(climbs.get("smooth", 0))],
				"Ring the bell on Phobos.")
			var foot: Array[Dictionary] = [line]
			var chart: Dictionary = farm.echo_charts.get(player, {})
			if not chart.is_empty():
				foot.append(_row("echo", true, "Echo holes", "%s charted, %d of 15 answers, %s with all three" % [
					PracticeSlab.count(chart.total, "hole"), mini(15, chart.total), PracticeSlab.count(chart.full, "day")], ""))
			var record: Dictionary = FalseWeight.row(farm.false_weights, player)
			var summary: String = "%s %s put right, %s neat, %d of 12 lines." % [SP811.integer(record.count), "set" if record.count == 1 else "sets", SP811.integer(record.neat), mini(12, record.count)]
			var belt := _small_finds(farm, Shuttle.BELT, player)
			belt.append(_row("false_weight", record.count > 0, "Brass weights", summary, "The belt outpost. Two sets a day." if FalseWeight.daily(farm, player) == 2 else "The belt outpost. Three sets a day."))
			return [_section("CREW LOGS", FARMS, _logs(farm)), _section("OLD STANDARDS", FARMS, _old_standards(farm)),
				_section("THINGS FOR THE HOUSE", FARMS, _decor(farm)), _section("SHOPPING LISTS", FARMS, _lists(farm)),
				_section("ODD SOCKS", FARMS, _socks(farm)), _section("KITES", YOURS, _kites(farm, player)),
				_section("STAR PICTURES", YOURS, _stars(farm, player)), _section("TOWN LIGHTS", FARMS, _lamps(farm.lamp_strings, player)), _section("CROCKERY", FARMS, _crockery(farm)), _shapes(farm), _snow(farm, player), _section("ON FOOT", YOURS, foot), _section("LOST PROPERTY", YOURS, _cases(farm, player)), _section("LONG JUMP", FARMS, _long_jump(farm)),
				_section("PHOBOS STATION", YOURS, _small_finds(farm, Shuttle.PHOBOS, player)), _section("DEIMOS OUTPOST", YOURS, _small_finds(farm, Shuttle.DEIMOS, player)),
				_section("BELT OUTPOST", YOURS, belt), _section("FROSTLINE BASE", YOURS, _small_finds(farm, Shuttle.OUTER_MOONS, player)),
				_section("HULLABALOO", YOURS, _small_finds(farm, Shuttle.HULLABALOO, player)),
				_section("YOUR OWN MOON", YOURS, _small_finds(farm, Shuttle.OWN, player)),
				_section("OLD SUITS", YOURS, _suits(farm, player)), _section("SURVEY NAILS", YOURS, _survey(farm, player)),
				_section("PLAY IT BACK", YOURS, [_row("chimes", played > 0, "Chimes", tally_line, "The Hullabaloo square. Three tunes a day.")]),
				_section("BOTTLE POST", YOURS, [bottles]), _section("SAND CASTLES", YOURS, _castles(farm, player))]
		STORY:
			return [_section("THE STORY SO FAR", FARMS, _story(farm))]
		BLOCKS:
			return [_section("THE %s-PIECE SET" % SP811.integer(GaugeSet.size_count()), FARMS, _blocks(farm))]
	return []


## [found, total] over a page's sections, or over one section in a list.
static func tally(of: Array[Dictionary]) -> Array[int]:
	var found: int = 0
	var total: int = 0
	for section: Dictionary in of:
		for row: Dictionary in section["rows"]:
			total += 1
			found += 1 if row["found"] else 0
	return [found, total]


static func _section(title: String, whose: String, rows: Array[Dictionary]) -> Dictionary:
	return { "title": title, "whose": whose, "rows": rows }


static func _row(id: String, found: bool, name: String, text: String, hint: String) -> Dictionary:
	return { "id": id, "found": found, "name": name if found else UNKNOWN, "text": text if found else hint }


static func _castles(farm: Node, player: String) -> Array[Dictionary]:
	var names: Array = GameState.Castles.SHAPES + ["Two flags", "Perfect castle", "Proud heap"] + GameState.Castles.FINDS
	var notes := ["A round one with no corners.", "A square one with four corners.", "A star with five points.",
		"You built this one with a friend.", "All three pats were just right.", "It's lumpy, but it's yours.",
		"The river wore it smooth.", "A tiny fan made of stone.", "It moved in and waved both claws."]
	var tally: PackedInt32Array = farm.sand_castles.get("players", {}).get(player, PackedInt32Array([0, 0, 0]))
	var rows: Array[Dictionary] = []
	for i: int in names.size():
		var hint := "Try a fresh plot or a new day."
		if i < 3:
			hint = "Use the %s bucket by the West River." % String(names[i]).to_lower()
		elif i < 6:
			hint = ["Share a castle with a friend.", "Land all three pats in the band.", "Miss the band three times."][i - 3]
		rows.append(_row("castle_%d" % i, (tally[2] & (1 << i)) != 0, names[i], notes[i], hint))
	# Digging or building can fill every shelf. Keep the stickers and say how to get the sand back.
	if Terrain.river_cut and not GameState.Castles.site(farm).is_finite():
		rows[0].text = "The sand has no room. Fill holes or clear crops, stones or buildings by the West River."
	return rows


## Only the open tab reads the eight small records. Put the jokes we know first.
static func _jokes(farm: Node, player: String) -> Array[Dictionary]:
	var heard: Array[Dictionary] = []
	var missing: Array[Dictionary] = []
	var stickers: Array[Dictionary] = []
	var groans: int = 0
	for id: String in Jokes.PEOPLE:
		var own := NpcMoods.bond(farm, id, player)
		groans += int(own.has("groan"))
		var rows: Dictionary = Jokes.words(id).rows
		for key: String in rows:
			var full := id + "/" + key
			if key in own.get("heard", {}):
				var row: Array = rows[key]
				heard.append(_row(full, true, NpcMoods.definition(id).name, row[1] + " " + row[2], ""))
			else:
				missing.append(_row(full, false, "", "", "Ask someone for a joke."))
	for n: int in range(10, heard.size() + missing.size() + 1, 10):
		stickers.append(_row("laugh_%d" % n, heard.size() >= n, "%d jokes" % n, "Heard from friends.", "Hear %d different jokes." % n))
	var progress := "A groan from %d of %d friends." % [groans, Jokes.PEOPLE.size()]
	stickers.append(_row("chorus", groans == Jokes.PEOPLE.size(), "A full chorus", progress, progress))
	return [_section("STICKERS", YOURS, stickers), _section("JOKES", YOURS, heard + missing)]


static func _kites(farm: Node, player: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var designs: Dictionary = Kites.designs()
	for id: String in designs:
		var kite: Array = designs[id]
		rows.append(_row("kite_" + id, Kites.owned(farm, player, id), kite[0], kite[1], kite[1]))
	return rows


static func _fish(farm: Node, player: String) -> Array[Dictionary]:
	var spots: Dictionary = {}
	for spot: Dictionary in DataManager.get_records(&"fish", "spots"):
		spots[str(spot["id"])] = str(spot["name"])
	var out: Array[Dictionary] = []
	for line: Dictionary in Fishing.log_lines(farm, player):
		var fish: Dictionary = Fishing.species(line["id"])
		var where: PackedStringArray = []
		for spot_id: Variant in fish.get("spots", []):
			where.append(spots.get(str(spot_id), "somewhere wet"))
		var bites: String = Fishing.when_text(line["id"])
		var hint: String = PLACE_HINT % (" or ".join(where) + (", " + bites if bites != "" else ""))
		out.append(_row(line["id"], line["known"], line["name"], line["text"], hint))
	return out


## Like bottle notes, fry add a row only when found. A full log stays full.
static func small_fry(farm: Node, player: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: StringName in Fishing.page_ids("fry"):
		var best: Dictionary = Fishing.log_entry(farm, player, id)
		if not best.is_empty():
			var fish: Dictionary = Fishing.species(id)
			var text: String = "Best %s cm. %s" % [SP811.number(best.best_cm, 1), fish.card]
			rows.append(_row(String(id), true, fish.name, text, ""))
	return rows


static func _register(farm: Node, player: String, page: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in Fishing.page_ids(page):
		var fish: Dictionary = Fishing.species(String(id))
		var entry: Dictionary = Fishing.log_entry(farm, player, String(id))
		var text: String = ""
		if not entry.is_empty():
			text = "Best %s cm. %s" % [SP811.number(float(entry["best_cm"]), 1), fish["card"]]
		var hint: String = Fishing.spot_name(fish.spots[0]) if page == "deep" else fish["hint"]
		out.append(_row(String(id), not entry.is_empty(), fish["name"], text, hint))
	return out


## The species a farm can keep: the one it starts with and those it can meet. The data also
## has species no one can meet yet, and a page that can't be filled would not be fair.
static func _spiders(farm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spider: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		var id: String = str(spider["id"])
		var starts: bool = StringName(id) == farm.dome_species_id
		if not starts and not StringName(id) in farm.CATCHABLE:
			continue
		var text: String = str(spider.get("scientific_name", "In the farm's care"))
		if str(farm.enclosure_origins.get(id, "")) == farm.ORIN_ORIGIN:
			text = farm.ORIN_LINE
		out.append(_row(id, starts or farm.is_caught(id), str(spider["common_name"]), text, _spider_hint(farm, spider)))
	return out


static func _spider_hint(farm: Node, spider: Dictionary) -> String:
	var id: String = str(spider["id"])
	if id in farm.kestrel_spiders():
		return SPIDER_SOLD_HINT
	var place: Variant = spider.get("found_in")
	if place is String and place != "":
		return PLACE_HINT % str(DataManager.get_record(&"zones", place, "zones").get("name", "a long way out"))
	return SPIDER_HINTS.get(id, SPIDER_FALLBACK)


static func _recipes(farm: Node, player: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in Cooking.recipe_ids():
		var recipe: Dictionary = Cooking.recipe(id)
		var needs: int = int(recipe["min_level"])
		var cooked: int = Cooking.cooked_count(farm, player, id)
		var text: String = "Not cooked yet"
		if cooked > 0:
			text = "Cooked once" if cooked == 1 else "Cooked %s times" % SP811.integer(cooked)
		elif Cooking.level(farm, player) < needs:
			text = "Learned. Needs Cooking level %s" % SP811.integer(needs)
		var known: bool = Cooking.is_known(farm, player, id)
		if not known and _farm_has_recipe(farm, recipe, id):
			known = true
			text = FARM_KNOWS
		out.append(_row(id, known, Cooking.dish_name(id), text,
			RECIPE_HINTS.get(str(recipe["how_learned"]), "Comes at Cooking level %s." % SP811.integer(needs))))
	return out


## A recipe from a cache or as thanks goes only to the players there when it is found, so a friend who joins
## later could never fill that page: anyone on the farm knowing it fills it for all. One known from the
## start, or found by experiment, stays each player's own.
static func _farm_has_recipe(farm: Node, recipe: Dictionary, id: String) -> bool:
	if not str(recipe["how_learned"]) in ["card", "quest"]:
		return false
	for player: Variant in farm.recipes_known:
		if (farm.recipes_known[player] as Dictionary).has(id):
			return true
	return false


static func _animals(farm: Node) -> Array[Dictionary]:
	var most: int = int(farm.animal_trust_rule("max", 5.0))
	var out: Array[Dictionary] = []
	for id: String in farm.animal_group_ids():
		var group: Dictionary = farm.animal_group(id)
		out.append(_row(id, _knows_animal(farm, id), str(group["name"]),
			"Trust %s of %s" % [SP811.integer(farm.animal_trust(id)), SP811.integer(most)],
			"Leave feed by %s." % HOMES.get(str(group.get("home_kind", "")), "the farm's edge")))
	var words: Dictionary = DataManager.get_value(&"animals", "meetings")
	for kind: String in Meetings.KINDS.keys() + Meetings.CAVES.keys() + Meetings.ROOMS.keys() + MoonMeetings.KINDS.keys():
		var spec: Dictionary = Meetings.KINDS.get(kind, {})
		var known: bool = farm.action_counts.values().any(func(done: Dictionary) -> bool: return done.has("meet_" + kind))
		var hint: String = words.room if kind in Meetings.ROOMS else words.underground
		if kind in MoonMeetings.KINDS:
			hint = words[kind].get("hint", words.moon)
		if not spec.is_empty():
			hint = words.night if spec.night else (words.ring if spec.ring else words.near)
		out.append(_row(kind, known, words[kind].name, words[kind].verb, hint))
	return out


## Fed, weighed or tamed. Trust alone can fall back to 0, so what is kept for good counts too.
static func _knows_animal(farm: Node, id: String) -> bool:
	var group: Dictionary = farm.animal_state(id)
	if group.get("ever_fed", false) or group.get("fed_today", false) or int(group.get("trust", 0)) > 0:
		return true
	if int(farm.survey_weighings.get(id, 0)) > 0:
		return true
	var pet: String = Pets.for_animal(id)
	for player: Variant in farm.player_pets:
		if farm.owned_pets(str(player)).has(pet):
			return true
	for player: Variant in farm.action_counts:
		if (farm.action_counts[player] as Dictionary).has(Pets.source("feed", pet)):
			return true
	return false


static func _fetch(book: Dictionary, owned: Dictionary) -> Dictionary:
	var rows: Array[Dictionary] = []
	for pet: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
		# As in _pets(): one from Kestrel has a row only once it is yours, or has played.
		if Pets.is_bought(pet.id) and not owned.has(pet.id) and not book.get("pets", {}).has(pet.id):
			continue
		rows.append(_row("fetch_" + pet.id, book.get("pets", {}).has(pet.id), pet.name,
			PetFollower.FETCH_LINES[pet.id][0], "Throw a toy for a new playmate."))
	for i: int in PetFetch.FINDS.size():
		var item: String = PetFetch.FINDS[i]
		rows.append(_row("fetch_find_%d" % i, book.get("finds", {}).has(item), item,
			"My pet brought this back.", "Keep playing. A pet may find something."))
	return _section("FETCH", "%s   Best in a row  %s" % [YOURS, SP811.integer(book.get("best", 0))], rows)


static func _pets(farm: Node, player: String) -> Array[Dictionary]:
	var owned: Dictionary = farm.owned_pets(player)
	var out: Array[Dictionary] = []
	for pet: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
		var id: String = str(pet["id"])
		# Kestrel's are bought, not found: the page has a row for one only once it is yours.
		if Pets.is_bought(id) and not owned.has(id):
			continue
		var hint: String = "A gift. This one can't be tamed."
		if not pet.get("reward_only", false) and not Pets.is_bought(id):
			hint = ("Win its trust first. Needs Taming level %s." if int(pet["trust"]) > 0
				else "It has to live in the dome first. Needs Taming level %s.") % SP811.integer(int(pet["min_level"]))
		var text: String = "Out with you" if farm.active_pet(player) == id else "At home"
		var had: bool = owned.has(id)
		if not had and pet.get("reward_only", false) and _farm_has_pet(farm, id):
			had = true
			text = FARM_GIVEN
		out.append(_row(id, had, str(pet["name"]), text, hint))
	return out


## A gift pet goes only to the players there when it is given, so it fills the page for every player.
static func _farm_has_pet(farm: Node, id: String) -> bool:
	for player: Variant in farm.player_pets:
		if farm.owned_pets(str(player)).has(id):
			return true
	return false


static func _stars(farm: Node, player: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var next: Dictionary = {}
	# Between dawn and the 06:00 turn the day index still names the night that has just ended.
	var first: int = GameClock.get_day_index()
	if GameClock.get_hour() >= StarCase.dawn_hour() and GameClock.get_hour() < GameClock.DAY_START_HOUR:
		first += 1
	var count: int = StarPictures.pictures().size()
	for day: int in range(first, first + count + 4):
		for id: String in StarPictures.deal(farm.world_seed, day):
			if not next.has(id):
				next[id] = day
	for row: Dictionary in StarPictures.pictures():
		var hint: String = "Star camp some night soon, after dark if clear."
		if next.has(row.id):
			hint = "Star camp on day %s, after dark if clear." % SP811.integer(next[row.id])
		rows.append(_row("sky_" + row.id, row.id in farm.star_finds.get(player, []), row.title, row.line, hint))
	return rows


static func _lamps(book: Dictionary, player: String) -> Array[Dictionary]:
	var total: int = book.get("total", 0)
	var neat: int = book.get("players", {}).get(player, {}).get("neat", 0)
	var rows: Array[Dictionary] = []
	var next := "All up"
	for step: int in GameState.Lamps.STEPS:
		if total < step and next == "All up":
			next = "Next at %d" % step
		var words := "Mend %d in Hullabaloo." % step
		rows.append(_row("strand_%d" % step, total >= step, "String %d" % (rows.size() + 1), "Hung at %d." % step, words))
	rows[0].text = "%s mended. %s. %s neat by you." % [SP811.integer(total), next, SP811.integer(neat)]
	return rows


static func _snow(farm: Node, player: String) -> Dictionary:
	var found: Array = farm.snow_play.get(player, {}).get("found", [])
	var names := ["Snow angel", "Holding hands", "Tall friend", "Round friend", "Tiny friend", "The lean", "Hat guest"]
	var notes := ["A whole set of wings.", "Two friends, four wings.", "Can see over the others.", "Ready to roll.",
		"Just the right size.", "It leans a little to one side.", "A bird helped with the top."]
	var rows: Array[Dictionary] = []
	for i: int in SnowPlay.FINDS.size():
		var hint := "Try the soft snow east of the snowbank." if i < 2 else "Visit the stands by the snowbank."
		rows.append(_row("snow_%d" % i, SnowPlay.FINDS[i] in found, names[i], notes[i], hint))
	return _section("SNOW FRIENDS", YOURS, rows)

static func _shapes(farm: Node) -> Dictionary:
	# The side is told once the farm has laid its ground: opening a page must not stop the game to lay it.
	var today: String = ""
	if FarmBorders.ground_known(farm.world_seed):
		OldShapes.sites(farm.world_seed, GameClock.get_day_index())
		today = "   Today: %s of the farm." % ["south", "east", "north", "west"][OldShapes.side]
	var rows: Array[Dictionary] = []
	for item: String in OldShapes.NOTES:
		rows.append(_row("shape_" + item, item in farm.old_shapes.get("found", []), item, OldShapes.NOTES[item], "still under the dust"))
	return _section("OLD SHAPES", FARMS + today, rows)

static func _crockery(farm: Node) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for item: String in Crockery.WARE:
		rows.append(_row("pot_" + item, item in farm.crockery.get("shelf", []), item, Crockery.WARE[item][1], "not mended yet"))
	return rows


static func _lists(farm: Node) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for paper: Dictionary in DataManager.get_records(&"shopping_lists", "lists"):
		rows.append(_row(paper.id, paper.id in farm.shopping_lists, paper.title, paper.text, "You haven't found this list yet. Look around the farm."))
	return rows


static func _logs(farm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		var read: Array = _area_saved(farm, area_id).get("logs", [])
		for entry: Dictionary in area.logs:
			var id: String = str(entry["id"])
			out.append(_row(id, read.has(id), str(ColonyRuin.log_entry(id).get("title", "A crew log")),
				"Read in the %s" % place_name(area), PLACE_HINT % place_name(area)))
	return out


static func _old_standards(farm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var givers: Dictionary = _givers("items")
	for id: String in givers:
		if id.begins_with(OLD_STANDARD_PREFIX):
			out.append(_row(id, farm.colony_item_count(id) > 0 or _any_opened(farm, givers[id]), item_name(id),
				"Found in the %s" % _giver_places(givers[id]), PLACE_HINT % _giver_places(givers[id])))
	return out


static func _cases(farm: Node, player: String) -> Array[Dictionary]:
	var row: Dictionary = farm.stray_cases.get("players", {}).get(player, {})
	var n: int = row.get("opened", 0)
	var counts := "%s opened, %s clean, %d of 12 things" % [SP811.integer(n), SP811.integer(row.get("clean", 0)), mini(12, n)]
	return [_row("stray_cases", n > 0, "Stray cases", counts, "Try the luggage trolley on Deimos.")]


static func _long_jump(farm: Node) -> Array[Dictionary]:
	var cm: int = int(farm.moon_play.get("record", {}).get("cm", 0))
	return [_row("moon_long_jump", cm > 0, "Long jump", "The farm's longest jump is %s." % MoonPlay.meters(cm), "Try the long jump on Deimos.")]



static func _small_finds(farm: Node, place: String, player: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var found := DriftFinds.found(farm, place, player)
	for kind: String in DriftFinds.kinds(place):
		var find := DriftFinds.spec(kind)
		out.append(_row(DriftFinds.SOURCE + kind, kind in found, find.name, find.line, DriftFinds.word("book_hint", place)))
	return out


static func _suits(farm: Node, player: String) -> Array[Dictionary]:
	var row: Dictionary = farm.suit_rows.get(player, {})
	var count: int = row.get("count", 0)
	return [_row("suits", count > 0, ("%s suit mended" if count == 1 else "%s suits mended") % SP811.integer(count),
		"%s neat, %d of 12 tags" % [SP811.integer(row.get("neat", 0)), mini(count, 12)], "Try the clothes rail at Frostline.")]


static func _socks(farm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pair: String in AiringCupboard.PAIRS:
		var count := AiringCupboard.halves(farm.odd_socks.found, pair)
		out.append(_row(pair, count > 0, AiringCupboard.line(pair + "_name"),
			AiringCupboard.line(pair if count == 2 else "half"), AiringCupboard.line("hint")))
	return out


static func _survey(farm: Node, player: String) -> Array[Dictionary]:
	var progress: Dictionary = farm.survey_rows.get(player, {})
	var total: int = progress.get("total", 0)
	var text: String = "Nails found %s. Notes met %s of 15. Days with all three %s." % [
		SP811.integer(total), SP811.integer(mini(total, 15)), SP811.integer(progress.get("complete", 0))]
	return [_row("survey_nails", total > 0, "Survey nails", text, "Look for marks on the ground.")]


static func _decor(farm: Node) -> Array[Dictionary]:
	var placed: Dictionary = {}
	for entry: Variant in farm.house_state.get("pieces", []):
		if entry is Dictionary:
			placed[str((entry as Dictionary).get("piece", ""))] = true
	var givers: Dictionary = _givers("decor")
	var out: Array[Dictionary] = []
	for piece: Dictionary in House.pieces():
		if not str(piece.get("source", "")) in FOUND_DECOR:
			continue
		var id: String = str(piece["id"])
		var from: Array = givers.get(id, [])
		var stock: int = farm.decor_stock(id)
		# A piece leaves the stock when it is put up, so the house and the opened caches count too.
		out.append(_row(id, stock > 0 or placed.has(id) or _any_opened(farm, from), str(piece["name"]),
			"Up in the house" if placed.has(id) else ("In the house store" if stock > 0 else "Found"),
			PLACE_HINT % _giver_places(from) if not from.is_empty() else THANKS_HINT))
	return out


## The story chapters, in the order of the data. Open or not is the farm's own rule. Listing one
## here does not mark it seen: the card can still come by itself, once, later.
static func _story(farm: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for chapter: Dictionary in StoryChapters.all():
		var id: String = str(chapter.get("id", ""))
		out.append(_row(id, StoryChapters.is_open(farm, id), str(chapter.get("title", "")),
			str(chapter.get("line", "")), str(chapter.get("hint", ""))))
	return out


static func _blocks(farm: Node) -> Array[Dictionary]:
	var held: Dictionary = farm.gauge_pieces()
	var out: Array[Dictionary] = []
	for index: int in GaugeSet.size_count():
		var size: String = "%s in" % SP811.number(GaugeSet.size_in(index), 4)
		out.append(_row(size, held.has(index), size,
			"Grade %s" % GaugeSet.GRADES[held[index]] if held.has(index) else "", "%s, not found yet" % size))
	return out


# --- Where finds come from ----------------------------------------------------------

## An on-foot area's name as a place: "ICE CAVES CRAWLSPACE" reads "Ice Caves Crawlspace",
## and both decks of a ruin read the same.
static func place_name(area: WalkArea) -> String:
	var title: String = area.title.get_slice(" - ", 0)
	return title.capitalize() if title == title.to_upper() else title


## What the caches of every on-foot area hold of one `kind` ("items" or "decor"):
## id -> [[area id, cache id], ...].
static func _givers(kind: String) -> Dictionary:
	var out: Dictionary = {}
	for area_id: String in WalkArea.ids():
		for cache: Dictionary in WalkArea.get_area(area_id).caches:
			for id: Variant in (cache["reward"] as Dictionary).get(kind, []):
				(out.get_or_add(str(id), []) as Array).append([area_id, str(cache["id"])])
	return out


static func _any_opened(farm: Node, from: Array) -> bool:
	return from.any(func(at: Array) -> bool: return (_area_saved(farm, at[0]).get("looted", []) as Array).has(at[1]))


static func _giver_places(from: Array) -> String:
	var names: PackedStringArray = []
	for at: Array in from:
		var name: String = place_name(WalkArea.get_area(at[0]))
		if not name in names:
			names.append(name)
	return " or ".join(names)


static func _area_saved(farm: Node, area_id: String) -> Dictionary:
	var saved: Variant = farm.walk_areas.get(area_id, {})
	return saved if saved is Dictionary else {}


# --- What is held (the tool roll's FINDS tab) ------------------------------------------

## A found item's name, wherever the data keeps it. Never a bare id.
static func item_name(id: String) -> String:
	var name: String = str(DataManager.get_value(&"items", id + "/display_name", ""))
	if name != "":
		return name
	if not Cooking.ingredient(id).is_empty():
		return Cooking.ingredient_name(id)
	return str(DataManager.get_record(&"trade_rates", FabRules.COLLECTIBLE_INPUT + id, "goods").get("display_name", id.replace("_", " ").capitalize()))


## Everything held that the tool roll's other tabs leave out: { id, name, count, detail }.
## What the player carries comes first, then what the farm shares.
static func held(farm: Node, player: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var catch_of: Dictionary = {}
	for fish: Dictionary in Fishing.fish_items(farm, player):
		var kind: Array = catch_of.get_or_add(fish["species"], [fish["name"], 0, 0.0])
		kind[1] += 1
		kind[2] = maxf(kind[2], fish["length_cm"])
	for id: String in catch_of:
		_hold(out, "fish:" + id, catch_of[id][0], catch_of[id][1], "Yours. Longest %s cm" % SP811.number(catch_of[id][2], 1))
	var pouch := Gems.pouch(farm, player)
	var stones: Dictionary = {}
	for index: int in pouch.size():
		# One row for each label, so the rows never tell two like stones apart or say a name is wrong.
		stones.get_or_add(Gems.label(pouch[index]), []).append(index)
	for label: String in stones:
		# The first pouch position is where the picture comes from.
		var carats: String = Gems.carats_of(stones[label].map(func(index: int) -> Dictionary: return pouch[index]))
		_hold(out, "gem:%d" % stones[label][0], label, stones[label].size(), "In your gem pouch, %s" % carats)
	var dishes: Dictionary = farm.dishes_held.get(player, {})
	for id: String in dishes:
		_hold(out, "dish:" + id, Cooking.dish_name(id), int(dishes[id]), "Yours, ready to eat")
	for reward: Dictionary in DataManager.get_records(QuestEngine.TABLE, QuestEngine.ONE_USE_REWARDS):
		var id: String = str(reward["id"])
		_hold(out, "one_use:" + id, QuestEngine.one_use_name(id), farm.one_use_count(id, player), "Used up the next time it fits")
	for id: String in farm.walk_collectibles:
		if id != farm.TRACTOR_PART_ID:  # On the supplies tab.
			_hold(out, "item:" + id, item_name(id), int(farm.walk_collectibles[id]),
				"For the kitchen" if not Cooking.ingredient(id).is_empty() else "In the farm's store")
	for made: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
		var id: String = str(made["output_id"])
		if made["output_store"] == "tools":
			_hold(out, "tool:" + id, str(made["display_name"]), int(farm.tools.get(id, 0)), "Workshop tool")
		elif made["output_store"] == "parts":
			_hold(out, "part:" + id, str(made["display_name"]), int(farm.parts.get(id, 0)), "Workshop part")
	for bed: Dictionary in Substrates.all():
		_hold(out, "bed:" + str(bed["id"]), str(bed["name"]), int(farm.substrate_stock.get(bed["id"], 0)), "Bedding for a tank")
	_hold(out, "feed", "Animal feed", farm.feed_bin_total(), "Leftovers in the feed bin")
	_hold(out, "ice_cores", "Ice cores", farm.ice_cores_held, "In the cold box, for OIRM")
	_hold(out, "deep_ice_cores", "Deep ice cores", farm.deep_ice_cores_held, "In the cold box, for OIRM")
	_hold(out, "camp_supplies", "Camp supplies", farm.camp_supplies, "One for each night out")
	_hold(out, "mine_props", "Shoring props", farm.mine_props, "For the Colony Mine")
	_hold(out, "mine_fans", "Fans", farm.mine_fans, "For the Colony Mine")
	for piece: Dictionary in House.pieces():
		_hold(out, "decor:" + str(piece["id"]), str(piece["name"]), farm.decor_stock(str(piece["id"])), "For the house")
	return out


static func _hold(out: Array[Dictionary], id: String, name: String, count: int, detail: String) -> void:
	if count > 0:
		out.append({ "id": id, "name": name, "count": SP811.integer(count), "detail": detail })
