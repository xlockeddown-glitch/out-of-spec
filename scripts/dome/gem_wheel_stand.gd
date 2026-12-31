class_name GemWheelStand
extends Node3D
## The small table in the dome where stones are washed and cut. The wash bowl is always there.
## The wheel and its angle gauge stand beside it once the farm owns the angle block.

signal clicked

const TABLE_SIZE := Vector3(0.7, 0.5, 0.45)
const WASH_BOWL := preload("res://assets/voxels_cute/gem_wash_bowl.glb")
const WHEEL := preload("res://assets/voxels_cute/gem_wheel.glb")

var click: Clickable
var _title := ZoomLabel.new()
var _wheel: Node3D


func _ready() -> void:
	_build_model()
	LabFloor.dress(_title, ScopeTheme.AMBER)
	_title.position = Vector3(0.0, TABLE_SIZE.y + 0.55, 0.0)
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position.y = 0.4
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)  # Buying the block, also as a guest hears of it.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var owned: bool = GameState.is_in_service(GemCutting.ID)
	_wheel.visible = owned
	_title.text = sign_words()
	click.hint = "Gem wheel: clean, cut and polish a stone" if owned else "Gem wash bowl: clean a stone"
	click.verb = "Cut a stone" if owned else "Clean a stone"


static func sign_words() -> String:
	return "GEM WHEEL" if GameState.is_in_service(GemCutting.ID) else "GEM WASH BOWL"


func _build_model() -> void:
	var model := WASH_BOWL.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * 0.1
	model.rotation.y = PI  # Face the north aisle, bowl on the player's left.
	add_child(model)
	_wheel = WHEEL.instantiate() as Node3D
	_wheel.name = "Wheel"
	model.add_child(_wheel)
