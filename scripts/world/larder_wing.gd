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
