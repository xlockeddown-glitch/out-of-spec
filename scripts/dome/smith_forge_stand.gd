class_name SmithForgeStand
extends SmithStand
## The forge stays in the dome even before the farm buys the thermometer.

const MODEL := preload("res://assets/voxels_cute/smith_forge.glb")
static var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/smith_models.json")).smith_forge

var _coals: MeshInstance3D
var _cold := StandardMaterial3D.new()


func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	_coals = model.find_child("Coals", true, false)
	_cold.albedo_color = ScopeTheme.GLASS_LINE
	_build(model, "FORGE")


func refresh() -> void:
	var owned := GameState.is_in_service(Smithing.ID)
	_coals.material_override = null if owned else _cold
	click.hint = "Make or rework a tool." if owned else Smithing.NOT_OWNED
	click.verb = "Forge a tool" if owned else "Inspect"
