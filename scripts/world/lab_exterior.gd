class_name LabExterior
extends ModelSlot
## The calibration lab's outside on the farm (geodesic_lab.glb). Its lit panels
## emit_lab_l1..l3 show the lab's size: one pair for small, two for medium,
## all three for large.

const PANEL_PART := "emit_lab_l%d"
const PANEL_COUNT := 3


func _ready() -> void:
	super()
	GameState.lab_changed.connect(show_lab_size)
	show_lab_size()


## Lights the panel pairs up to the lab's size (GameState.lab_size, 0 = small).
func show_lab_size() -> void:
	for level: int in PANEL_COUNT:
		set_part_visible(PANEL_PART % (level + 1), level <= GameState.lab_size)
