extends RefCounted

const GameStateScript = preload("res://scripts/autoload/GameState.gd")


func test_rover_on_a_bank() -> String:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = "player_1"
	var problem: String = _bank_problem(gs)
	gs.free()
	return problem


func _bank_problem(gs: Node) -> String:
	for z: int in range(WestRiver.AREA.position.y, WestRiver.AREA.end.y):
		for x: int in range(WestRiver.AREA.position.x, WestRiver.AREA.end.x):
			var at := Vector2(x + 0.5, z + 0.5)
			if WestRiver.shore_m(at) > WestRiver.REACH_M or Terrain.clear_of_deep(at) != at or RiverPumpSite.covers(at, Terrain.ROVER_REACH_M):
				continue
			var centre: float = Terrain.height(at, gs.dug)
			var pose := Transform3D(Basis.IDENTITY, Vector3(at.x, centre, at.y))
			var high: float = Terrain.highest_under(pose, gs.dug)
			if high - centre <= RiverSave.OFF_GROUND_M:
				continue
			var ground := TerrainGround.new()
			ground._dug = gs.dug
			var live: float = ground.highest_under(pose, Terrain.ROVER_HALF_LENGTH_M, Terrain.ROVER_HALF_WIDTH_M)
			ground.free()
			if not is_equal_approx(live, high):
				return "The saved and live rover heights differ."
			for lift: float in [0.0, 1.0, -1.0]:
				pose.origin.y = high + lift
				gs.rover_transforms[gs.ROVER] = pose
				var count: int = RiverSave.settle(gs)
				var wanted: float = high if lift == 0.0 else high + 0.05
				if count != int(lift != 0.0) or not is_equal_approx(gs.rover_transforms[gs.ROVER].origin.y, wanted):
					return "Rover on bank, lift %s: moved %d, pose %s." % [lift, count, gs.rover_transforms[gs.ROVER]]
			return ""
	return "No steep bank found."
