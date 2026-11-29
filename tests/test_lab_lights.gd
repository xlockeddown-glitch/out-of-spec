extends RefCounted
## The lab's lights follow the game: the chiller bar shows the dome climate, the
## cal pad sign shows whether the pad is free, and the apex beacon blinks at night.

const TEAL: Color = Color("#38E1C6")
const AMBER: Color = Color("#F5A623")


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _emission(slot: ModelSlot, part_name: String) -> Color:
	var part := slot.find_child(part_name, true, false) as MeshInstance3D
	if part == null:
		return Color.BLACK
	var glow := part.get_surface_override_material(0) as BaseMaterial3D
	return glow.emission if glow else Color.BLACK


func _lamp(model: String, source: LabStatusLamp.Source, part_name: String, parent: Node = null) -> LabStatusLamp:
	var lamp := LabStatusLamp.new()
	lamp.model_path = model
	lamp.source = source
	lamp.lamp_part = part_name
	(parent if parent else _root()).add_child(lamp)
	return lamp


func test_in_band_is_teal_and_out_of_band_is_amber() -> String:
	if not LabStatusLamp.climate_in_band(PackedStringArray()):
		return "No pause causes should read in band"
	if LabStatusLamp.climate_in_band(PackedStringArray(["humidity"])):
		return "A pause cause should read out of band"
	if LabStatusLamp.lamp_color(true) != TEAL or LabStatusLamp.lamp_color(false) != AMBER:
		return "Lamp colours should be teal (good) and amber (bad)"
	var lamp: LabStatusLamp = _lamp("res://assets/voxels/dome_hvac_chiller.glb", LabStatusLamp.Source.CLIMATE, "emit_status_bar")
	var got: Color = _emission(lamp, "emit_status_bar")
	var want: Color = TEAL if not GameState.is_molt_paused() else AMBER
	lamp.queue_free()
	return "" if got.is_equal_approx(want) else "Chiller bar glow %s, expected %s" % [got, want]


func test_pad_free_is_teal_and_busy_is_amber() -> String:
	if not LabStatusLamp.pad_free(false) or LabStatusLamp.pad_free(true):
		return "The pad is free only while no rover is inside"
	var pad := ParkingPad.new()
	_root().add_child(pad)
	var lamp: LabStatusLamp = _lamp("res://assets/voxels/cal_pad_sign.glb", LabStatusLamp.Source.PAD, "emit_display", pad)
	var problem: String = ""
	if not _emission(lamp, "emit_display").is_equal_approx(TEAL):
		problem = "A free pad should show teal"
	pad.rover_inside = true
	pad.rover_entered.emit()
	if problem == "" and not _emission(lamp, "emit_display").is_equal_approx(AMBER):
		problem = "A busy pad should show amber"
	pad.rover_inside = false
	pad.rover_exited.emit()
	if problem == "" and not _emission(lamp, "emit_display").is_equal_approx(TEAL):
		problem = "The pad should go teal again when the rover leaves"
	pad.queue_free()
	return problem


func test_beacon_blinks_at_night_and_not_by_day() -> String:
	if not LabExterior.is_night(2.0, 4.5, 19.5) or not LabExterior.is_night(21.0, 4.5, 19.5):
		return "02:00 and 21:00 should be night"
	if LabExterior.is_night(12.0, 4.5, 19.5):
		return "Noon should not be night"
	var seen_on: bool = false
	var seen_off: bool = false
	for step: int in 40:
		var lit: bool = LabExterior.beacon_lit(23.0, 4.5, 19.5, step * 0.1)
		seen_on = seen_on or lit
		seen_off = seen_off or not lit
	if not (seen_on and seen_off):
		return "The beacon should flash at night (on %s, off %s)" % [seen_on, seen_off]
	for step: int in 40:
		if LabExterior.beacon_lit(12.0, 4.5, 19.5, step * 0.1):
			return "The beacon should stay off by day"
	return ""


func test_beacon_part_hides_by_day() -> String:
	var lab := LabExterior.new()
	lab.model_path = "res://assets/voxels/geodesic_lab.glb"
	lab.model_scale = 0.2
	_root().add_child(lab)
	var beacon := lab.find_child(LabExterior.BEACON_PART, true, false) as Node3D
	if beacon == null:
		lab.queue_free()
		return "The lab model needs an emit_beacon part"
	var saved: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.25  # 12:00
	lab._process(0.0)
	var day_visible: bool = beacon.visible
	lab.queue_free()
	GameClock.elapsed_days = saved
	return "" if not day_visible else "The beacon should be off at noon"


func test_farm_wires_the_lamp_scripts() -> String:
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var problem: String = ""
	var chiller := farm.find_child("ChillerModel", true, false) as LabStatusLamp
	var sign := farm.find_child("SignModel", true, false) as LabStatusLamp
	var lab := farm.find_child("Lab", true, false) as LabExterior
	if chiller == null or sign == null or lab == null:
		problem = "The farm should use LabStatusLamp on the chiller and sign, LabExterior on the lab"
	elif chiller.source != LabStatusLamp.Source.CLIMATE or chiller.lamp_part != "emit_status_bar":
		problem = "The chiller lamp should follow the climate on emit_status_bar"
	elif sign.source != LabStatusLamp.Source.PAD or sign.lamp_part != "emit_display":
		problem = "The sign lamp should follow the pad on emit_display"
	farm.free()
	return problem
