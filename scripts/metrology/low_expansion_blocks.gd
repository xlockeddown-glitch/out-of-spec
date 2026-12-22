class_name LowExpansionBlocks
extends RefCounted
## Gauge blocks of an exotic low-expansion material, found only on Phobos and
## Deimos (docs/design/zones.md section 14.1 answer 11, Ryan). The material is a
## made-up one, so no expansion coefficient is given for it.
##
## The material follows from the cell alone. A moon block has a cell far outside
## the farm's land, in a column of its own for each moon, so `found_blocks` holds
## it as any other, every PC agrees and no saved field is added. Its size, grade,
## angle and certificate are drawn as for a buried block (ReferenceBlock).
##
## Two things to keep apart:
## - A low expansion coefficient makes the block's length depend less on its
##   temperature away from 20 °C, which shrinks the correction to their own length.
## - How long a calibration interval can run also depends on wear and on long-term
##   stability. Low expansion alone does not stop drift.
## Nothing in the game models a block's temperature: Wring the Blocks adds exact
## sizes, and the field check uses the block's angle, which an even change of
## temperature leaves as it is. So no coefficient is used anywhere.

const PATH: String = "res://data/gauge_blocks.json"
## The moons that hold them, and the column of cells for each. Kept as they are for
## good: a save names these cells.
const COLUMNS: Dictionary[String, int] = { Shuttle.PHOBOS: 100000, Shuttle.DEIMOS: 100001 }

## Player-facing lines [PLACEHOLDER].
const FOUND_TEXT: String = "With it: a low-expansion gauge block."
const ABOUT_TEXT: String = "Their length depends less on temperature away from 20 °C, so the temperature correction to their own length, and its uncertainty, are smaller. The calibration interval also depends on wear and drift."
const NAME_TEXT: String = "Low-expansion blocks"

## Tags for ZoneDepth.draw, clear of those the two moon layouts use.
const DAY_TAG: int = 900
const PICK_TAG: int = 901

static var _numbers: Dictionary = {}


## A number of `low_expansion` in data/gauge_blocks.json.
static func number(key: String) -> float:
	if _numbers.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_numbers = (parsed as Dictionary).get("low_expansion", {}) if parsed is Dictionary else {}
	return float(_numbers[key])


## The moon whose block this cell is, or "" for any other cell.
static func moon_of(cell: Vector2i) -> String:
	for moon: String in COLUMNS:
		if cell.x == COLUMNS[moon] and cell.y >= 0 and cell.y < GaugeSet.size_count():
			return moon
	return ""


static func is_low_expansion(cell: Vector2i) -> bool:
	return moon_of(cell) != ""


## Every block cell of a moon, in order: enough to fill an empty set.
static func cells(moon: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if COLUMNS.has(moon):
		for y: int in GaugeSet.size_count():
			out.append(Vector2i(COLUMNS[moon], y))
	return out


## How many of these found cells are low-expansion blocks.
static func count_in(found: Array) -> int:
	var count: int = 0
	for cell: Variant in found:
		if cell is Vector2i and is_low_expansion(cell):
			count += 1
	return count


## The calibration interval in days of the block in `cell`, where an ordinary block's
## is `ordinary_days`. No gauge block comes due (Ryan: keep them as they are), so only tests call this.
static func interval_days(cell: Vector2i, ordinary_days: int) -> int:
	return roundi(ordinary_days * number("interval_multiplier")) if is_low_expansion(cell) else ordinary_days


## Which of today's find ids on a moon's depth 1 holds a block, or "": one of
## `find_ids` on one day in `one_day_in`. The same integer hash as the layout, with
## tags of its own, so the layout stays as it was.
static func holder(world_seed: int, moon: String, depth: int, day: int, find_ids: Array[String]) -> String:
	var base: int = ZoneDepth.stream(world_seed, moon, depth, day)
	if find_ids.is_empty() or ZoneDepth.draw(base, DAY_TAG, int(number("one_day_in"))) != 0:
		return ""
	return find_ids[ZoneDepth.draw(base, PICK_TAG, find_ids.size())]


## The cell of the block that a find holding one gives: the moon's first block the
## farm has not found, or null once all 81 sizes are held (GaugeSet.cache_cell).
static func next_cell(world_seed: int, moon: String, found: Dictionary) -> Variant:
	return GaugeSet.cache_cell(world_seed, found, cells(moon))
