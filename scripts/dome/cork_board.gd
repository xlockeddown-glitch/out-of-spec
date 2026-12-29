class_name CorkBoard
extends Node3D
## The corkboard on the dome's back wall, right of the airlock. A few old notes hang on it, and
## Form C-1 once Sora-7 has worked a few days.

signal clicked

const BOARD_SIZE := Vector3(0.74, 0.84, 0.04)
const TITLE := Color(0.95, 0.80, 0.45)

var click: Clickable
var form: Node3D
var _title := ZoomLabel.new()
var _stamp: MeshInstance3D


func _ready() -> void:
	RoundKit.node(self, "Board", "wall_cork", DomeWallArt.cork, Vector3.ZERO, Vector3(0, 0, -1))
	form = RoundKit.node(self, "Form", "wall_form", DomeWallArt.form, Vector3(0.08, 0.08, 0.04), Vector3(0, 0, -1.5))
	_stamp = RoundKit.node(form, "Stamp", "wall_stamp", DomeWallArt.stamp, Vector3(0.11, -0.19, 0.012), Vector3(0, 0, 9))
	LabFloor.dress(_title, TITLE)
	# Under it, clear of the tanks that hang over it and of the plan board's own name.
	_title.position = Vector3(-0.35, BOARD_SIZE.y / 2.0 - 0.95, 0.12)
	add_child(_title)
	click = Clickable.new()
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = BOARD_SIZE + Vector3(0.1, 0.1, 0.2)
	shape.shape = hit
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.credential_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


## With no form on it, it is a board on a wall: nothing to press.
func refresh() -> void:
	var stage: String = GameState.credential_stage
	var hung: bool = stage != ""
	form.visible = hung
	_stamp.visible = stage == FormC1.SPONSORED
	_title.text = FormC1.line("board_title")
	_title.visible = hung
	click.hint = FormC1.line("board_hint")
	click.verb = FormC1.line("verb")
	click.enabled = hung
	click.collision_layer = 8 if hung else 0
	if not hung and Clickable.hovered == click:
		Clickable.hovered = null
