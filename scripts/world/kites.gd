class_name Kites
extends RefCounted

const REACH: float = 2.5
const SECONDS: float = 30.0
const CLIMB: float = 28.0
const DAILY: int = 3
const TOP: Array[int] = [14, 21, 28]
const WINDS: Array[String] = ["Calm", "Steady", "Lively"]
const MIDDLE: float = 0.32
const LEAD: float = 1.25
const DUST: String = "It's too dusty to fly a kite today."
const FUN: String = "Just for fun now. No more XP today."

var wind: int
var age: float = 0.0
var side: float = 0.0
var height: float = 0.0
var best: float = 0.0

static func rack(world_seed: int) -> Vector2:
	# Even the feet stay in the mast's own clear cell.
	return EnvScatter.fixed_props(world_seed)[0].at + Vector2(-0.6, 0.45)

static func breeze(world_seed: int, day: int, hour: int) -> int:
	# Rotate each group of three so even a short visit can see every wind.
	return (SurfaceScatter.cell_hash(world_seed, day, floori(hour / 3.0), 744) + hour) % 3

static func current(world_seed: int) -> int:
	return breeze(world_seed, GameClock.get_day_index(), floori(GameClock.get_hour()))

func gust(ahead: float = 0.0) -> int:
	var t: float = snappedf(age + ahead, 0.00001)
	if t < LEAD or t >= CLIMB:
		return 0
	return 1 if floori((t - LEAD) / (5.0 - wind)) % 2 == 0 else -1

func step(delta: float, lean: float) -> void:
	# Small steps keep long frames from swallowing a warning or a turn.
	while delta > 0.0 and age < SECONDS:
		var dt: float = minf(delta, 0.025)
		if age < CLIMB:
			side = clampf(side + (gust() * (0.36 + wind * 0.24) + lean) * dt, -1.0, 1.0)
			height = clampf(height + dt * (TOP[wind] / CLIMB if absf(side) <= MIDDLE else -0.35), 0.0, TOP[wind])
			best = maxf(best, height)
		else:
			height *= maxf(0.0, 1.0 - dt / (SECONDS - age))
			side = move_toward(side, 0.0, dt)
		age += dt
		delta -= dt

static func designs() -> Dictionary:
	return DataManager.get_value(&"skills", "kites")

static func owned(farm: Node, who: String, id: String) -> bool:
	return designs().has(id) and (id == "hen" or id in farm.kite_books.get(who, {}).get("won", []))

static func earned(id: String, high: int, air: Dictionary) -> bool:
	match id:
		"sock": return true
		"kettle": return high >= 10
		"wheel": return air.wind == 2
		"moth": return air.dusk
		"turnip": return high >= 24
	return false

static func paid(farm: Node, who: String, day: int) -> int:
	var book: Dictionary = farm.kite_books.get(who, {})
	return book.paid if book.get("day") == day else 0

static func near_rack(farm: Node, who: String) -> bool:
	return farm.place_of(who) == ZonePresence.FARM and not farm._walkers().is_riding(who) and ClaimCase.foot_of(farm, who).distance_to(rack(farm.world_seed)) <= REACH

static func storm(farm: Node) -> bool:
	return Weather.storm_on(farm.world_seed, GameClock.get_day_index())

static func allowed(farm: Node, who: String) -> bool:
	return not FarmCommands.guest and near_rack(farm, who) and not storm(farm)

static func settle(farm: Node, who: String, air: Dictionary, high: int) -> String:
	var count: int = paid(farm, who, air.day)
	var won: Array[String] = []
	for id: String in designs():
		if id != "hen" and (owned(farm, who, id) or earned(id, high, air)):
			won.append(id)
	var xp: int = 0
	if count < DAILY:
		count += 1
		xp = 1 + int(high >= 10) + int(high >= 20)
	farm.kite_books[who] = {"day": air.day, "paid": count, "won": won}
	if high > farm.kite_best.get("height", 0):
		farm.kite_best = {"height": high, "name": Loadout.clean_name(CoopUI.player_name(who, farm))}
	farm.kite_air.erase(who)
	farm.add_skill_xp(who, "stamina", xp, "fly_kite")
	var line: String = "Best height %d meters." % high
	if xp > 0:
		line += " %d Stamina XP." % xp
	if paid(farm, who, GameClock.get_day_index()) == DAILY:
		line += " " + FUN
	return line

static func valid(books: Variant, best_row: Variant) -> bool:
	if not books is Dictionary or books.size() > GameState.MAX_KNOWN_GUESTS + 1 or not best_row is Dictionary:
		return false
	for who: Variant in books:
		var book: Variant = books[who]
		if not who is String or who.is_empty() or who.length() > CoopSession.MAX_TEXT or not book is Dictionary or book.size() != 3:
			return false
		if not book.get("day") is int or book.day < 0 or book.day > 10000000 or not book.get("paid") is int or book.paid < 0 or book.paid > DAILY:
			return false
		if not book.get("won") is Array or book.won.size() > 16:
			return false
		# Retired designs can stay in an old book until the next flight.
		for id: Variant in book.won:
			if not id is String or id.length() > 32 or not id.is_valid_identifier() or book.won.count(id) != 1:
				return false
	return best_row.is_empty() or (best_row.size() == 2 and best_row.get("height") is int and best_row.height > 0 and best_row.height <= TOP.max()
		and best_row.get("name") is String and best_row.name.length() <= Loadout.MAX_NAME and best_row.name != "" and Loadout.clean_name(best_row.name) == best_row.name)

static func valid_air(flights: Variant) -> bool:
	if not flights is Dictionary or flights.size() > CoopSession.MAX_PLAYERS:
		return false
	for who: Variant in flights:
		var air: Variant = flights[who]
		if not who is String or who.is_empty() or who.length() > CoopSession.MAX_TEXT or not air is Dictionary or air.size() != 7:
			return false
		if not air.get("id") is String or not designs().has(air.id) or not air.get("dusk") is bool:
			return false
		for field: String in ["start", "day", "wind", "height", "side"]:
			if not air.get(field) is int:
				return false
		if air.start < 0 or air.day < 0 or air.wind not in [0, 1, 2] or air.height < 0 or air.height > TOP[air.wind] or air.side < -100 or air.side > 100:
			return false
	return true
