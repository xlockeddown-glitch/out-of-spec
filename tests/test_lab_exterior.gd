extends RefCounted
## The lab outside on the farm: its lit panel pairs follow the lab's size, and the
## farm scene puts the lab, chiller and sign where the README says.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _lab() -> LabExterior:
	var lab := LabExterior.new()
	lab.model_path = "res://assets/voxels/geodesic_lab.glb"
	lab.model_scale = 0.2 * LabDome.SCALE
	_root().add_child(lab)
	return lab


func _lit(lab: LabExterior) -> Array[bool]:
	var lit: Array[bool] = []
	for level: int in LabExterior.PANEL_COUNT:
		var part := lab.find_child(LabExterior.PANEL_PART % (level + 1), true, false) as Node3D
		lit.append(part != null and part.visible)
	return lit


func test_the_lab_model_has_three_panel_pairs() -> String:
	var lab: LabExterior = _lab()
	var found: int = 0
	for level: int in LabExterior.PANEL_COUNT:
		if lab.find_child(LabExterior.PANEL_PART % (level + 1), true, false) != null:
			found += 1
	lab.queue_free()
	return "" if found == LabExterior.PANEL_COUNT else "Expected 3 panel parts, found %d" % found


func test_panels_follow_the_lab_size() -> String:
	var saved: int = GameState.lab_size
	var lab: LabExterior = _lab()
	var want: Array = [[true, false, false], [true, true, false], [true, true, true]]
	var problem: String = ""
	for size: int in want.size():
		GameState.lab_size = size
		GameState.lab_changed.emit()
		var got: Array[bool] = _lit(lab)
		if got != Array(want[size]):
			problem = "Lab size %d: expected %s, got %s" % [size, str(want[size]), str(got)]
			break
	GameState.lab_size = saved
	GameState.lab_changed.emit()
	lab.queue_free()
	return problem


func test_farm_places_the_lab_chiller_and_sign() -> String:
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var problem: String = ""
	var lab := farm.find_child("Lab", true, false) as LabExterior
	var chiller := farm.find_child("ChillerModel", true, false) as ModelSlot
	var sign := farm.find_child("SignModel", true, false) as ModelSlot
	if lab == null or chiller == null or sign == null:
		problem = "The farm should have Lab, ChillerModel and SignModel"
	elif lab.get_parent().name != "Airlock":
		problem = "The lab should hang off the Airlock so its click still opens the dome"
	elif sign.get_parent().name != "FieldCalPad":
		problem = "The sign should stand on the FieldCalPad"
	elif lab.find_child("Body", false, false) == null:
		problem = "The lab needs its collision Body"
	farm.free()
	return problem
