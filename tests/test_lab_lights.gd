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
	if not LabStatusLamp.climate_in_band(DriftingSensor.Band.GUARDBAND):
		return "A reading in the guard band is still in band"
	if LabStatusLamp.climate_in_band(DriftingSensor.Band.OUT_OF_TOLERANCE):
		return "A reading out of tolerance should read out of band"
	if LabStatusLamp.lamp_color(true) != TEAL or LabStatusLamp.lamp_color(false) != AMBER:
		return "Lamp colours should be teal (good) and amber (bad)"
	var lamp: LabStatusLamp = _lamp("res://assets/voxels/dome_hvac_chiller.glb", LabStatusLamp.Source.CLIMATE, "emit_status_bar")
	var got: Color = _emission(lamp, "emit_status_bar")
	var want: Color = TEAL if SpiderMood.display_band("") != DriftingSensor.Band.OUT_OF_TOLERANCE else AMBER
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


func _set_hour(hour: float) -> void:
	GameClock.elapsed_days = fmod(hour - GameClock.DAY_START_HOUR + 24.0, 24.0) / 24.0


func test_night_boundaries_are_exact() -> String:
	if LabExterior.is_night(4.5, 4.5, 19.5):
		return "Dawn hour itself should be day"
	if not LabExterior.is_night(19.5, 4.5, 19.5):
		return "Dusk hour itself should be night"
	return ""


func test_beacon_part_follows_the_clock() -> String:
	var lab := LabExterior.new()
	lab.model_path = "res://assets/voxels/geodesic_lab.glb"
	lab.model_scale = 0.2 * LabDome.SCALE
	_root().add_child(lab)
	var beacon := lab.find_child(LabExterior.BEACON_PART, true, false) as Node3D
	if beacon == null:
		lab.queue_free()
		return "The lab model needs an emit_beacon part"
	var saved: float = GameClock.elapsed_days
	var problem: String = ""
	_set_hour(12.0)
	lab._process(0.0)
	if beacon.visible:
		problem = "The beacon should be off at noon"
	# Night: _time is 0 so the first phase is on, then 1.0 s later (0.5 Hz) it is off.
	_set_hour(23.0)
	lab._process(0.1)
	if problem == "" and not beacon.visible:
		problem = "The beacon should turn on at night"
	lab._process(1.0)
	if problem == "" and beacon.visible:
		problem = "The beacon should blink off later in the night"
	lab._process(1.0)
	if problem == "" and not beacon.visible:
		problem = "The beacon should blink back on"
	_set_hour(12.0)
	lab._process(0.0)
	if problem == "" and beacon.visible:
		problem = "The beacon should go off again at dawn"
	lab.queue_free()
	GameClock.elapsed_days = saved
	return problem


func test_climate_lamp_follows_live_transition() -> String:
	var lamp: LabStatusLamp = _lamp("res://assets/voxels/dome_hvac_chiller.glb", LabStatusLamp.Source.CLIMATE, "emit_status_bar")
	var sensor: DriftingSensor = GameState.hygrometer
	var saved_error: float = sensor.error
	var problem: String = ""
	sensor.error = 0.0
	GameState.molt_changed.emit(0.0, 0)
	if not _emission(lamp, "emit_status_bar").is_equal_approx(TEAL):
		problem = "In-band climate should show teal"
	sensor.error = sensor.mpe * 10.0
	if problem == "" and GameState.molt_pause_causes().is_empty():
		problem = "Test setup: a huge hygrometer error should pause the molt"
	GameState.molt_changed.emit(0.0, 0)
	if problem == "" and not _emission(lamp, "emit_status_bar").is_equal_approx(AMBER):
		problem = "Out-of-band climate should turn amber on molt_changed"
	sensor.error = 0.0
	GameState.molt_changed.emit(0.0, 0)
	if problem == "" and not _emission(lamp, "emit_status_bar").is_equal_approx(TEAL):
		problem = "Climate back in band should turn teal again"
	sensor.error = saved_error
	lamp.queue_free()
	return problem


func test_recolour_does_not_tint_other_instances() -> String:
	var path := "res://assets/voxels/dome_hvac_chiller.glb"
	var a := ModelSlot.new()
	a.model_path = path
	var b := ModelSlot.new()
	b.model_path = path
	_root().add_child(a)
	_root().add_child(b)
	var before: Color = _emission(b, "emit_status_bar")
	var problem: String = ""
	if not a.set_part_color("emit_status_bar", Color.HOT_PINK):
		problem = "set_part_color should tint a loaded emit part"
	elif not _emission(a, "emit_status_bar").is_equal_approx(Color.HOT_PINK):
		problem = "The recoloured slot should show the new colour"
	elif not _emission(b, "emit_status_bar").is_equal_approx(before):
		problem = "Recolouring one slot must not tint another instance of the model"
	else:
		var first := (a.find_child("emit_status_bar", true, false) as MeshInstance3D).get_surface_override_material(0)
		a.set_part_color("emit_status_bar", Color.RED)
		var second := (a.find_child("emit_status_bar", true, false) as MeshInstance3D).get_surface_override_material(0)
		if first != second:
			problem = "Repeated recolours should reuse the one private material"
	a.queue_free()
	b.queue_free()
	return problem


func test_pad_lamp_without_pad_does_not_recolour() -> String:
	var lamp: LabStatusLamp = _lamp("res://assets/voxels/cal_pad_sign.glb", LabStatusLamp.Source.PAD, "emit_display")
	# Check the lamp never tinted, from _ready() or refresh(): a "same colour before and after
	# refresh" check would pass if _ready() had already recoloured it.
	lamp.refresh()
	var problem: String = ""
	if lamp._applied or not lamp._tinted.is_empty():
		problem = "A PAD lamp with no pad must not recolour"
	lamp.queue_free()
	return problem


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
	elif not sign.get_parent() is ParkingPad:
		problem = "The sign lamp's parent should be the ParkingPad"
	farm.free()
	return problem
