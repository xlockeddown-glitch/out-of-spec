extends RefCounted


const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

func test_mine_hub_grid_and_routing() -> String:
	var grid: PackedStringArray = MineDepth.hub_grid()
	if grid.size() != TunnelRock.MAP.size():
		return "Mine hub height differs from the Lava hub."
	for row: String in grid:
		if row.length() != TunnelRock.MAP[0].length():
			return "Mine hub width differs from the Lava hub."
	if grid == TunnelRock.MAP:
		return "The Mine hub still uses the Lava layout."
	var old_depth: int = ZoneDepth.local_depth
	var old_layout: Dictionary = ZoneDepth.local_layout
	var old_zone: String = ZoneDepth.local_zone
	var problem: String = ""
	for zone: String in [MineDepth.ZONE, ZoneDepth.ZONE]:
		var expected: PackedStringArray = grid if zone == MineDepth.ZONE else TunnelRock.MAP
		ZoneDepth.set_local(0, {}, zone)
		if TunnelRock.grid() != expected or ZoneDepth.grid_for(0, 1, 0, zone) != expected:
			problem = "Scene or host hub grid is wrong for %s." % zone
			break
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return problem


func test_mine_hub_connects_key_cells() -> String:
	var grid: PackedStringArray = MineDepth.hub_grid()
	var start: Vector2i = TunnelRock.cell_of(GameState.TUNNEL_START.origin)
	var keys: Array[Vector2i] = [
		start, ZoneDepth.START_CELL, ZoneDepth.UP_CELL, TunnelRock.cell_of(GameState.TUNNEL_EXIT),
		MineDepth.HATCH_CELL, MineDepth.HATCH_CELL + Vector2i.DOWN,
		MineDepth.CRATE_CELL, MineDepth.SIGN_CELL, MineDepth.WINCH_CELL,
		ZoneDepth.HUB_LIFT_CELL, ZoneDepth.HUB_LIFT_CELL + Vector2i.DOWN,
	]
	for cell: Vector2i in keys:
		if grid[cell.y][cell.x] != ".":
			return "Mine hub key cell %s is blocked." % str(cell)
	var queue: Array[Vector2i] = [start]
	var seen: Dictionary = {}
	seen[start] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if not Rect2i(0, 0, grid[0].length(), grid.size()).has_point(next):
				continue
			if not seen.has(next) and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)
	for cell: Vector2i in keys:
		if not seen.has(cell):
			return "Mine hub key cell %s is disconnected from the landing." % str(cell)
	return ""


func test_mine_depth_one_layout_hash() -> String:
	var layout: Dictionary = MineDepth.layout(1, 1, 0).duplicate(true)
	layout.erase("bad_air")  # slice 184 adds bad_air; the pin guards the rest.
	layout.erase("charges")  # slice 185 adds charges; the pin guards the rest.
	layout.erase("mouths")  # slice 838 names the rooms' mouths; the pin guards the rest.
	# Slice 186 redraws some scrap as lost_gear / robot_parts; count those as scrap so the pin keeps
	# guarding the hub layout whatever this seed and day roll for gear (test_mine_finds pins gear).
	for find: Dictionary in layout.get("finds", []):
		if str(find["kind"]) in ["lost_gear", "robot_parts"]:
			find["kind"] = "scrap"
	if str(layout).hash() != 1479704548:
		return "The new Mine hub changed the pinned depth-one layout."
	return ""


func test_mine_hub_protocol() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "The Mine hub requires protocol %d." % ProtocolPin.EXPECTED


func test_mine_hub_rover_footprint() -> String:
	var grid: PackedStringArray = MineDepth.hub_grid()
	for cell: Vector2i in [TunnelRock.cell_of(GameState.TUNNEL_START.origin), MineDepth.HATCH_CELL, MineDepth.CRATE_CELL,
			MineDepth.SIGN_CELL, ZoneDepth.HUB_LIFT_CELL]:
		if not TunnelRock.holds_body_in(grid, Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, cell))):
			return "A rover does not fit at Mine hub cell %s." % str(cell)
	for cell: Vector2i in [Vector2i(10, 14), Vector2i(13, 14), Vector2i(10, 16), Vector2i(5, 11)]:
		if TunnelRock.holds_body_in(grid, Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, cell))):
			return "A rover fits on rock or former Lava floor at %s." % str(cell)
	return ""
