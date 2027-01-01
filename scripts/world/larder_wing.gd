class_name LarderWing
extends RefCounted
## Fixed wing off the west side of the hatch room. Geometry and text are [PLACEHOLDER].

const ROOM := Rect2i(1, 8, 3, 4)
const BULKHEAD := Vector2i(4, 10)
const DOCK := Vector2i(3, 10)
const RELEASE := Vector2i(1, 11)
const BEDS: Dictionary = {
	"gauge": Vector2i(1, 8),
	"thermometer": Vector2i(2, 8),
	"scale": Vector2i(3, 8),
}
const TITLE: String = "LARDER WING"
const LABELS: Dictionary = {
	"dock": "COLONY DOCK",
	"release": "RELEASE",
	"gauge": "BED GAUGE",
	"thermometer": "BED THERMOMETER",
	"scale": "BED SCALE",
}
const SEALED: String = "The Larder bulkhead is sealed. Bring the colony crate after Odalys calls."
const OPEN: String = "Larder wing bulkhead is open."
const WARNING: String = "Warning: the Larder is intended for lab level %d."
const ON_DECK: String = "Go down to Station deck 1 on Phobos first."
const INSIDE: String = "Go inside the Larder wing first."
const HOST_ONLY: String = "Only the host decides Larder work."
const UNKNOWN_INSTRUMENT: String = "There is no such bed instrument."
const ALREADY_CALIBRATED: String = "The bed %s is already calibrated."
const NEED_DOCK: String = "Unload the crate at the Larder dock first."
const NEED_CALIBRATION: String = "Calibrate all three bed instruments before release."
const ALREADY_DOCKED: String = "The colony crate is already at the dock."
const ALREADY_RELEASED: String = "The Larder already has its colony."
const DOCKED: String = "ODALYS: The crate is at the dock. Check the three bed instruments before opening it."
const MISSING_REFERENCE: String = "ODALYS: Bring an in-service %s with a current calibration for the bed %s."
const SCALE_HINT: String = "Put a scale into service by taking the wildlife survey or belt weighing job and calibrating it once at the bench."
const CALIBRATED: String = "ODALYS: The bed %s is calibrated."
const RELEASED: String = "ODALYS: The colony is in the bed. The robots have started their schedule."
const HARVEST_DAYS: int = 3
## Where the first harvest crate lands on the farm landing pad (x, z): beside the terminal, off the slab
## and walk/drive path [PLACEHOLDER]. LandingDressing builds the prop here; the crate verb and the host
## check measure from here, not from the terminal.
const PAD_CRATE_AT := Vector2(9.2, 100.5)

## True if a player at `where` (the farm's x, y, z; null when unknown) is within reach of the harvest
## crate. `slack` is what the host allows beyond Shuttle.REACH_M for a late pose.
static func crate_near(where: Variant, slack: float = 0.0) -> bool:
	if not where is Vector3:
		return false
	var at: Vector3 = where
	return Vector2(PAD_CRATE_AT.x - at.x, PAD_CRATE_AT.y - at.z).length() <= Shuttle.REACH_M + slack


const AT_PAD: String = "Go to the farm landing pad first."
const NEED_RELEASE: String = "Release the Silk-Spinner colony in the Larder first."
const HARVEST_NOT_DUE: String = "The first Larder harvest is due on day %s."
const ALREADY_HARVESTED: String = "The first Larder harvest has already been collected."
const NEED_HARVEST: String = "Collect the first Larder harvest at the landing pad first."
const ALREADY_EXPORTED: String = "The first Larder export has already launched."
const HARVESTED: String = "LIN: The first Larder harvest crate is off the pad. Certified Orbital Silk-Spinner silk, ready to ship with the crops."


static func bulkhead_open(quest_on_books: bool, crate: String) -> bool:
	return quest_on_books and crate in ["sealed", "at_dock", "consumed"]


static func contains_position(at: Vector3) -> bool:
	var first: Vector3 = PhobosDepth.cell_to_world(ROOM.position)
	var half_cell: float = PhobosDepth.CELL_M * 0.5
	var bounds := Rect2(Vector2(first.x - half_cell, first.z - half_cell), Vector2(ROOM.size) * PhobosDepth.CELL_M)
	return bounds.has_point(Vector2(at.x, at.z))


