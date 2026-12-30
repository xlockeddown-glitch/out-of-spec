class_name HygrometerPanel
extends Node3D
## The loose panel on the dome's back wall, the old Greenhouse Four hygrometer behind it, and the
## same hygrometer kept on the wall afterwards (What the Hygrometer Said). Hidden until
## Greenhouse Four is done.

signal clicked

const PANEL_SIZE := Vector3(0.62, 0.5, 0.05)
const TITLE := Color(0.95, 0.80, 0.45)

var click: Clickable
var _title := ZoomLabel.new()
var _cover: Node3D
var _behind: Node3D
var _tag: MeshInstance3D
var _sticker: MeshInstance3D


func _ready() -> void:
	RoundKit.node(self, "Recess", "wall_recess", DomeWallArt.recess)
	_cover = RoundKit.node(self, "Cover", "wall_cover", DomeWallArt.cover, Vector3.ZERO, Vector3(0, 0, 4))
	_behind = RoundKit.node(self, "Meter", "wall_meter", DomeWallArt.meter)
	_sticker = RoundKit.node(_behind, "Sticker", "wall_sticker", DomeWallArt.sticker)
	_tag = RoundKit.node(_behind, "Tag", "wall_tag", DomeWallArt.tag)
	LabFloor.dress(_title, TITLE)
	# To the left, clear of the tanks that hang beside it.
	_title.position = Vector3(-0.62, PANEL_SIZE.y / 2.0 + 0.2, 0.12)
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
