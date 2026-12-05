extends RefCounted

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
# SHA-256 of the pipe-separated grid rows from the pre-pump-house layout rules.
const DEPTH_GRIDS: Dictionary[Vector3i, String] = {
	Vector3i(1, 1, 1): "83644f6e0425dbfc835739ce1f65dda87a0f62b0e45b46cb0ac6de16ddf2c0d3",
	Vector3i(99, 1, 7): "0c9a8e80c4d408d477e5b84282864a3d3427f3fb8de8d48ccbf63db6337ab96e",
	Vector3i(424242, 1, 100): "9614344567dacc72c9de712f0bbd21bd620adc1c650de0492d6cedc68d6845cb",
	Vector3i(99, 2, 7): "80c596c99b9063ac054530ccddcb88a854bbb94a3d8b6923023c42c61f95bb5a",
	Vector3i(99, 3, 7): "2bfb7786dd920cdf09726c182a33d3835f0db84acfc2b48bc7f0d92923b7b616",
	Vector3i(99, 4, 7): "9614344567dacc72c9de712f0bbd21bd620adc1c650de0492d6cedc68d6845cb",
	Vector3i(99, 5, 7): "11840c921598197d685ffa7598da10be0b5f65cfed45bf7ce0145cbbecead904",
	Vector3i(99, 6, 7): "e0b15c2a9c95725da0ef11d481581781cfc365590051be1b5f806478b8149e31",
}
const OTHER_HUB_GRIDS: Dictionary[String, String] = {
	ZoneDepth.ZONE: "c132a45c2a9a2d59f94801c60329db8e779200a054fc628d99a00a25beab4220",
	MineDepth.ZONE: "748044ae7f2c52c623726a5f1b6dff6087626cea9615ec4fc9a4fe44a9c4bb45",
	IceDepth.ZONE: "54420eb9fcdc0f3887d455dcfab80f897ed711148aef361c31d6550b4b691052",
}


func test_hub_water_rock_and_connected_gallery() -> String:
	var grid: PackedStringArray = AquiferDepth.hub_grid()
	var bounds := Rect2i(0, 0, 24, 22)
	if grid.size() != bounds.size.y:
		return "The Aquifer hub must have 22 rows."
	for row: String in grid:
		if row.length() != bounds.size.x:
			return "The Aquifer hub must be 24 cells wide."
	var pool: Rect2i = AquiferDepth.HUB_POOL
	if pool.get_area() <= 6 or not bounds.encloses(pool.grow(1)):
		return "The hub needs a larger pool with room for a gallery."
	var queue: Array[Vector2i] = [ZoneDepth.START_CELL]
	var seen: Dictionary = {}
	seen[ZoneDepth.START_CELL] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if bounds.has_point(next) and not seen.has(next) and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)

	for cell: Vector2i in [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HUB_LIFT_CELL,
			TunnelRock.cell_of(GameState.TUNNEL_START.origin), TunnelRock.cell_of(GameState.TUNNEL_EXIT),
			AquiferDepth.HATCH_CELL, AquiferDepth.CRATE_CELL, AquiferDepth.SIGN_CELL, Camp.cell(AquiferDepth.ZONE)]:
		if not seen.has(cell) or not TunnelRock.holds_body_in(grid, _parking(grid, cell)):
			return "Aquifer hub key cell %s is unreachable or too small for the rover." % str(cell)
	for y: int in bounds.size.y:
		for x: int in bounds.size.x:
			var cell := Vector2i(x, y)
			var tile: String = grid[y][x]
			if (tile == "w") != pool.has_point(cell):
				return "The hub water and pool decoration disagree at %s." % str(cell)
			if not pool.has_point(cell) and (pool.grow(1).has_point(cell) or AquiferDepth.LANDING.has_point(cell) 					or Rect2i(10, 13, 3, 8).has_point(cell)):
				if tile != "." or not seen.has(cell):
					return "Aquifer gallery, landing or stem cell %s is blocked." % str(cell)
			if tile == "." and not seen.has(cell):
				return "Aquifer hub floor %s is isolated." % str(cell)
	if AquiferDepth.PUMP_ABUTMENTS.is_empty() or not pool.has_point(AquiferDepth.PUMP_HOUSE_CELL):
		return "The pump house needs rock abutments beside its site over the pool."
	for cell: Vector2i in AquiferDepth.PUMP_ABUTMENTS:
		if grid[cell.y][cell.x] != "#" or TunnelRock.holds_body_in(grid, _parking(grid, cell)):
			return "The pump-house abutment must be solid rock at %s." % str(cell)
	return ""


func test_aquifer_hub_routing_and_other_hubs_unchanged() -> String:
	var old_depth: int = ZoneDepth.local_depth
	var old_layout: Dictionary = ZoneDepth.local_layout
	var old_zone: String = ZoneDepth.local_zone
	ZoneDepth.set_local(0, {}, AquiferDepth.ZONE)
	var expected: PackedStringArray = AquiferDepth.hub_grid()
	var problem: String = ""
	if TunnelRock.grid() != expected or ZoneDepth.grid_for(0, 1, 0, AquiferDepth.ZONE) != expected:
		problem = "The scene and host must use the pump-house grid."
	for zone: String in OTHER_HUB_GRIDS:
		ZoneDepth.set_local(0, {}, zone)
		var grid: PackedStringArray = ZoneDepth.grid_for(0, 1, 0, zone)
		if TunnelRock.grid() != grid or "|".join(grid).sha256_text() != OTHER_HUB_GRIDS[zone]:
			problem = "Hub routing or layout changed for %s." % zone
			break
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return problem


func test_aquifer_depth_grids_unchanged() -> String:
	for sample: Vector3i in DEPTH_GRIDS:
		var grid: PackedStringArray = AquiferDepth.layout(sample.x, sample.y, sample.z)["grid"]
		if "|".join(grid).sha256_text() != DEPTH_GRIDS[sample]:
			return "Aquifer grid changed for (seed, depth, day) %s." % str(sample)
	return ""


func _parking(grid: PackedStringArray, cell: Vector2i) -> Transform3D:
	return Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, cell))


func test_aquifer_hub_loads_old_rover_parking() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var data: Dictionary = gs.farm_to_dict()
	data["rover_zone"] = AquiferDepth.ZONE
	var grid: PackedStringArray = AquiferDepth.hub_grid()
	var problem: String = ""
	# All three cells held floor before the hall. The first two now block the rover.
	for sample: Array in [[Vector2i(13, 9), "w"], [Vector2i(8, 8), "#"], [AquiferDepth.HATCH_CELL, "."]]:
		var cell: Vector2i = sample[0]
		if grid[cell.y][cell.x] != sample[1]:
			problem = "Old parking fixture %s must now be %s." % [cell, sample[1]]
			break
		var parked: Transform3D = _parking(grid, cell)
		var blocked: bool = sample[1] != "."
		data["rover_transforms"][GameState.TUNNEL_ROVER] = parked
		problem = gs.farm_from_dict(data.duplicate(true))
		if problem != "":
			break
		var expected: Transform3D = GameState.TUNNEL_START if blocked else parked
		var expected_epoch: int = int(data.get("rover_epoch", 0)) + int(blocked)
		if gs.parked_rover_transform(GameState.TUNNEL_ROVER) != expected or gs.rover_epoch != expected_epoch:
			problem = "Aquifer hub parking at %s loaded with the wrong transform or epoch." % str(cell)
			break
	gs.free()
	return problem


func test_pump_house_protocol() -> String:
	return "" if CoopSession.PROTOCOL == 86 else "The pump-house hub requires protocol 86."
