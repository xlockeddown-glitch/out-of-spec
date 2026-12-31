class_name CaratBalanceStand
extends Node3D
## The small table in the dome with the carat balance on it. Hidden until the farm owns the carat
## weights.

signal clicked

const TABLE_SIZE := Vector3(0.5, 0.5, 0.4)
const MODEL := preload("res://assets/voxels_cute/gem_carat_balance.glb")

var click: Clickable
var _title := ZoomLabel.new()


func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * 0.1
	model.rotation.y = PI  # Dial toward the north aisle, stone on the player's right.
	add_child(model)
	LabFloor.dress(_title, ScopeTheme.AMBER)
	_title.position = Vector3(0.0, TABLE_SIZE.y + 0.5, 0.0)
	_title.text = "CARAT BALANCE"
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Carat balance: weigh a stone in air and in water"
	click.verb = "Weigh a stone"
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position.y = 0.4
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.upgrades_changed.connect(refresh)  # Buying the weights, also as a guest hears of it.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	visible = GameState.is_in_service(CaratBalance.ID)
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null
