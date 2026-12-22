extends RefCounted

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
# Ice depth 1 for seed 1, day 0, before the hall was added.
const DEPTH_ONE_GRID: PackedStringArray = [
	"########################",
	"########.......#########",
	"########.......#########",
	"########.......#########",
	"########.......#########",
	"########.......#########",
	"###########..###########",
	"###########..###########",
	"##.......##..##.......##",
	"##...........##.......##",
	"##....................##",
	"##.......##...........##",
	"##.......##..##.......##",
	"##########...###########",
	"##########...###########",
	"########.......#########",
	"########.......#########",
	"########.......#########",
	"########.......#########",
	"##########...###########",
	"##########...###########",
	"########################",
]


func test_ice_hub_grid_and_routing() -> String:
	var grid: PackedStringArray = IceDepth.hub_grid()
	if grid.size() != TunnelRock.MAP.size():
		return "Ice hub height differs from the Lava hub."
	for row: String in grid:
		if row.length() != TunnelRock.MAP[0].length():
			return "Ice hub width differs from the Lava hub."
	if grid == TunnelRock.MAP:
		return "The Ice hub still uses the Lava layout."
	var expected_hubs: Dictionary[String, PackedStringArray] = {
		IceDepth.ZONE: grid,
		AquiferDepth.ZONE: AquiferDepth.hub_grid(),
		MineDepth.ZONE: MineDepth.hub_grid(),
		ZoneDepth.ZONE: TunnelRock.MAP,
	}
	var old_depth: int = ZoneDepth.local_depth
	var old_layout: Dictionary = ZoneDepth.local_layout
	var old_zone: String = ZoneDepth.local_zone
	var problem: String = ""
	for zone: String in expected_hubs:
		ZoneDepth.set_local(0, {}, zone)
		if TunnelRock.grid() != expected_hubs[zone] or ZoneDepth.grid_for(0, 1, 0, zone) != expected_hubs[zone]:
			problem = "Scene or host hub grid is wrong for %s." % zone
			break
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return problem


func test_ice_hub_connects_key_cells() -> String:
	var grid: PackedStringArray = IceDepth.hub_grid()
	var start: Vector2i = TunnelRock.cell_of(GameState.TUNNEL_START.origin)
	var keys: Array[Vector2i] = [
		start, ZoneDepth.START_CELL, ZoneDepth.UP_CELL, TunnelRock.cell_of(GameState.TUNNEL_EXIT),
		IceDepth.HATCH_CELL, IceDepth.CRATE_CELL, IceDepth.POD_CELL,
		Camp.cell(IceDepth.ZONE), IceDepth.SIGN_CELL,
	]
	for cell: Vector2i in keys:
		if grid[cell.y][cell.x] != ".":
			return "Ice hub key cell %s is blocked." % str(cell)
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
			return "Ice hub key cell %s is disconnected from the landing." % str(cell)
	return ""


func test_ice_hub_rover_footprint() -> String:
	var grid: PackedStringArray = IceDepth.hub_grid()
	for cell: Vector2i in [TunnelRock.cell_of(GameState.TUNNEL_START.origin), IceDepth.HATCH_CELL, IceDepth.CRATE_CELL,
			IceDepth.POD_CELL, IceDepth.SIGN_CELL, Camp.cell(IceDepth.ZONE)]:
		if not TunnelRock.holds_body_in(grid, Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, cell))):
			return "A rover does not fit at Ice hub cell %s." % str(cell)
	for cell: Vector2i in [Vector2i(7, 12), Vector2i(15, 14), Vector2i(17, 15)]:
		if TunnelRock.holds_body_in(grid, Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, cell))):
			return "A rover fits on an ice block at %s." % str(cell)
	return ""


func test_ice_hub_decor_on_floor() -> String:
	var grid: PackedStringArray = IceDepth.hub_grid()
	for pos: Vector3 in [Vector3(-1.5, 0.0, 20.5), Vector3(-7.5, 0.0, 19.5), Vector3(-1.5, 0.0, 14.0),
			Vector3(4.6, 0.0, 19.2), Vector3(-6.2, 0.0, 15.4)]:
		var cell: Vector2i = TunnelRock.cell_of(pos)
		if grid[cell.y][cell.x] != ".":
			return "Ice hub decor at %s sits on rock (cell %s)." % [str(pos), str(cell)]
	return ""


func test_ice_depth_one_layout_and_routing() -> String:
	var layout: Dictionary = IceDepth.layout(1, 1, 0)
	if layout["grid"] != DEPTH_ONE_GRID or ZoneDepth.grid_for(1, 1, 0, IceDepth.ZONE) != DEPTH_ONE_GRID:
		return "The Ice hall changed the pinned depth-one grid."
	var old_depth: int = ZoneDepth.local_depth
	var old_layout: Dictionary = ZoneDepth.local_layout
	var old_zone: String = ZoneDepth.local_zone
	ZoneDepth.set_local(1, layout, IceDepth.ZONE)
	var actual: PackedStringArray = TunnelRock.grid()
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return "" if actual == DEPTH_ONE_GRID else "The Ice hall replaced the scene's depth-one grid."


func test_ice_hub_loads_old_rover_parking() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	var data: Dictionary = gs.farm_to_dict()
	data["rover_zone"] = IceDepth.ZONE
	var old_floor := Transform3D(Basis.IDENTITY, TunnelRock.at_in(TunnelRock.MAP, Vector2i(5, 9)))
	var valid_floor := Transform3D(Basis.IDENTITY, IceDepth.hatch_position())
	var problem: String = ""
	for parked: Transform3D in [old_floor, valid_floor]:
		data["rover_transforms"][GameState.TUNNEL_ROVER] = parked
		problem = gs.farm_from_dict(data.duplicate(true))
		if problem != "":
			break
		var expected: Transform3D = GameState.TUNNEL_START if parked == old_floor else parked
		var expected_epoch: int = int(data.get("rover_epoch", 0)) + int(parked == old_floor)
		if gs.parked_rover_transform(GameState.TUNNEL_ROVER) != expected or gs.rover_epoch != expected_epoch:
			problem = "An Ice hub rover loaded with the wrong parking transform or epoch."
			break
	gs.free()
	return problem


func test_ice_hub_protocol() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "The Ice hall requires protocol %d." % ProtocolPin.EXPECTED
