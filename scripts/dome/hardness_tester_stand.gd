class_name HardnessTesterStand
extends SmithStand

const MODEL := preload("res://assets/voxels_cute/hardness_tester.glb")
const SIGN := "HARDNESS TESTER"


func _ready() -> void:
	_build(MODEL.instantiate(), SIGN)


func refresh() -> void:
	var owned := GameState.is_in_service(Smithing.TESTER_ID)
	click.hint = "Test the hardness of a tool." if owned else Smithing.TEST_NOT_OWNED
	click.verb = "Test a tool" if owned else "Inspect"
