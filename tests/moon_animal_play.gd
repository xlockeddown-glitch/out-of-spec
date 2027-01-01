extends RefCounted
## Plays with the animals of MoonMeetings on a moon, for the suites that extend this one. No tests here.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const ME: String = "player_1"
const DAY: int = 65
const SIGNED: Dictionary = { "jar": 0, "rock": "potato", "name": "Crumb", "by": ME, "signed_day": 62, "arrives_day": 65 }


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _trip(place: String) -> Dictionary:
	var trip: Dictionary = { "moon": place, "ends_at": DAY + 3.0 }
	if Shuttle.is_long_haul(place):
		trip.expedition = true
	return trip


## Runs `body(hub)` with this player on the moon `place`, and puts everything back.
func _on(place: String, body: Callable) -> String:
	var picking: bool = _tree().root.physics_object_picking
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var met: Dictionary = GameState.animals_met.duplicate(true)
	var calm: bool = GameSettings.reduced_effects()
	var tethered: bool = PhobosWalker.tethered
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameState.own_moon = SIGNED.duplicate(true)
		GameState.animals_met = {}
		GameClock.elapsed_days = DAY + 0.2
		GameState.shuttle_trips = { ME: _trip(place) }
		GameState.player_places[ME] = [place, 0]
		var path: String = {Shuttle.OWN: SceneSwitcher.OWN_MOON_SCENE, BeltHub.BELT: SceneSwitcher.BELT_SCENE,
				Shuttle.PHOBOS: SceneSwitcher.PHOBOS_SCENE, Shuttle.DEIMOS: SceneSwitcher.DEIMOS_SCENE}.get(place, SceneSwitcher.MOON_HUB_SCENE)
		var hub := (load(path) as PackedScene).instantiate() as PhobosHub
		hub.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(hub)
		var said: String = await body.call(hub)
		hub.free()
		return said)
	GameState.shuttle_trips = trips
	GameState.animals_met = met
	CoopWalkers.out.erase(ME)
	GameSettings.set_reduced_effects(calm)
	PhobosWalker.tethered = tethered
	_tree().root.physics_object_picking = picking
	return problem


func _press(pad: bool = false) -> void:
	var event: InputEvent
	if pad:
		event = InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
	else:
		event = InputEventKey.new()
		event.physical_keycode = KEY_E
		event.keycode = KEY_E
	for down: bool in [true, false]:
		event = event.duplicate()
		event.pressed = down
		_tree().root.push_input(event)


## Moves the animal's own time on, a little at a time.
func _run(animal: MoonAnimal, until: Callable, most_s: float = 20.0) -> bool:
	for i: int in roundi(most_s / 0.05):
		if until.call():
			return true
		animal._process(0.05)
	return until.call()


func _stand_by(hub: PhobosHub, at: Vector3, off: Vector3) -> void:
	hub.walker.global_position = at + off
	hub.walker.velocity = Vector3.ZERO
