class_name HardnessTesterUI
extends GemScreen

const GROUP := &"hardness_tester_screen"


static func open_for(from: Node) -> bool:
	return open_page(from, GROUP, func() -> bool: return GameState.is_in_service(Smithing.TESTER_ID), HardnessTesterUI.new)


func _ready() -> void:
	_build(GROUP, "Hardness tester", [["test", "Test a tool"], ["check", "Check the tester"]], 314, 380)
