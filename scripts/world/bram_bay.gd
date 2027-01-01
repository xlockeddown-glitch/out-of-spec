class_name BramBay
extends ParkingPad

const Parts: GDScript = preload("res://scripts/world/cute_props.gd")
const BOARD := Vector3(1.5, 0, 4.4)
const BOARD_SIZE := Vector3(1.94, 1.8, 0.3)
const BOARD_TURN := 25.0
## Dr. Lin's big basket stands at the end of Bram's stall, where she talks with him in the morning.
## It is behind the back corner, out of the way of a rover driving in or out.
const BASKET := Vector3(1.0, 0, -3.3)
const GROUP: StringName = &"bram_bay"
var board: StaticBody3D
var basket: LinBasketProp
var papers: Array[MeshInstance3D] = []


## With the host away from the farm, use the same stop the rover drives to.
static func pose() -> Transform3D:
	var bay := (Engine.get_main_loop() as SceneTree).get_first_node_in_group(GROUP) as BramBay
	return bay.global_transform if bay != null else Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("bram_bay"))


func _ready() -> void:
	super()
	add_to_group(GROUP)
	board = StaticBody3D.new()
	board.name = "JobBoard"
	board.position = BOARD
	board.rotation_degrees.y = BOARD_TURN
	board.collision_layer = 5
	board.collision_mask = 0
	add_child(board)
	var solid := CollisionShape3D.new()
	solid.name = "Shape"
	var box := BoxShape3D.new()
	box.size = BOARD_SIZE
	solid.shape = box
	solid.position.y = BOARD_SIZE.y * 0.5
	board.add_child(solid)
	board.add_child(TunnelLook.label("JOB BOARD", Vector3.UP * PlaceLabels.HEIGHT_M, LavaHubProps.CYAN))
	Parts.board_frame(board)
	for i: int in 5:
		var at := Vector3((i - 2) * 0.36, 1.14 - (i % 2) * 0.12, 0.12)
		var note: MeshInstance3D = Parts.plaque(board, at, Vector3(0.3, 0.46, 0.05), Parts.CREAM)
		note.rotation.z = 0.08 if i % 2 else -0.08
		Parts.round_part(note, Vector3(0, 0.17, 0.04), 0.05, 0.1, Parts.GOLD if i % 2 else Parts.CORAL, true)
		for line: int in 2:
			Parts.block(note, Vector3(0, 0.02 - line * 0.1, 0.03), Vector3(0.2, 0.04, 0.02), Parts.INK)
		papers.append(note)
	basket = LinBasketProp.new()
	basket.name = "LinBasket"
	basket.position = BASKET
	add_child(basket)
	GameState.jobs_changed.connect(_pin)
	GameState.farm_loaded.connect(_pin)
	_pin()


func _pin() -> void:
	for i: int in papers.size():
		papers[i].visible = i < GameState.job_board.size()
