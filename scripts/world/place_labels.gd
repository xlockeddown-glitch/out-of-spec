class_name PlaceLabels
extends Node3D
## Slice 349: floating name labels over the farm's landmarks, so a place named in a
## hint can be found by eye: the field cal pad, the Badlands edge, the landing gantry
## and Bram's stall. Each is the same billboard label the farm notice board carries
## (TunnelLook.label, a ZoomLabel in the place_label group). Spots come from constants
## and road data alone, never the seed or the clock, so every peer sees the same.
## Nothing is saved or sent. Heights are stand-ins [PLACEHOLDER].

## How high a label floats above the ground (m): the notice board's label height.
const HEIGHT_M: float = 2.5
## The gantry's label clears its 5 m beams.
const GANTRY_HEIGHT_M: float = 6.5
const HEIGHT_META: StringName = &"height_m"

var _labels: Array[Label3D] = []


## Every label as {name, at, height_m}: the text, the (x, z) spot and the height above ground.
static func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append({"name": "FIELD CAL PAD", "at": StationLayout.FIELD_CAL_PAD, "height_m": HEIGHT_M})
	out.append({"name": "BADLANDS", "at": BiomeData.marker(&"badlands"), "height_m": HEIGHT_M})
	# The middle of the gantry's span: its posts stand at +/- GANTRY_X_M.
	out.append({"name": "LANDING GANTRY", "at": Vector2(0.0, LandingDressing.GANTRY_Z_M), "height_m": GANTRY_HEIGHT_M})
	out.append({"name": "BRAM'S STALL", "at": StationLayout.site_at(StationLayout.BRAM_BAY_STOP), "height_m": HEIGHT_M})
	out.append({"name": "RIVER PUMP", "at": RiverPumpSite.HOUSE_AT, "height_m": HEIGHT_M})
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
