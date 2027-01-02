class_name FirstLook
extends RefCounted
## Slice 1271: the blue beam over the rover and the white square under it are each explained once, the
## first time this player sits in a rover and sees them. Which were told is kept on this PC only.

## Overridable so a test writes elsewhere.
static var path: String = "user://first_looks.cfg"
## Only a farm opened from the title menu explains anything.
static var on: bool = false
static var _told: Dictionary[String, bool] = {}
static var _read: String = ""


static func words(what: String) -> String:
	if what == "beam":
		return "The thin blue beam is your radio link to the satellite. It turns red when something blocks it, and then you steer with a delay."
	return "The white square is the piece of soil you are on. Press %s to work it: till it, plant it or harvest it." % Controls.prompt(&"rover_till")


## The line to show now, or "". Each comes once, and not while the tractor still has to be repaired.
static func due(rover: RoverController, square: TillOutline) -> String:
	if not on or rover == null or CoopWalkers.away_from_own_rover() or GameState.rover_is_away(rover.rover_id) or GameState.tractor_hint(GameState.local_player_id) != "":
		return ""
	var beam := rover.get_node_or_null(^"Antenna/UplinkBeam") as UplinkBeam
	if beam != null and beam.visible and rover.has_line_of_sight and _first("beam"):
		return words("beam")
	if square != null and square.visible and _first("square"):
		return words("square")
	return ""


static func _first(what: String) -> bool:
	var file := ConfigFile.new()
	if _read != path:
		_read = path
		_told.clear()
		if file.load(path) == OK and file.has_section("told"):
			for key: String in file.get_section_keys("told"):
				_told[key] = true
	if _told.has(what):
		return false
	_told[what] = true
	for key: String in _told:
		file.set_value("told", key, true)
	if file.save(path + ".tmp") == OK:
		DirAccess.rename_absolute(path + ".tmp", path)
	return true
