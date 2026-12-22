class_name HygrometerPanel
extends Node3D
## The loose panel on the dome's back wall, the old Greenhouse Four hygrometer behind it, and the
## same hygrometer kept on the wall afterwards (What the Hygrometer Said). Hidden until
## Greenhouse Four is done. [PLACEHOLDER] Greybox shapes and spot.

signal clicked

const PANEL_SIZE := Vector3(0.62, 0.5, 0.05)
const FRAME := Color(0.30, 0.28, 0.24)
const PANEL := Color(0.62, 0.58, 0.48)
const DARK := Color(0.12, 0.13, 0.14)
const BODY := Color(0.80, 0.77, 0.68)
const GLASS := Color(0.18, 0.22, 0.28)
const STICKER := Color(0.85, 0.72, 0.36)
const TITLE := Color(0.95, 0.80, 0.45)

var click: Clickable
var _title := Label3D.new()
var _cover: Node3D
var _behind: Node3D
var _tag: MeshInstance3D
var _sticker: MeshInstance3D


func _ready() -> void:
	_box(self, PANEL_SIZE + Vector3(0.08, 0.08, -0.02), Vector3.ZERO, FRAME)
	_cover = Node3D.new()
	add_child(_cover)
	_box(_cover, PANEL_SIZE, Vector3(0.0, 0.0, 0.03), PANEL).rotation.z = deg_to_rad(4.0)  # Loose.
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		_box(_cover, Vector3(0.04, 0.04, 0.02), Vector3(corner.x * 0.26, corner.y * 0.2, 0.065), FRAME)
	_behind = Node3D.new()
	add_child(_behind)
	_box(_behind, PANEL_SIZE, Vector3(0.0, 0.0, 0.01), DARK)
	_box(_behind, Vector3(0.36, 0.3, 0.1), Vector3(0.0, 0.03, 0.08), BODY)
	_box(_behind, Vector3(0.24, 0.12, 0.02), Vector3(0.0, 0.08, 0.135), GLASS)
	_sticker = _box(_behind, Vector3(0.1, 0.06, 0.015), Vector3(0.09, -0.06, 0.135), STICKER)
	# Red is earned: this one really was out of tolerance.
	_tag = _box(_behind, Vector3(0.3, 0.07, 0.015), Vector3(0.0, -0.06, 0.138), ScopeTheme.RED)
	_title.pixel_size = 0.004
	_title.font_size = 36
	_title.outline_size = 12
	_title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_title.modulate = TITLE
	_title.position = Vector3(0.0, PANEL_SIZE.y / 2.0 + 0.2, 0.12)
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = PANEL_SIZE + Vector3(0.1, 0.1, 0.2)
	shape.shape = hit
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.hygro_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)  # Greenhouse Four done is what brings it.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var stage: String = GameState.hygro_stage
	var done: bool = stage == "done"
	visible = stage != ""
	click.hint = HygrometerCase.line("stand_hint_done" if done else "stand_hint" if stage in ["", "ready"] else "stand_hint_open")
	click.verb = HygrometerCase.line("verb_done" if done else "verb_ready" if stage in ["", "ready"] else "verb_open")
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null
	if not visible:
		return
	_cover.visible = stage == "ready"
	_behind.visible = stage != "ready"
	_tag.visible = done
	_sticker.visible = not done
	_title.text = HygrometerCase.line("stand_done" if done else "stand_ready" if stage == "ready" else "stand_open")


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part
