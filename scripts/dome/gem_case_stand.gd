class_name GemCaseStand
extends Node3D
## The model includes its own table and the pools of light behind the cushions.

signal clicked

const TABLE_SIZE := Vector3(1.04, 1.46, 0.36)
const CASE := "res://assets/voxels_cute/gem_case.glb"
const SIGN := "GEM CASE"

var click := Clickable.new()
var _model := (load(CASE) as PackedScene).instantiate() as Node3D
var _stones: Dictionary[String, Node3D] = {}


func _ready() -> void:
	_model.name = "Model"
	_model.scale = Vector3.ONE * 0.1
	add_child(_model)
	add_child(LabFloor.station_sign(SIGN, Vector3(0, 1.66, 0), ScopeTheme.AMBER))
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = "Look at the gem case."
	click.verb = "View the gems"
	var shape := CollisionShape3D.new()
	var hit := BoxShape3D.new()
	hit.size = TABLE_SIZE
	shape.shape = hit
	shape.position.y = TABLE_SIZE.y / 2.0
	click.add_child(shape)
	add_child(click)
	click.clicked.connect(clicked.emit)
	GameState.gem_pouch_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	refresh()


func refresh() -> void:
	var ids: Array = Gems.data().gems.keys()
	for i: int in ids.size():
		var id: String = ids[i]
		if GemCase.stone(GameState, id).is_empty():
			if _stones.has(id):
				_model.remove_child(_stones[id])
				_stones[id].queue_free()
				_stones.erase(id)
		elif not _stones.has(id):
			var slot: Array = GemCase.data.slots[i]
			var gem := (load(GemCase.MODEL % id) as PackedScene).instantiate() as Node3D
			gem.position = Vector3(slot[0], slot[1], slot[2])
			for mesh: GeometryInstance3D in gem.find_children("*", "GeometryInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_model.add_child(gem)
			_stones[id] = gem
