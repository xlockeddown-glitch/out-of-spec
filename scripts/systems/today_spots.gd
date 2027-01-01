class_name TodaySpots
extends RefCounted
## The same slots as the farm stands. Never start a turn or roll a book forward.

const PREFIX := "today/"
const GAMES := {
	"dew_trays": [preload("res://scripts/world/dew_trays.gd"), "Dew trays",
		"Tilt the dew tray to join the drops and fill the bottle."],
	"knock_stones": [preload("res://scripts/world/knock_stones.gd"), "Knock-knock stones",
		"Knock on the stone and find the bump that rings like the pebble."],
	"puff_boats": [preload("res://scripts/world/puff_boat.gd"), "Little boats",
		"Puff the little boat along and steer it to the flag."],
	"wash_lines": [preload("res://scripts/world/wash_line.gd"), "Wash lines",
		"Peg the loose laundry when the dot is between the posts."],
	"frost_zippers": [preload("res://scripts/world/frost_zippers.gd"), "Frost zippers",
		"Peel the frost along the crack with no gaps."],
	"core_halves": [preload("res://scripts/world/core_halves.gd"), "Split drill cores",
		"Turn the split drill core to match the bands, then slide it together."],
	"grit_sieve": [preload("res://scripts/world/grit_sieve.gd"), "Hand sieves",
		"Rock the sieve to sift the loose grit, then pick out the star."],
	"rabbit_crossings": [preload("res://scripts/world/rabbit_crossing.gd"), "Rabbit crossings",
		"Flip the bridges to help the rabbits cross without hitting an X."],
	"mug_trays": [preload("res://scripts/world/mug_trays.gd"), "Lost mugs",
		"Ask for clues and hand the caller the right mug."],
	"lins_display": [preload("res://scripts/world/lins_display.gd"), "Lin's baskets",
		"Turn the vegetables to fit them in Lin's basket and shut the lid."],
	"asterisk_says": [preload("res://scripts/world/asterisk_says.gd"), "Asterisk Says",
		"Watch Asterisk the goat and copy her moves in order."],
	"say_again_chet": [preload("res://scripts/world/say_again_chet.gd"), "Emergency radios",
		"Tune the emergency radio until the words are clear, then pick a reply."],
	"pollen_puffs": [preload("res://scripts/world/pollen_puffs.gd"), "Pollen puffs",
		"Face the breeze, catch pollen on the soft paddle and walk it to the pot."],
	"egg_runs": [preload("res://scripts/world/egg_runs.gd"), "Egg catchers",
		"Roll the wooden egg to test the brake before you try a real egg."],
}

static var place_calls := 0
static var builds := 0
static var _cache: TodaySpots

var _key: Array = []
var _sites: Dictionary[String, Dictionary] = {}
var _pages: Dictionary[String, Dictionary] = {}
var _carts_changed := false
var _deal: Array = []


## A page with no rows can mean either a quiet farm or a job well done.
static func read(farm: Node, who: String, day: int) -> Dictionary:
	if who == "" or day < 0 or day > SurveyNails.LIMIT:
		var empty: Array[Dictionary] = []
		return {"rows": empty, "finished": false}
	return _for_day(farm, day)._page(farm, who, day)


static func _for_day(farm: Node, day: int) -> TodaySpots:
	var key := [farm.get_instance_id(), farm.world_seed, Terrain.river_cut, day]
	if _cache == null or _cache._key != key:
		_cache = TodaySpots.new()
		_cache._key = key
		_cache._watch(farm)
	return _cache


static func row(farm: Node, who: String, day: int, id: String) -> Dictionary:
	for game: Dictionary in read(farm, who, day).rows:
		if game.id == id:
			return game
	return {}


static func nearest(game: Dictionary, from: Vector2) -> int:
	var best := INF
	var pick := -1
	for slot: int in game.get("places", {}):
		var gap := from.distance_squared_to(game.places[slot])
		if gap < best:
			best = gap
			pick = slot
	return pick


## The arrow checks only the chosen slot between changes to the ground.
static func still_open(farm: Node, who: String, day: int, id: String, slot: int, at: Vector2) -> bool:
	var book := id.trim_prefix(PREFIX)
	if book not in GAMES or slot in _done(farm.get(book), who, day):
		return false
	return _for_day(farm, day)._places(farm, day, book).get(slot) == at


func _watch(farm: Node) -> void:
	for changed: Signal in [farm.farm_loaded, farm.world_seed_changed, farm.terrain_changed,
			farm.structures_changed, farm.stone_changed, farm.crops_changed, farm.nails_changed,
			farm.well_changed, farm.boulders_changed]:
		changed.connect(_forget)
	farm.carts_changed.connect(_check_carts)
	_deal = ShownFirst.deal(farm)
	farm.gem_pouch_changed.connect(_check_deal.bind(farm))


func _forget() -> void:
	_sites.clear()
	_pages.clear()


## Gems are in the same book as the day's deal, and they change much more often.
func _check_deal(farm: Node) -> void:
	var now := ShownFirst.deal(farm)
	if now != _deal:
		_deal = now
		_forget()


func _check_carts() -> void:
	_carts_changed = true


func _places(farm: Node, day: int, book: String) -> Dictionary:
	# Moving carts only cover pots. PollenPuffs keeps its ground search.
	if book in _sites and not (book == "pollen_puffs" and _carts_changed):
		return _sites[book]
	if book == "pollen_puffs":
		_carts_changed = false
	var game: GDScript = GAMES[book][0]
	var sites: Dictionary[int, Vector2] = {}
	for slot: int in game.COUNT:
		place_calls += 1
		var at: Vector2 = game.place(farm, slot, day)
		if at.is_finite():
			sites[slot] = at
	if sites != _sites.get(book):
		_sites[book] = sites
		_pages.clear()
	return sites


## Read just this player's short lists. A guest can get the books before the clock.
static func _done(book: Dictionary, who: String, day: int) -> Array:
	if not book.get("day") is int or book.day != day or not book.get("done") is Dictionary:
		return []
	var slots: Variant = book.done.get(who)
	return slots if slots is Array else []


func _unchanged(farm: Node, who: String, day: int) -> bool:
	var last: Dictionary = _pages[who].done
	for book: String in GAMES:
		if last[book] != _done(farm.get(book), who, day):
			return false
	return true


func _page(farm: Node, who: String, day: int) -> Dictionary:
	if _carts_changed:
		_places(farm, day, "pollen_puffs")
	if who in _pages and _unchanged(farm, who, day):
		return _pages[who].page

	builds += 1
	var rows: Array[Dictionary] = []
	var any_sites := false
	var done: Dictionary[String, Array] = {}
	for book: String in GAMES:
		done[book] = _done(farm.get(book), who, day).duplicate()
		var sites := _places(farm, day, book)
		if sites.is_empty():
			continue
		any_sites = true
		var open := sites.duplicate()
		for slot: int in sites:
			if slot in done[book]:
				open.erase(slot)
		if open.is_empty():
			continue
		open.make_read_only()
		var game := {"id": PREFIX + book, "name": GAMES[book][1], "line": GAMES[book][2],
			"places": open, "left": open.size(), "total": sites.size()}
		game.make_read_only()
		rows.append(game)
	rows.make_read_only()
	var page := {"rows": rows, "finished": any_sites and rows.is_empty()}
	page.make_read_only()
	_pages[who] = {"done": done, "page": page}
	return page
