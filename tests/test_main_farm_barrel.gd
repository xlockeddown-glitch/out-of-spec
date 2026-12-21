extends RefCounted
## First Barrel (slice 385). The farm prompt, E and the models follow the
## same well through the last pipe and the fitting of the pump.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const WellTests: GDScript = preload("res://tests/test_well_site.gd")


func test_e_at_the_capped_well_opens_the_pump_screen() -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var farm: Node = await world._open_farm()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.barrel_state = {}
	GameState.well_state = WellTests._state("drilling", 2, 3)
	GameState.well_changed.emit()
	await world._stand(WellUI.spot() + Vector2.RIGHT * 2.0)
	var problem: String = ""
	if farm.verb_target().get("well") != "rig" or farm._barrel_site.visible:
		problem = "The rig should answer before the cap."
	GameState.well_state = WellTests._state("done", 3, 3)
	GameState.well_changed.emit()
	if farm.verb_target().get("barrel") != "setup" or farm._well_chosen() != "":
		problem = "Only the pump setup should answer at the cap."
	var tree: SceneTree = world._tree()
	tree.root.push_input(world._press(KEY_E))
	await world._frames(3)
	var screen: BarrelUI = tree.get_first_node_in_group(BarrelUI.GROUP) as BarrelUI
	if screen == null:
		problem = "E should open the pump screen."
	else:
		screen.button_for("setup").pressed.emit()
		await world._frames()
		screen.free()
		if not farm._barrel_site.visible or farm.verb_target().get("barrel") != "pump":
			problem = "Setup should put the pump on the pad and change the prompt."
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem
