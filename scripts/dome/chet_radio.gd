class_name ChetRadio
extends Node3D
## The field radio in the dome that Chet calls on (Give or Take, part 1). Hidden until his envelope
## job and Orin's survey are done; it stays afterwards.

signal clicked

const TABLE_SIZE := Vector3(0.5, 0.5, 0.4)
const WOOD := Color(0.45, 0.35, 0.25)
const CASE := Color(0.30, 0.40, 0.34)
const GRILLE := Color(0.16, 0.18, 0.17)
const STEEL := Color(0.66, 0.68, 0.70)
const LAMP := Color(0.95, 0.35, 0.25)

var click: Clickable
var _title := ZoomLabel.new()


func _ready() -> void:
	DomeTableArt.radio(self)
	var top: float = TABLE_SIZE.y
	LabFloor.dress(_title, Color(0.95, 0.80, 0.45))
	_title.position = Vector3(0.0, top + 0.66, 0.0)
	_title.text = ChetCase.line("stand_title")
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.8, TABLE_SIZE.z)
	shape.shape = hit
	shape.position = Vector3(0.0, 0.4, 0.0)
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.chet_changed.connect(refresh)
	GameState.certainty_changed.connect(refresh)
	GameState.quests_changed.connect(refresh)  # The two quests before it open the call.
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var stage: String = GameState.chet_stage
	visible = stage != ""
	click.hint = ChetCase.line("stand_hint_done" if stage == "done" else "stand_hint")
	click.verb = ChetCase.line("verb_look" if stage == "done" else "verb_call" if stage in ["", "ready", "home"] else "verb_work")
	if GameState.certainty_stage != "":  # Bought: the same radio, a new call sign.
		var shown: Dictionary = CollapseCase.call_sign(GameState)
		if shown.is_empty():
			shown = CertaintyCase.call_sign(GameState.certainty_stage)
		_title.text = shown.title
		click.hint = shown.hint
		click.verb = shown.verb
	else:
		_title.text = ChetCase.line("stand_title")
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null
