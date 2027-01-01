class_name BrickTower
extends RefCounted
## The tower in the brick town (slice 1016), which everyone on a farm builds together, one brick at a time.
## Saved with the town (WalkAreaState.tower): bricks laid by players, and how many of them on day `day`. Empty until the first one.
## Only the host writes it.

const TABLE: StringName = &"brick_town"
const SPOT: String = "tower"
const SOURCE: String = "lay_brick"
const KEYS: Array[String] = ["laid", "day", "today"]
const FINISHED: String = "The tower is finished."
const NO_BRICKS: String = "You need a clay brick. Pick up loose ones around the town."
const WET: String = "The mortar has to dry before it can carry more bricks. Come back tomorrow."


static func number(key: String) -> int:
	return int(DataManager.get_value(TABLE, "tower/" + key))


## The farm's tower as it stands now.
static func of(farm: Node) -> Dictionary:
	return filled((farm.walk_areas.get(Hairbreadth.ID, {}) as Dictionary).get("tower", {}))


static func in_a_row() -> int:
	return number("in_a_row")


## Bricks players lay before it is finished.
static func wanted() -> int:
	return (number("rows") - number("started_rows")) * in_a_row()


static func laid(state: Dictionary) -> int:
	return int(state.get("laid", 0))


static func is_done(state: Dictionary) -> bool:
	return laid(state) >= wanted()


## Every brick in the tower, with the rows that stood there first.
static func standing(state: Dictionary) -> int:
	return laid(state) + number("started_rows") * in_a_row()


static func left_today(state: Dictionary, day: int) -> int:
	var used: int = int(state.get("today", 0)) if int(state.get("day", -1)) == day else 0
	return maxi(0, number("rows_a_day") * in_a_row() - used)


## Why no brick can go on now, or "".
static func problem(farm: Node, day: int) -> String:
	var state: Dictionary = of(farm)
	if is_done(state):
		return FINISHED
	if farm.colony_item_count(Hairbreadth.BRICK) < 1:
		return NO_BRICKS
	return WET if left_today(state, day) < 1 else ""


## Host: moves one brick from the shared stock to the tower. FarmCommands has checked where `who` stands.
static func lay(farm: Node, area_id: String, spot: String, who: String) -> String:
	if FarmCommands.guest:
		return "Only the host can lay a brick."
	if area_id != Hairbreadth.ID or spot != SPOT:
		return "There's nothing to build here."
	var day: int = GameClock.get_day_index()
	var why: String = problem(farm, day)
	if why != "":
		return why
	var town: WalkAreaState = farm.walk_area_state(area_id)
	var state: Dictionary = town.tower
	var today: int = int(state.get("today", 0)) if int(state.get("day", -1)) == day else 0
	town.tower = {"laid": laid(state) + 1, "day": day, "today": today + 1}
	take_bricks(farm, 1)
	farm._walk_xp("building", int(DataManager.get_record(&"skills", SOURCE, "xp_sources").xp), who)
	farm.save_walk_area(area_id, town)  # Also tells the notebook, the one page that lists bricks, about the stock.
	farm.brick_tower_changed.emit()
	return ""


## Host: takes bricks out of the shared stock, which has that many.
static func take_bricks(farm: Node, count: int) -> void:
	var left: int = farm.colony_item_count(Hairbreadth.BRICK) - count
	if left > 0:
		farm.walk_collectibles[Hairbreadth.BRICK] = left
	else:
		farm.walk_collectibles.erase(Hairbreadth.BRICK)


## What the player reads after laying a brick.
static func laid_line(state: Dictionary) -> String:
	if is_done(state):
		return "That was the last brick. The tower is finished!"
	var in_row: int = standing(state) % in_a_row()
	if in_row == 0:
		return "That finishes row %s of %s." % [SP811.integer(standing(state) / in_a_row()), SP811.integer(number("rows"))]
	return "You laid a brick. This row has %s of %s." % [SP811.integer(in_row), SP811.integer(in_a_row())]


## Why `raw` is not a saved tower, or "".
static func save_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "has the wrong entries."
	for key: String in KEYS:
		var value: Variant = state[key]
		if not (value is int or (value is float and is_finite(value) and value == floorf(value))) or value < 0 or value > 1000000:
			return "has a bad number."
	return "has counts that don't match." if state.today > state.laid or state.laid < 1 else ""


## JSON gives whole floats. A tower saved when it was meant to be taller counts as finished.
static func filled(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in raw:
		out[key] = int(raw[key])
	if not out.is_empty():
		out.laid = mini(out.laid, maxi(1, wanted()))
		out.today = mini(out.today, out.laid)
	return out


# --- Talks ---------------------------------------------------------------------------

static func part(state: Dictionary) -> String:
	if is_done(state):
		return "done"
	var share: float = float(laid(state)) / wanted()
	return "early" if share < 0.4 else ("half" if share < 0.7 else "late")


## What `person` says to a player they haven't met.
static func hello(person: String) -> String:
	return DataManager.get_value(TABLE, "talks/%s/hello" % person)


## `nth` is how often this visitor has talked with `person` since the scene opened, without the hello.
static func talk(person: String, state: Dictionary, day: int, nth: int) -> String:
	var lines: Array = DataManager.get_value(TABLE, "talks/%s/%s/lines" % [person, part(state)])
	return lines[posmod(day + nth, lines.size())]
