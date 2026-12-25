class_name FarmYard
extends LandmarkDressing
## Visual farm supplies and a painted bay west of the plot.

const CuteProps := preload("res://scripts/world/cute_props.gd")

# [PLACEHOLDER] Staging rows on the west side, clear of the south-east dome yard.
const ROW_Z_M: Array[float] = [10.0, 12.5, 15.0]
const CRATE_X_M: float = -14.5
const SUPPLY_X_M: float = -17.5
const BAY_AT := Vector2(-14.4, 17.1)
const BAY_HALF := Vector2(1.35, 1.0)
const BAY_PAINT := Color(0.68, 0.56, 0.32)


static func landmark_footprints() -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {"RobotBay": footprint(BAY_AT, BAY_HALF)}
	for i: int in ROW_Z_M.size():
		out["Crate_%d" % i] = footprint(Vector2(CRATE_X_M, ROW_Z_M[i]), Vector2(0.72, 0.62))
		out["Tools_%d" % i] = footprint(Vector2(SUPPLY_X_M, ROW_Z_M[i]), Vector2(0.82, 0.62))
	return out


func _ready() -> void:
	name = "FarmYard"
	build(GameState.dug)
	cover(GameState.stone_pieces)
	GameState.terrain_changed.connect(func() -> void: settle(GameState.dug))
	GameState.stone_changed.connect(func() -> void: cover(GameState.stone_pieces))
	GameState.world_seed_changed.connect(_refresh, CONNECT_DEFERRED)


func build(dug: Dictionary[Vector2i, int]) -> void:
	var feet: Dictionary[String, Rect2] = landmark_footprints()
	for i: int in ROW_Z_M.size():
		var crate_name: String = "Crate_%d" % i
		var crate: Node3D = place(crate_name, feet[crate_name])
		model(crate, "shipping_pallet", 0.1)
		model(crate, "harvest_crate", 0.1).position.y = 0.3
		var tools_name: String = "Tools_%d" % i
		_tool_rack(place(tools_name, feet[tools_name]))
	var bay: Node3D = place("RobotBay", feet["RobotBay"])
	var stripe: float = 0.05
	for side: float in [-1.0, 1.0]:
		paint(bay, Vector2(0, side * (BAY_HALF.y - stripe)), Vector2(BAY_HALF.x, stripe), BAY_PAINT)
		paint(bay, Vector2(side * (BAY_HALF.x - stripe), 0), Vector2(stripe, BAY_HALF.y - stripe * 2.0), BAY_PAINT)
	settle(dug)


## The seed can stand a boulder here. The boulder stays, since saved farms are built round it, and
## a crate or rack it would cut through is put away. The bay is only paint, so it may run under one.
func _refresh() -> void:
	super()
	var boulders: Dictionary[StringName, Vector2] = FarmBoulders.layout(GameState.world_seed)
	for piece: Node3D in _feet:
		if piece.name == &"RobotBay":
			continue
		for id: StringName in boulders:
			if _feet[piece].intersects(footprint(boulders[id], FarmBoulders.half_size(id))):
				piece.visible = false


static func _tool_rack(piece: Node3D) -> void:
	CuteProps.tool_rack(piece)
	for part: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		part.visibility_range_end = RANGE_M
