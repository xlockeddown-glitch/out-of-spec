class_name FirstWheels
extends RefCounted

const BOARD := "board"
const SCOOTER := "scooter"
const ELECTRIC := "electric"
const TRAIL := BuiltWheels.TRAIL
const ATV := BuiltWheels.ATV
const MOTORCYCLE := BuiltWheels.MOTORCYCLE
const MINE_CART := BuiltWheels.MINE_CART
const ELECTRIC_CR := 240
const RANGE_M := 2000.0
const SPEEDS := {
	TRAIL: BuiltWheels.RIDES[TRAIL].speeds,
	ATV: BuiltWheels.RIDES[ATV].speeds,
	MOTORCYCLE: BuiltWheels.RIDES[MOTORCYCLE].speeds,
	MINE_CART: BuiltWheels.RIDES[MINE_CART].speeds,
	BOARD: {"path": 8.5, "open": 5.0, "limit": 9.5},
	SCOOTER: {"path": 10.0, "open": 6.0, "limit": 11.0},
	ELECTRIC: {"path": 13.0, "open": 8.0, "limit": 14.0},
}
const PRICE_CR := 80
const DAILY_XP := 30
const HOUR := 60.0 / 1440.0
const BIG := "That one reads high all the way round, so it's only bigger. Look for the needle that moves the most."
const ROUND := "That needle barely budged, Doc. Check how far each needle moves."
const FIXED := "New bearing, new wheel. She's yours. Roads and paths are best."


static func powered(kind: String) -> bool:
	return kind == ELECTRIC or (kind in BuiltWheels.RIDES and kind != MINE_CART)


static func owns(rows: Dictionary, who: String, kind: String) -> bool:
	return kind in rows.get(who, {}).get("owned", [])


static func valid(rows: Dictionary, left: Dictionary, guests: Array, day: int, used: Dictionary = {}) -> bool:
	if rows.size() > GameState.MAX_KNOWN_GUESTS + 1 or left.size() > rows.size() or used.size() > rows.size():
		return false
	for who: Variant in rows:
		var row: Variant = rows[who]
		if not who is String or (who != GameState.HOST_PLAYER_ID and who not in guests):
			return false
		if not row is Dictionary or row.size() != 3 or not row.get("owned") is Array:
			return false
		if not row.get("xp") is int or row.xp < 0 or row.xp > DAILY_XP:
			return false
		if not row.get("day") is int or row.day < 0 or row.day > day:
			return false
		if row.owned.size() < 1 or row.owned.size() > SPEEDS.size():
			return false
		for kind: Variant in row.owned:
			if not kind is String or kind not in SPEEDS or row.owned.count(kind) != 1:
				return false
	for who: Variant in used:
		var meters: Variant = used[who]
		if not who is String or not owns(rows, who, ELECTRIC):
			return false
		if not meters is float or not is_finite(meters) or meters < 0.0 or meters > RANGE_M:
			return false
	for who: Variant in left:
		var m: Variant = left[who]
		if not rows.has(who) or not m is float or not is_finite(m) or m < 0.0 or m >= 50.0:
			return false
	return true


static func scooter_problem(rows: Dictionary, who: String, level: int, credits: int) -> String:
	if owns(rows, who, SCOOTER):
		return "You've got a scooter, Doc."
	if level < 3:
		return "Needs Driving 3"
	return "Short on credits." if credits < PRICE_CR else ""


static func electric_problem(rows: Dictionary, who: String, level: int, credits: int) -> String:
	if owns(rows, who, ELECTRIC):
		return "You've got an electric scooter, Doc."
	if not owns(rows, who, SCOOTER):
		return "Try the kick scooter first, Doc."
	if level < 5:
		return "Needs Driving 5"
	return "Short on credits." if credits < ELECTRIC_CR else ""


## Dial lows and highs in millimeters. Even the highest wobble stays below the big wheel.
static func wheels(world: int, who: String) -> Array[Vector2i]:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%d:%s" % [world, who])
	var bad: int = dice.randi_range(0, 3)
	var big: int = (bad + dice.randi_range(1, 3)) % 4
	var readings: Array[Vector2i] = []
	for i: int in 4:
		var low: int = dice.randi_range(36, 38) if i == big else dice.randi_range(29, 30)
		var swing: int = dice.randi_range(4, 5) if i == bad else dice.randi_range(1, 2)
		readings.append(Vector2i(low, low + swing))
	return readings


static func hint(dial: Vector2i) -> String:
	if dial.y - dial.x >= 4:
		return ""
	return BIG if dial.x >= 36 else ROUND


static func wading(at: Vector2) -> bool:
	return Terrain.water_depth_m(at) > 0.0 or PitWater.is_wading(at)


static func smooth(at: Vector2, paving: Dictionary) -> bool:
	return paving.get(Terrain.cell_at(at), -1) == StonePieces.PAD or OuterFill.on_drawn_path(at, 0.0)


static func speed(kind: String, path: bool, uphill_deg: float, empty: bool = false, company: bool = false) -> float:
	if powered(kind) and empty:
		return 4.0
	var top: float = SPEEDS[kind].path if path else SPEEDS[kind].open
	var loss: float = SPEEDS[kind].get("hill_loss", 0.5)
	if company:
		top *= SPEEDS[kind].get("company", 1.0)
	return top * (1.0 - loss * clampf((uphill_deg - 12.0) / 23.0, 0.0, 1.0))


var path: bool
var sampled: bool
var next_ms: int = -1
var pace: float = 0.0


## Two readings on the same side before the wheels feel a change.
func sample(at: Vector2, paving: Dictionary, now: int) -> bool:
	if now < next_ms:
		return false
	var raw: bool = smooth(at, paving)
	var changed: bool = next_ms >= 0 and raw == sampled and raw != path
	if next_ms < 0 or changed:
		path = raw
	sampled = raw
	next_ms = now + 200
	return changed


func coast(kind: String, push: float, slope: float, delta: float, empty: bool = false, company: bool = false) -> float:
	var top: float = speed(kind, path, slope, empty, company)
	var goal: float = top * push
	var rate: float = top / 1.2 if pace < goal else maxf(top, pace) / 0.7
	pace = move_toward(pace, goal, rate * delta)
	return pace
