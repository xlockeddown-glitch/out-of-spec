class_name MoonHub
extends BeltHub
## Frostline Base shares the long-haul dock, camp, board and recovery console.
## All shelter geometry, colors and text are [PLACEHOLDER].

const SHELTER_AT := Vector3(10.0, 0.0, -12.0)
const SHELTER_HALF := Vector2(2.5, 2.0)
const ICE := Color(0.67, 0.81, 0.88)
const ICE_PLATE := Color(0.39, 0.57, 0.66)

var shelter_click: Clickable


func _moon() -> String:
	return Shuttle.OUTER_MOONS


func _title() -> String:
	return Shuttle.text("moon_hub_title")


func _board_painted() -> String:
	return Shuttle.text("moon_board_notice")


func _deck_color() -> Color:
	return ICE


func _plate_color() -> Color:
	return ICE_PLATE


func _build_drifters() -> void:
	pass


## No claim hatch: the Outer Moons have no depths yet.
func _build_hatch() -> void:
	pass


## No shop either.
func _build_shop() -> void:
	pass


func _build_hab() -> void:
	add_child(_part("ShelterFloor", SHELTER_AT, Vector3(5.6, 0.12, 4.4), ICE_PLATE))
	# Leave the front and the top open so the walker is visible from the camera.
	add_child(_part("ShelterBack", SHELTER_AT + Vector3(0, 1.5, -2.2), Vector3(5.6, 3, 0.4), HAB, true))
	add_child(_part("ShelterWest", SHELTER_AT + Vector3(-2.7, 1.5, 0), Vector3(0.4, 3, 4.4), HAB, true))
	add_child(_part("ShelterEast", SHELTER_AT + Vector3(2.7, 1.5, 0), Vector3(0.4, 3, 4.4), HAB, true))
	add_child(_part("ShelterLintel", SHELTER_AT + Vector3(0, 3.1, 2.2), Vector3(5.8, 0.2, 0.6), ICE_PLATE))
	add_child(_label(Shuttle.text("moon_shelter_label"), SHELTER_AT + Vector3(0, 3.5, 2.3), 32, MoonLook.SCREEN_GLOW))
	shelter_click = _clickable(Clickable.new(), SHELTER_AT + Vector3(0, 0.1, 0), Vector3(5, 0.2, 4), Shuttle.text("moon_shelter_hint"))
	shelter_click.name = "Shelter"
	shelter_click.clicked.connect(_on_shelter)


func shelter_reading() -> float:
	var now: float = GameClock.elapsed_days
	var state: Array = GameState.dose_state.get(GameState.local_player_id, DoseRules.fresh(now))
	return DoseRules.reading(state, now, 0, true)


func _on_shelter() -> void:
	if _busy:
		return
	var offset: Vector3 = walker.global_position - SHELTER_AT
	if absf(offset.x) > SHELTER_HALF.x or absf(offset.z) > SHELTER_HALF.y:
		_toast(Shuttle.text("moon_shelter_hint"))
		return
	var dose: float = shelter_reading()
	if dose > 0.0:
		# An accepted depth-zero report always clears dose on the host (_set_place runs on
		# every accepted report, even at an unchanged place). A guest's synced state can
		# arrive after the reply, so the reading is the confirmed reset, not a guess.
		_busy = true
		var problem: String = await FarmCommands.request(&"report_place", [_moon(), 0])
		_busy = false
		if not is_inside_tree():
			return
		if problem != "":
			_toast(problem)
			return
		var now: float = GameClock.elapsed_days
		dose = DoseRules.reading(DoseRules.shelter_reset(now), now, 0, true)
	_toast(Shuttle.text("moon_shelter_reading") % SP811.integer(roundi(dose)))