static func dock_problem(quest_on_books: bool, crate: String) -> String:
	if not bulkhead_open(quest_on_books, crate):
		return SEALED
	if crate == "at_dock":
		return ALREADY_DOCKED
	return ALREADY_RELEASED if crate == "consumed" else ""


static func _bed_problem(crate: String) -> String:
	if crate == "consumed":
		return ALREADY_RELEASED
	return "" if crate == "at_dock" else NEED_DOCK


static func calibration_problem(crate: String, instrument: String, calibrated: Array, instruments: Array[String]) -> String:
	if not instrument in instruments:
		return UNKNOWN_INSTRUMENT
	var problem: String = _bed_problem(crate)
	if problem != "":
		return problem
	return ALREADY_CALIBRATED % instrument if instrument in calibrated else ""


static func release_problem(crate: String, calibrated: bool) -> String:
	var problem: String = _bed_problem(crate)
	if problem != "":
		return problem
	return "" if calibrated else NEED_CALIBRATION


## Pure rule: true while the first harvest crate is due and waiting at the farm landing pad
## (stage 5, colony released, not yet taken, and `day >= released_day + harvest_days`).
static func harvest_waiting(state: Dictionary, day: int, harvest_days: int = HARVEST_DAYS) -> bool:
	if int(state.get("stage", 0)) != 5:
		return false
	if str(state.get("crate", "none")) != "consumed":
		return false
	var released_day: int = int(state.get("released_day", -1))
	if released_day < 0 or int(state.get("harvests_taken", 0)) >= 1:
		return false
	return day >= released_day + harvest_days


static func harvest_problem(state: Dictionary, day: int, harvest_days: int = HARVEST_DAYS) -> String:
	var stage: int = int(state.get("stage", 0))
	if stage >= 6 or int(state.get("harvests_taken", 0)) >= 1:
		return ALREADY_HARVESTED
	var released_day: int = int(state.get("released_day", -1))
	if stage < 5 or str(state.get("crate", "none")) != "consumed" or released_day < 0:
		return NEED_RELEASE
	var due_day: int = released_day + harvest_days
	if day < due_day:
		return HARVEST_NOT_DUE % SP811.integer(due_day)
	return ""


static func export_problem(state: Dictionary) -> String:
	var stage: int = int(state.get("stage", 0))
	if stage >= 7:
		return ALREADY_EXPORTED
	if stage < 6:
		return NEED_HARVEST
	return ""


static func all_calibrated(calibrated: Array, instruments: Array[String]) -> bool:
	return instruments.all(func(instrument: String) -> bool: return instrument in calibrated)


static func level_warning(level: int, target: int) -> String:
	return WARNING % target if level < target else ""


static func bulkhead_text(unlocked: bool, level: int, target: int) -> String:
	var line: String = OPEN if unlocked else SEALED
	var warning: String = level_warning(level, target)
	return line if warning == "" else line + " " + warning


static func control_hint(id: String, crate: String, calibrated: bool) -> String:
	match id:
		"dock":
			if crate == "at_dock":
				return ALREADY_DOCKED
			return ALREADY_RELEASED if crate == "consumed" else "Unload the colony crate"
		"release":
			return ALREADY_RELEASED if crate == "consumed" else "Release the colony"
	return ALREADY_CALIBRATED % id if calibrated else "Calibrate the bed %s" % id


## The prompt's verb and the end of the line "Press E to ...". A thing that is done can still be read.
static func control_words(id: String, crate: String, calibrated: bool) -> PackedStringArray:
	match id:
		"dock":
			return ["Unload", "unload the colony crate"] if crate == "sealed" else ["Look", "look at the colony dock"]
		"release":
			return ["Look", "look at the colony's bed"] if crate == "consumed" else ["Release", "release the colony"]
	return ["Look", "look at the bed %s" % id] if calibrated else ["Calibrate", "calibrate the bed %s" % id]
