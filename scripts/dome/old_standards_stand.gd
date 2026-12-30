class_name OldStandardsStand
extends Node3D
## The small stand in the dome where the old standards from the colony hab are checked, and
## where R-1 stays afterwards with its record (R-1 Reads Light). Hidden until R-1 is found and
## its record in the hab's lab is read.

signal clicked

const TABLE_SIZE := Vector3(0.8, 0.5, 0.5)
const CLOTH := Color(0.36, 0.22, 0.24)
const WOOD := Color(0.45, 0.35, 0.25)
const BRASS := Color(0.78, 0.62, 0.30)
const STEEL := Color(0.66, 0.68, 0.70)
const GLASS := Color(0.80, 0.88, 0.92)

var click: Clickable
var _title := ZoomLabel.new()
var _shapes: Dictionary[String, MeshInstance3D] = {}


func _ready() -> void:
	DomeTableArt.standards(self, _shapes)
	var top: float = TABLE_SIZE.y + 0.02
	LabFloor.dress(_title, Color(0.95, 0.80, 0.45))
	_title.position = Vector3(0.0, top + 0.34, 0.0)
	add_child(_title)
	click = Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = Vector3(TABLE_SIZE.x, 0.75, TABLE_SIZE.z)
	shape.shape = hit
	shape.position = Vector3(0.0, 0.375, 0.0)
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.old_std_changed.connect(refresh)
	# How a guest hears of a find made in the hab: the area's own news, and the farm's store.
	GameState.walk_areas_changed.connect(refresh.unbind(1))
	GameState.cooking_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var stage: String = GameState.old_std_stage
	var done: bool = stage == "done"
	visible = stage != ""
	click.hint = OldStandards.line("stand_hint_done" if done else "stand_hint")
	click.verb = OldStandards.line("verb_look" if done else "verb_ask" if stage in ["", "ready"] else "verb_work")
	if click.enabled != visible:
		click.enabled = visible
		click.collision_layer = 8 if visible else 0
		if not visible and Clickable.hovered == click:
			Clickable.hovered = null
	if not visible:
		return
	for item: String in _shapes:
		_shapes[item].visible = OldStandards.holds(GameState, item)
	_title.text = OldStandards.line("stand_title")
	if done:
		_title.text = OldStandards.line("stand_done") % OldStandards.say("mass",
			OldStandards.spec("mass", "nominal") + OldStandards.result(GameState.old_std_state, "mass").off)
