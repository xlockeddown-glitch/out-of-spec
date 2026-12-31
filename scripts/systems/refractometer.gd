class_name Refractometer
extends RefCounted
## The rules of the gem refractometer: a stone's refractive index, the reading, and naming a stone.
## Indexes and the player's line are whole thousandths. Numbers are in data/gems.json.

const ID: String = "refractometer"
const GLASS_ID: String = "index_glass"
const NOT_OWNED: String = "Buy the reference glass from Bram first. The refractometer comes with it."
const NOT_HERE: String = "Use the refractometer in the dome."
const NOT_LIKE: String = "That gem doesn't look like this stone. Pick one from the chart."
const NOT_ON_EDGE: String = "Move the line onto the edge between the bright half and the dark half first."
const NOT_IN_RANGE: String = "The line isn't in that gem's range. Pick a gem whose range has the line in it."
const NO_MATCH: String = "This reading doesn't match any gem on the chart. The refractometer may need calibrating."
const TWINS: String = "%s and %s are the same mineral, so their numbers match. The color tells them apart."


static func num(key: String) -> int:
	return int(Gems.data().refractometer[key])


## A gem's range, in thousandths.
static func span(gem: String) -> Vector2i:
	var row: Dictionary = Gems.data().gems[gem]
	return Vector2i(roundi(float(row.index_low) * 1000.0), roundi(float(row.index_high) * 1000.0))


## This stone's own index in thousandths. Worked out from what it was found with, so it never changes.
static func index_of(row: Dictionary) -> int:
	var range_of: Vector2i = span(row.gem)
	var base: int = ZoneDepth.stream(int(row.carat_tenths), "gem_index/%s/%s" % [row.gem, row.place], int(row.clarity), int(row.day))
	return range_of.x + ZoneDepth.draw(base, 0, range_of.y - range_of.x + 1)


## Where the edge falls on the scale, in thousandths. It uses the observed error, as every reading does.
static func edge(farm: Node, true_index: int) -> float:
	return true_index + farm.get_sensor(ID).observed_error * 1000.0


## The gems whose rough stone looks like `gem`'s.
static func lookalikes(gem: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in Gems.data().gems:
		if Gems.rough(id) == Gems.rough(gem):
			out.append(id)
	return out


static func fits(gem: String, line: int) -> bool:
	var range_of: Vector2i = span(gem)
	return line >= range_of.x - num("range_off") and line <= range_of.y + num("range_off")


static func on_edge(line: int, at: float) -> bool:
	return absf(line - at) <= num("line_off") + 0.0001


## Close enough to the edge that a line which fits no gem is the instrument's fault, not the player's.
static func well_aimed(line: int, at: float) -> bool:
	return absf(line - at) <= num("aim_off") + 0.0001


## "1.654", from thousandths.
static func said(thousandths: int) -> String:
	return SP811.number(thousandths / 1000.0, 3)


static func range_text(gem: String) -> String:
	var range_of: Vector2i = span(gem)
	return "%s to %s" % [said(range_of.x), said(range_of.y)]


## The line on the chart about a gem that has the same numbers as another, or "".
static func twin_text(gem: String) -> String:
	for id: String in Gems.data().gems:
		if id != gem and span(id) == span(gem):
			return TWINS % [Gems.data().gems[gem].name, str(Gems.data().gems[id].name).to_lower()]
	return ""


static func calibrated_text(farm: Node, id: String = ID, called: String = "refractometer", opening: String = "Last calibrated") -> String:
	var day: int = farm.get_sensor(id).last_cal_day
	if day < 0:
		return "The %s hasn't been calibrated yet." % called
	var ago: int = maxi(GameClock.get_day_index() - day, 0)
	return opening + " %s." % ("today" if ago == 0 else "yesterday" if ago == 1 else "%d days ago" % ago)


## Why nobody can measure with it now, or "".
static func use_problem(farm: Node, who: String) -> String:
	if not farm.is_in_service(ID):
		return NOT_OWNED
	if farm.place_of(who) != ZonePresence.DOME:
		return NOT_HERE
	return TagOut.refusal(farm, ID)


## Host: writes `gem` on the stone. Any refusal changes nothing.
static func name_gem(farm: Node, who: String, index: int, row_seen: String, gem: String, line: int) -> String:
	var problem: String = use_problem(farm, who)
	if problem != "":
		return problem
	var rows: Array = Gems.pouch(farm, who)
	if index < 0 or index >= rows.size() or Gems.stamp(rows[index]) != row_seen:
		return Gems.STALE_TEXT
	var row: Dictionary = rows[index]
	if row.has("cut_tenths"):
		return GemCutting.ALREADY_CUT
	if not gem in lookalikes(row.gem):
		return NOT_LIKE
	var at: float = edge(farm, index_of(row))
	if not on_edge(line, at):
		return NOT_ON_EDGE
	if not fits(gem, line):
		if lookalikes(row.gem).any(func(id: String) -> bool: return fits(id, line)):
			return NOT_IN_RANGE
		# No gem on this chart fits. Blame the instrument only when the line is really on the edge.
		return NO_MATCH if well_aimed(line, at) else NOT_ON_EDGE
	row["named"] = gem
	farm.gem_pouch_changed.emit()
	return ""
