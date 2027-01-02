class_name PlaceLabels
extends Node3D
## Slice 349: floating name labels over the farm's landmarks, so a place named in a
## hint can be found by eye: the field cal pad, the Badlands edge, the landing gantry,
## Bram's stall, the river pump, the dome and every plaza in data/station_layout.json. Each is
## the same billboard label the farm notice board carries (TunnelLook.label, a ZoomLabel in the
## place_label group). Spots come from constants, layout data and road data alone, never the
## seed or the clock, so every peer sees the same.
## Nothing is saved or sent. Heights are stand-ins [PLACEHOLDER].

## How high a label floats above the ground (m): the notice board's label height.
const HEIGHT_M: float = 2.5
## Slice 452: the field cal pad's name floats higher. It stands low in the first picture, where the
## errand's hint line (up to three lines) grew up over it.
const PAD_HEIGHT_M: float = 4.5
## The gantry's label clears its 5 m beams.
const GANTRY_HEIGHT_M: float = 6.5
## The middle of the lab dome (main_farm.tscn's Airlock/Lab), and its name's height.
const DOME_AT := LabDome.CENTER
const DOME_HEIGHT_M: float = 8.1 * LabDome.SCALE
## The dome's name hangs before its front, over the door: on the picture it lies on the
## glass, between the cap and the windows. Over the top it stood at Bram's feet, like a name tag.
const DOME_FRONT := Vector2(4.0, 4.0) * LabDome.SCALE
const DOME_NAME: String = "DOME"  # [PLACEHOLDER] as the phone's ENTER DOME button says it
## A plaza's name clears the iced coffee truck parked on it (slice 425).
const PLAZA_HEIGHT_M: float = 6.0
const HEIGHT_META: StringName = &"height_m"

var _labels: Array[Label3D] = []


## Every label as {name, at, height_m}: the text, the (x, z) spot and the height above ground.
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"name": "FIELD CAL PAD", "at": StationLayout.FIELD_CAL_PAD, "height_m": PAD_HEIGHT_M, "place": GameState.TRACTOR_ERRAND_SITE})
	out.append({"name": "BADLANDS", "at": BiomeData.marker(&"badlands"), "height_m": HEIGHT_M, "place": "badlands"})
	# The middle of the gantry's span: its posts stand at +/- GANTRY_X_M.
	out.append({"name": "LANDING GANTRY", "at": Vector2(0.0, LandingDressing.GANTRY_Z_M), "height_m": GANTRY_HEIGHT_M, "place": "shuttle_terminal"})
	out.append({"name": "BRAM'S STALL", "at": StationLayout.site_at(StationLayout.BRAM_BAY_STOP), "height_m": HEIGHT_M, "place": "bram_bay"})
	out.append({"name": "RIVER PUMP", "at": RiverPumpSite.HOUSE_AT, "height_m": HEIGHT_M, "place": "river_pump"})
	out.append({"name": StationProjects.word("title"), "at": StationProjects.board_at(), "height_m": HEIGHT_M, "place": "station_projects"})
	out.append({"name": "FOOTBRIDGE", "at": Footbridge.MIDDLE, "height_m": HEIGHT_M + 1.6, "place": "footbridge"})
	out.append({"name": DOME_NAME, "at": DOME_AT + DOME_FRONT, "height_m": DOME_HEIGHT_M, "place": QuestGuide.DOME_DOOR})
	# Over the plaza's middle, not its sign: the sign stands at the rim, wherever the drawn paths leave room.
	for plaza: Dictionary in StationLayout.plazas():
		out.append({"name": String(plaza.get("name", "")).to_upper(), "at": StationLayout.point(plaza.get("at")), "height_m": PLAZA_HEIGHT_M})
	return out


func _ready() -> void:
	name = "PlaceLabels"
	build(GameState.dug)
	GameState.terrain_changed.connect(_on_terrain_changed)


func _on_terrain_changed() -> void:
	settle(GameState.dug)


## Puts the labels in over the ground as `dug` leaves it.
func build(dug: Dictionary[Vector2i, int]) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_labels.clear()
	for entry: Dictionary in entries():
		var at: Vector2 = entry["at"]
		if at == Vector2.INF:
			continue
		var label: Label3D = TunnelLook.label(str(entry["name"]), Vector3(at.x, 0.0, at.y), LavaHubProps.CYAN)
		if label is ZoomLabel:
			(label as ZoomLabel).place_id = str(entry.get("place", ""))
		label.set_meta(HEIGHT_META, float(entry["height_m"]))
		add_child(label)
		_labels.append(label)
	settle(dug)


## Re-seats every label above the ground as `dug` leaves it.
func settle(dug: Dictionary[Vector2i, int]) -> void:
	for label: Label3D in _labels:
		var at := Vector2(label.position.x, label.position.z)
		label.position.y = Terrain.height(at, dug) + float(label.get_meta(HEIGHT_META))


## The label nodes, in entries() order.
func labels() -> Array[Label3D]:
	return _labels
