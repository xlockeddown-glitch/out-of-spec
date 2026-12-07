extends "res://tests/coop_net.gd"
## Layout density rule 6: peers rebuild placements locally, and farm edits only hide them.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const SEEDS: Array[int] = [0, -7, 4_294_967_299]
const DAYS: Array[int] = [1, 3]


func test_big_scatter_seed_parity() -> String:
	var seen: Array[PackedByteArray] = []
	for world_seed: int in SEEDS:
		SurfaceScatter.reset()
		var host: PackedByteArray = var_to_bytes(BigScatter.props(world_seed))
		SurfaceScatter.reset()
		var guest: Array[Dictionary] = BigScatter.props(world_seed)
		if guest.is_empty() or var_to_bytes(guest) != host:
			return "BigScatter is empty or differs between peers for seed %d" % world_seed
		if host in seen:
			return "BigScatter repeated its placements for a different seed (%d)" % world_seed
		seen.append(host)
	SurfaceScatter.reset()
	return ""


func test_big_scatter_cell_index_parity() -> String:
	SurfaceScatter.reset()
	var host := BigScatter.new()
	host.build(SEEDS[0])
	SurfaceScatter.reset()
	var guest := BigScatter.new()
	guest.build(SEEDS[0])
	var problem: String = ""
	var occupied: Array[Vector2i] = host._props_at.keys()
	if occupied.is_empty() or host.get_child_count() != guest.get_child_count():
		problem = "Built BigScatter peers are empty or have different counts"
	elif var_to_bytes(host._props_at) != var_to_bytes(guest._props_at):
		problem = "Built BigScatter peers have different cell indexes"
	else:
		var stride: int = maxi(1, occupied.size() >> 5)
		for i: int in range(0, occupied.size(), stride):
			var cell: Vector2i = occupied[i]
			if host.big_props_at(cell) != guest.big_props_at(cell):
				problem = "BigScatter peers index different props at %s" % cell
				break
		var clear := Vector2i.ZERO
		if problem.is_empty() and (not host.big_props_at(clear).is_empty() or not guest.big_props_at(clear).is_empty()):
			problem = "Expected the farm origin to have no big props"
	host.free()
	guest.free()
	SurfaceScatter.reset()
	return problem


func test_zone_scatter_parity_after_join() -> String:
	for day: int in DAYS:
		var problem: String = _compare_joined_zones(day)
		if not problem.is_empty():
			return problem
	return ""


func _compare_joined_zones(day: int) -> String:
	var saved_clock: Array = [GameClock.elapsed_days, GameClock.seconds_per_day, GameClock.paused]
	var saved_open: bool = SaveGame.farm_open
	var saved_guest: bool = FarmCommands.guest
	var saved_beds: Array[String] = CoopBeds.in_bed.duplicate()
	var host: Node = _host()
	var host_sync: Node = SyncScript.new()
	host_sync.start(host, host.commands.state)
	host.commands.state.set_world_seed(SEEDS.back())
	var host_seed: int = host.commands.state.world_seed
	GameClock.elapsed_days = float(day - 1)
	var host_day: int = GameClock.get_day_index()
	ZoneScatter.reset()
	var expected: Dictionary = {}
	var count: int = 0
	for zone: String in ZoneScatter.ZONES:
		for depth: int in range(ZoneDepth.max_depth_of(zone) + 1):
			var snapshot: Array = _zone_snapshot(zone, depth, host_seed, host_day)
			expected[[zone, depth]] = snapshot
			count += snapshot[0].size()

	# These sessions share a process. Give the guest a different clock after
	# the host's player_joined handler has captured the farm and clock packet.
	host.player_joined.connect(func(_player_id: String) -> void: GameClock.elapsed_days = 20.0)
	FarmCommands.guest = true
	var guest: Node = _session()
	guest.commands.state.set_world_seed(123)
	var guest_sync: Node = SyncScript.new()
	guest_sync.start(guest, guest.commands.state)
	guest.join(LOCAL, host.port())
	var problem: String = "The guest did not receive the host's farm on day %d" % day
	if _until(guest_sync.has_farm):
		if guest.commands.state.world_seed != host_seed or GameClock.get_day_index() != day:
			problem = "The join snapshot did not restore the host seed and day %d" % day
		elif count == 0:
			problem = "ZoneScatter generated no props on day %d" % day
		else:
			problem = _compare_guest_zones(expected, guest.commands.state.world_seed, GameClock.get_day_index())
	host_sync.free()
	guest_sync.free()
	_finish(problem)
	GameClock.elapsed_days = saved_clock[0]
	GameClock.seconds_per_day = saved_clock[1]
	GameClock.paused = saved_clock[2]
	SaveGame.farm_open = saved_open
	FarmCommands.guest = saved_guest
	CoopBeds.in_bed.assign(saved_beds)
	ZoneScatter.reset()
	return problem


func _compare_guest_zones(expected: Dictionary, world_seed: int, day: int) -> String:
	ZoneScatter.reset()
	var zones: Array[String] = ZoneScatter.ZONES.duplicate()
	zones.reverse()
	for zone: String in zones:
		for depth: int in range(ZoneDepth.max_depth_of(zone), -1, -1):
			var host: Array = expected[[zone, depth]]
			var guest: Array = _zone_snapshot(zone, depth, world_seed, day)
			if var_to_bytes(guest[0]) != var_to_bytes(host[0]):
				return "ZoneScatter props differ at %s depth %d on day %d" % [zone, depth, day]
			if var_to_bytes(guest[1]) != var_to_bytes(host[1]):
				return "ZoneScatter keep-clear differs at %s depth %d on day %d" % [zone, depth, day]
	return ""


