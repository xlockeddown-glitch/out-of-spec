extends RefCounted

const Q := preload("res://scripts/quest/polar_balloon_quest.gd")
const ROUTE := [[&"side_step", "talk", "pump"], [&"side_step", "open", "tape"], [&"side_step", "play", "carry"],
	[&"side_step", "serve", "wait"], [&"side_step", "play", "cold"], [&"side_step", "open", "size"], [&"side_answer", 180.0, "photo"]]
var run := preload("res://tests/helpers/far_bench_run.gd").new(Q.new(), ROUTE, 61)


func test_volume_ratio_and_door() -> String:
	var d := Q.tune()
	var fits: Array[int] = []
	for cm: float in d.fills_cm:
		var cold := roundi(pow(pow(cm, 3) * d.porch_k / d.room_k, 1.0 / 3.0))
		if cold != Q.cooled(cm):
			return "The tape must follow the cube root of the volume."
		if cm <= d.door_cm and cold == d.hoop_cm:
			fits.append(roundi(cm))
	return "" if fits == [180] and Q.cooled(d.trial_cm) == 144 and d.door_cm < 200 else "Check the hoop and door."


func test_indoor_return_and_photo() -> String:
	return run.solo(100)


func test_guest_pumps_and_measures() -> String:
	return run.guest_run()


func test_balloon_pages() -> String:
	return await run.sizes()


func test_the_board_opens_and_the_photo_stays_at_the_hut() -> String:
	var hub := preload("res://tests/test_flag_rope_scene.gd").new()
	return await hub._in_hub(Vector2i(844, 390), "", func(scene: Node) -> String:
		preload("res://tests/test_load_offers.gd")._before_far_board(GameState, Q.ZONE, 61)
		GameState.side_quests()
		await hub._drive(scene, PolarDepth.sign_position() + Vector3(0, 0, 2))
		await hub._press_interact()
		var page := hub._card(scene)
		if page == null or page.quest != Q.ID:
			return "The polar notice board did not open Lowell's page."
		page.free()
		var porch := scene._decor.get_node("DrillHut/DunnPorch") as FarBenchProps
		if porch.visible:
			return "The photo was hung too soon."
		GameState.side_state[Q.ID].stage = "photo"
		GameState.side_changed.emit()
		if not porch.visible or porch.mesh.get_surface_count() != 1:
			return "Missing balloon or picture."
		await hub._press_interact()
		if hub._card(scene) != null:
			return "The finished balloon still stands in front of the notices."
		GameState.rover_fuel[GameState._tank_id(scene._rover.rover_id)] = 0.0
		await hub._settle()
		return "" if scene.verb_target().get("verb") == scene._tow_verb() else "The board took the tow key.")


func test_every_polar_board_is_reachable() -> String:
	return preload("res://tests/test_loud_case.gd").new()._with(func(farm: Node, who: String) -> String:
		preload("res://tests/test_load_offers.gd")._before_far_board(farm, Q.ZONE, 61)
		farm.side_quests()
		var seen := {}
		for seed_id: int in 100:
			var plan := ZoneDepth.hub_variant(Q.ZONE, seed_id)
			if seen.has(plan):
				continue
			seen[plan] = true
			farm.world_seed = seed_id
			var grid := PolarDepth.hub_grid_for(seed_id)
			var sign := TunnelRock.at_in(grid, PolarDepth.plan_for(seed_id).sign)
			var hatch := TunnelRock.at_in(grid, ZoneDepth.hub_hatch_cell_for(Q.ZONE, seed_id))
			var door := TunnelRock.at_in(grid, PolarCrawl.HUB_HATCH_CELL)
			run.stand(farm, who)
			if minf(sign.distance_to(hatch), sign.distance_to(door)) <= 2 * ZoneDepth.REACH_M \
					or run.job.place_problem(farm, who, "", "step", "talk") != "":
				return "The notice board conflicts with a hatch in plan %d." % plan
		return "" if seen.size() == PolarDepth.HUB_PLANS.size() else "Missed a polar plan.")
