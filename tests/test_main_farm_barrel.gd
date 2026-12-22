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


## The rig's use ends at the cap, where the barrel's begins, so E only ever chooses
## between the claim and one of them: the nearer spot, and the claim on a tie.
func test_e_takes_the_nearest_of_the_claim_and_the_well() -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var farm: Node = await world._open_farm()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.barrel_state = {}
	GameState.claim_state = ClaimCase.clean().merged({ "called": true, "met": true, "scooped": true, "weighed": true }, true)
	var problem: String = ""
	for stage: String in ["drilling", "done"]:
		var key: String = "well" if stage == "drilling" else "barrel"
		var use: String = "rig" if stage == "drilling" else "setup"
		GameState.well_state = WellTests._state(stage, 3, 3)
		# Away from Roz, with the board and the well both in reach between them.
		var site: Vector2 = ClaimCase.BOARD_AT + Vector2(0.0, -4.0)
		GameState.well_state.site = [site.x, site.y]
		GameState.well_changed.emit()
		for spot: Array in [[-1.0, true], [-2.0, true], [-2.75, false]]:
			await world._stand(ClaimCase.BOARD_AT + Vector2(0.0, spot[0]))
			var at_claim: bool = spot[1]
			var well: Dictionary = farm._well_target()
			var barrel: Dictionary = farm._barrel_target()
			if farm._claim_target().get("claim") != "board" or (barrel if key == "well" else well) != {} or (well if key == "well" else barrel).get(key) != use:
				problem = "At %s m the board and only the %s should be in reach." % [spot[0], key]
				break
			var target: Dictionary = farm.verb_target()
			if target.get("claim", "") != ("board" if at_claim else "") or target.get(key, "") != ("" if at_claim else use):
				problem = "At %s m by the %s, E should take the nearer spot, got %s." % [spot[0], key, target]
				break
			var chosen: String = farm._well_chosen() if key == "well" else farm._barrel_chosen()
			if farm._claim_chosen() != target.get("claim", "") or chosen != target.get(key, ""):
				problem = "The key should do what the prompt says at %s m." % spot[0]
				break
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem


func test_load_then_sell_by_e_and_keep_the_rack_can() -> String:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var waits: bool = GameClock.morning_waits
	var farm: Node = await world._open_farm()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	GameState.well_state = WellTests._state("done", 3, 3)
	GameState.barrel_state = {}
	GameState.marmalade_state = {}
	GameState.marmalade_secret = {}
	GameState.well_changed.emit()
	var pad: Vector2 = WellUI.spot()
	await world._stand(pad + Vector2.RIGHT * 2.0)
	GameState.barrel_setup()
	GameState.barrel_state.span = -GameState.barrel_secret.error
	GameState.barrel_pump(true)
	BarrelCase.fill(GameState, 1.0)
	GameState.barrel_sell()
	var problem: String = ""
	if farm.verb_target().get("barrel") != "pump":
		problem = "The sold pad must still answer E."
	GameState.marmalade_next()
	GameState.barrel_state.span = -GameState.barrel_secret.error
	GameState.barrel_pump(true)
	BarrelCase.fill(GameState, 1.0)
	GameState.marmalade_seal()
	var rover: RoverController = farm._rover
	GameState.rover_cans[rover.rover_id] = RoverFuel.CAN_L
	GameState.fuel_changed.emit()
	await world._park(farm, pad + Vector2.RIGHT * 4.0)
	if world._verb(farm) != MarmaladeRun.line("verb_load") or not is_instance_valid(farm._barrel_site._drum) or not farm._barrel_site._drum.visible:
		problem = "The pad needs a drum and a load prompt."
	else:
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		if not is_instance_valid(rover._drum) or not rover._drum.visible or farm._barrel_site._drum.visible \
				or not rover._rack_can.visible or rover._drum.position.x >= 0.0 or rover._rack_can.position.x <= 0.0:
			problem = "Load the drum across from the can."
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		CoopWalkers.out.erase(GameState.local_player_id)
		await world._park(farm, Vector2(bay.x, bay.z))
		if world._verb(farm) != MarmaladeRun.line("verb_sell"):
			problem = "Bram should offer to buy the parked drum."
		else:
			# Only the owner of the carrying tractor is offered the sale.
			GameState.marmalade_state.drum_at = "rover_player_2"
			GameState.rover_owners["rover_player_2"] = "player_2"
			GameState.rover_transforms["rover_player_2"] = Transform3D(Basis(), bay)
			if not MarmaladeRun.at_bay(GameState, GameState.local_player_id):
				problem = "The setup needs the other drum at the bay."
			elif world._verb(farm) == MarmaladeRun.line("verb_sell"):
				problem = "Another player's drum must not be offered for sale."
			GameState.marmalade_state.drum_at = rover.rover_id
			GameState.rover_owners.erase("rover_player_2")
			GameState.rover_transforms.erase("rover_player_2")
			# Selling takes E only: F still gets the driver out, and back in.
			world._tree().root.push_input(world._press(KEY_F))
			await world._frames(3)
			if not CoopWalkers.on_foot():
				problem = "With a drum to sell the driver must still get out."
			world._tree().root.push_input(world._press(KEY_F))
			await world._frames(3)
			if CoopWalkers.on_foot() or world._verb(farm) != MarmaladeRun.line("verb_sell"):
				problem = "F should put the driver back, with the sale still offered."
			world._tree().root.push_input(world._press(KEY_E))
			await world._frames(3)
			if GameState.marmalade_state.phase != "rest" or rover._drum.visible or world._verb(farm) == MarmaladeRun.line("verb_sell"):
				problem = "Selling should remove the drum and give the key back."
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.morning_waits = waits
	return problem