func _zone_snapshot(zone: String, depth: int, world_seed: int, day: int) -> Array:
	var layout: Dictionary = {}
	var scatter_day: int = 0
	if depth > 0:
		layout = ZoneScatter._plain_layout(zone, depth, world_seed, day)
		scatter_day = day
	return [
		ZoneScatter.zone_props(zone, depth, world_seed, scatter_day, layout),
		ZoneScatter.zone_keep_clear(zone, depth, layout, world_seed, scatter_day),
	]


func test_landmark_dressing_parity() -> String:
	# These dressings currently build from fixed landmarks and natural terrain.
	for script: GDScript in [FarmYard, FrostDressing, BasaltDressing, LabQuarterDressing, LandingDressing, RelayArchLandmarks]:
		var host: Array = _build_dressing_snapshot(script)
		var guest: Array = _build_dressing_snapshot(script)
		if host[1].is_empty() or var_to_bytes(host) != var_to_bytes(guest):
			return "Empty or different landmark placements for %s" % script.resource_path
	return ""


func _build_dressing_snapshot(script: GDScript) -> Array:
	FrostDressing.reset()
	BasaltDressing.reset()
	LandingDressing.reset()
	var root: Node3D = script.new()
	var dug: Dictionary[Vector2i, int] = {}
	root.call(&"build", dug)
	var landmarks := root as LandmarkDressing
	if landmarks == null:
		landmarks = root.get_node("Landmarks") as LandmarkDressing
	var pieces: Array = _landmark_pieces(landmarks)
	var surroundings: Array = []
	if root != landmarks:
		for piece: Node3D in root.get_children():
			if piece != landmarks:
				surroundings.append([piece.name, piece.transform])
	var snapshot: Array = [script.landmark_footprints(), pieces, surroundings]
	root.free()
	return snapshot


func _landmark_pieces(dressing: LandmarkDressing) -> Array:
	var out: Array = []
	for piece: Node3D in dressing.get_children():
		var hint := piece.get_node_or_null("HoverHint") as Clickable
		out.append([piece.name, piece.transform, dressing._feet[piece], hint.hint if hint != null else ""])
	return out


func test_landmark_edits_only_hide_placements() -> String:
	var dressing := FarmYard.new()
	dressing.build({})
	var before: PackedByteArray = var_to_bytes(_landmark_pieces(dressing))
	var pieces: Array[Node] = dressing.get_children()
	var target := pieces[0] as Node3D
	var edit: Dictionary[Vector2i, int] = {Terrain.cell_at(dressing._feet[target].get_center()): 1}
	dressing.settle(edit)
	var dug_hidden: bool = not target.visible
	dug_hidden = dug_hidden and dressing.get_children() == pieces and var_to_bytes(_landmark_pieces(dressing)) == before
	dressing.cover(edit)
	dressing.settle({})
	var stone_hidden: bool = not target.visible
	var same_while_hidden: bool = dressing.get_children() == pieces and var_to_bytes(_landmark_pieces(dressing)) == before
	dressing.cover({})
	var restored: bool = target.visible and dressing.get_children() == pieces and var_to_bytes(_landmark_pieces(dressing)) == before
	dressing.free()
	if not dug_hidden or not stone_hidden or not same_while_hidden or not restored:
		return "Digging and stone must hide and restore the original landmark placements in order"
	return ""


func test_big_scatter_edits_only_hide_placements() -> String:
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	GameState.dug = {}
	GameState.stone_pieces = {}
	var scatter := BigScatter.new()
	scatter.build(SEEDS[0])
	var problem: String = _check_big_scatter_edits(scatter)
	scatter.free()
	SurfaceScatter.reset()
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	return problem


func _check_big_scatter_edits(scatter: BigScatter) -> String:
	var bodies: Array[Node] = scatter.get_children()
	if bodies.is_empty() or scatter._props_at.is_empty():
		return "Expected big props to exercise digging and stone"
	var cells: PackedByteArray = var_to_bytes(scatter._props_at)
	var cell: Vector2i = scatter._props_at.keys()[0]
	var index: int = scatter.big_props_at(cell)[0]
	var body := bodies[index] as StaticBody3D
	var shape: CollisionShape3D = scatter._shapes[index]
	var poses: PackedByteArray = var_to_bytes(_big_poses(scatter))
	GameState.dug = {cell: 1}
	scatter.refresh()
	var dug_hidden: bool = scatter.is_hidden(index) and not body.visible and shape.disabled
	dug_hidden = dug_hidden and scatter.get_children() == bodies and var_to_bytes(scatter._props_at) == cells and var_to_bytes(_big_poses(scatter)) == poses
	GameState.stone_pieces = {cell: 0}
	GameState.dug = {}
	scatter.refresh()
	var stone_hidden: bool = scatter.is_hidden(index) and not body.visible and shape.disabled
	var same_while_hidden: bool = scatter.get_children() == bodies and var_to_bytes(scatter._props_at) == cells and var_to_bytes(_big_poses(scatter)) == poses
	GameState.stone_pieces = {}
	scatter.refresh()
	var restored: bool = not scatter.is_hidden(index) and body.visible and not shape.disabled
	if not dug_hidden or not stone_hidden or not same_while_hidden or not restored:
		return "Digging and stone must hide and restore the original big props in order"
	if scatter.get_children() != bodies or var_to_bytes(scatter._props_at) != cells or var_to_bytes(_big_poses(scatter)) != poses:
		return "Clearing edits changed the big prop placements or their cell index"
	return ""


func _big_poses(scatter: BigScatter) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	for body: Node3D in scatter.get_children():
		poses.append(body.transform)
	return poses
