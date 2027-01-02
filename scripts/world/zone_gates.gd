extends Node3D
## The four hubs share the same landing. Keep the entire foot of
## every piece on rock, even beside an empty camp or an unopened quest. Only
## the pennants pass over the road. Neither the floor nor the deal needs a mask.

const TABLE := "res://data/zone_gates.json"
const TRACKS := "res://data/track_gates.json"
const MAX_POOLS := 12  # Matches gate_pools in cute_rock.gdshader.

var pieces: Array[Dictionary] = []
var _skin: ShaderMaterial
var _rock: ShaderMaterial
var _pools := PackedVector4Array()
var _pool_color: Color
var _stain := 0.0
var _day := -1
var _lit := false
var _poll_s := 0.0


func _init(zone: String, world_seed: int) -> void:
	name = "ZoneGates"
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	var farm: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRACKS))
	var track: Dictionary = table[zone]
	var grid := ZoneDepth.grid_for(0, world_seed, 0, zone)
	var post: StringName
	var wired := false
	for row: Dictionary in farm.tracks:
		if row.zone == zone:
			post = StringName(row.post)
			wired = row.get("cable", true)
			break

	var models: Dictionary[StringName, StreetKit.Bag] = {}
	var radii: Dictionary[StringName, float] = {}
	var groups: Dictionary[StringName, Array] = {}
	var rows: Array = table.shared + table.wired if wired else table.shared
	for row: Array in rows + track.verge:
		var kind := StringName(row[0])
		if not models.has(kind):
			var foot: Array = table.foot_m.get(row[0], [0, 0])
			models[kind] = _model(kind, post, track, table.sign, Vector3(foot[0], table.foot_depth_scale, foot[1]))
			var reach := 0.0
			for v: Vector3 in models[kind].verts:
				reach = maxf(reach, Vector2(v.x, v.z).length())
			radii[kind] = reach
		var size := float(row[4])
		var at := Vector3(row[1], row[5], row[2])
		var radius: float = radii[kind] * size
		# Another half cell beyond the floor edge leaves a full cell on
		# either side of even the outermost trail centerline.
		if not _on_rock(grid, at, radius + TunnelRock.CELL_M * 0.5):
			continue
		var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(row[3])).scaled(Vector3.ONE * size), at)
		pieces.append({"kind": kind, "pose": pose, "radius": radius})
		groups.get_or_add(kind, []).append(pose)
		if kind in [&"lamp", &"post"]:
			var spill := minf(track.light.radius_m * size, radius + TunnelRock.CELL_M * 0.5)
			_pools.append(Vector4(at.x, at.y, at.z, spill))
		if kind == &"steam_pot":
			var mist := OuterFill.steam_at(self, pose * (Vector3.UP * float(farm.steam_height_m)))
			mist.use_fixed_seed = true
			mist.seed = ZoneDepth.mix(world_seed, pieces.size())

	_skin = StreetKit.material().duplicate() as ShaderMaterial
	var tint: Array = track.light.tint
	_skin.set_shader_parameter("glow_tint", Vector3(tint[0], tint[1], tint[2]))
	_pool_color = Color(Color(track.light.pool), track.light.power)
	_stain = track.light.get("stain", 0.0)
	var joined := StreetKit.Bag.new()
	if wired:
		_wires(joined, groups, farm, grid, table.wire_pool_m)
	for kind: StringName in groups:
		var poses: Array = groups[kind]
		if poses.size() > 2:
			_batch(kind, models[kind], poses)
		else:
			for pose: Transform3D in poses:
				joined.put(models[kind], pose)
	if not joined.verts.is_empty():
		var drawing := MeshInstance3D.new()
		drawing.name = "Gate"
		drawing.mesh = joined.mesh()
		drawing.material_override = _skin
		add_child(drawing)
	_refresh_lights()


func _ready() -> void:
	_refresh_lights()


func _exit_tree() -> void:
	if _rock != null:
		_rock.set_shader_parameter("gate_count", 0)
		_rock = null


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0 and _day == GameClock.get_day_index():
		return
	_poll_s = RoadLamps.POLL_S
	_refresh_lights()


func _refresh_lights() -> void:
	# Guests can cross dawn without a day_started signal. Also pick up a
	# replacement Blocks mesh if the hub rebuilt its rock during the night.
	var today := GameClock.get_day_index()
	var on := RoadLamps.glow_now()
	var rock: ShaderMaterial
	if is_inside_tree():
		var blocks := get_node_or_null("../../Rock/Blocks") as MultiMeshInstance3D
		if blocks != null:
			rock = (blocks.multimesh.mesh as PrimitiveMesh).material as ShaderMaterial
	if today == _day and on == _lit and rock == _rock:
		return
	if rock != _rock:
		_rock = rock
		if _rock != null:
			var packed := _pools.duplicate()
			packed.resize(MAX_POOLS)
			_rock.set_shader_parameter("gate_pools", packed)
			_rock.set_shader_parameter("gate_color", _pool_color)
			_rock.set_shader_parameter("gate_stain", _stain)
	_day = today
	_lit = on
	_skin.set_shader_parameter("glow", StreetKit.table().numbers.glow_night if on else 0.0)
	if _rock != null:
		_rock.set_shader_parameter("gate_count", mini(MAX_POOLS, _pools.size()) if on else 0)


## The center alone misses the ends of a rail and the pipe's off-center fittings.
static func _on_rock(grid: PackedStringArray, at: Vector3, radius: float) -> bool:
	var cell := ZoneTrails.cell_at(grid, at)
	var reach := ceili(radius / TunnelRock.CELL_M)
	for y: int in range(cell.y - reach, cell.y + reach + 1):
		for x: int in range(cell.x - reach, cell.x + reach + 1):
			var near_cell := Vector2i(x, y)
			# Water in the aquifer is neither drivable nor a rock shoulder.
			if ZoneScatter._tile(grid, near_cell) == "#":
				continue
			var offset := TunnelRock.at_in(grid, near_cell) - at
			var gap := (Vector2(offset.x, offset.z).abs() - Vector2.ONE * TunnelRock.CELL_M * 0.5).max(Vector2.ZERO)
			if gap.length() < radius:
				return false
	return true


static func _model(kind: StringName, post: StringName, track: Dictionary, board: Dictionary, foot: Vector3) -> StreetKit.Bag:
	var bag := StreetKit.Bag.new()
	if foot.x > 0.0:
		bag.put(StreetKit.model(track.foot), Transform3D(Basis.from_scale(foot), Vector3.ZERO))
		# Bag.put rotates normals. The long, narrow bases also need inverse scaling.
		for i: int in bag.norms.size():
			bag.norms[i] = (bag.norms[i] / foot).normalized()
	var trim := Transform3D.IDENTITY
	if kind == StreetKit.SIGN:
		bag.put(StreetKit.sign_board(board.picture, board.words), Transform3D.IDENTITY)
		trim.basis = Basis.from_scale(Vector3.ONE * StreetKit.SIGN_SCALE)
	else:
		bag.put(StreetKit.model(post if kind == &"post" else kind), Transform3D.IDENTITY)
	if kind == &"lamp" and track.light.has("color"):
		# Recolor the glass in this copy only. The farm shares the cached model.
		var glass := Color(track.light.color)
		for i: int in bag.colors.size():
			if bag.colors[i].a == 1.0:
				bag.colors[i] = glass
	if String(kind) in track.caps:
		bag.put(StreetKit.model(track.foot, String(kind)), trim)
	if String(kind) == track.light.trim:
		_verge_trim(bag, kind, Color(Color(track.light.trim_color), track.light.trim_glow))
	return bag


## Model in the local frame of the kit piece. Include it in the rock check
## and in the same batch. The cached models on the farm stay untouched.
static func _verge_trim(bag: StreetKit.Bag, kind: StringName, color: Color) -> void:
	var kit := RoundKit.new()
	kit.shares = true
	match kind:
		&"frost_pipe":
			# A fan of worn hexagonal tips in the snow below the valve.
			for i: int in 3:
				var h: float = [0.29, 0.39, 0.23][i]
				var r := h * 0.27
				kit.lathe([Vector2(r, 0), Vector2(r, h * 0.72), Vector2(r * 0.8, h * 0.85),
						Vector2(r * 0.29, h), Vector2(0, h)], [color],
						Vector3(-0.27 + i * 0.13, 0.02, 0.28), Vector3(9, 0, (1 - i) * 21), 6)
		&"cinders":
			# A branching seam between the basalt toes, tapering into ash.
			kit.tube([Vector3(-0.1, 0.09, 0.18), Vector3(-0.06, 0.095, 0.35),
					Vector3(0.12, 0.08, 0.39), Vector3(0.23, 0.035, 0.57)], 0.052, color, 7, 0.12)
			kit.tube([Vector3(0.12, 0.08, 0.39), Vector3(0.23, 0.09, 0.28),
					Vector3(0.39, 0.04, 0.33)], 0.036, color, 6, 0.2)
		&"rope_rail":
			# Three amber beads threaded on the lower, sagging cord.
			for i: int in range(-1, 2):
				var t := i * 0.28
				kit.ball(Vector3.ONE * (0.22 if i == 0 else 0.15), color,
						Vector3(0.87 * t, 0.37 + 0.14 * t * t, 0.046 * sin(PI * t)), Vector3.ZERO, 10)
		&"water_pipe":
			# Drops collected at the foot of the copper elbow.
			kit.ball(Vector3(0.18, 0.26, 0.17), color, Vector3(0.43, 0.12, 0.23))
			kit.ball(Vector3(0.15, 0.14, 0.14), color, Vector3(0.29, 0.054, 0.31))
			kit.ball(Vector3(0.1, 0.1, 0.1), color, Vector3(0.14, 0.033, 0.29))
	bag.add(kit._points[RoundKit.MATTE], kit._normals[RoundKit.MATTE], kit._corners[RoundKit.MATTE], color)


func _wires(bag: StreetKit.Bag, groups: Dictionary, farm: Dictionary, grid: PackedStringArray, radius: float) -> void:
	var posts: Array = groups.get(&"post", [])
	if posts.size() == 2:
		var spool := Vector3.UP * float(farm.spool_m)
		var a: Vector3 = posts[0] * spool
		var b: Vector3 = posts[1] * spool
		bag.put(StreetKit.cable(a, b, farm.sag_m, farm.cable_radius_m), Transform3D.IDENTITY)
		bag.put(StreetKit.pennants(a, b, farm.sag_m), Transform3D.IDENTITY)
	var poles: Array = groups.get(StreetKit.POLE, [])
	var wire: Dictionary = StreetKit.table().numbers
	for i: int in range(1, poles.size()):
		for cap: Vector3 in StreetKit.CAPS:
			var a: Vector3 = poles[i - 1] * cap
			var b: Vector3 = poles[i] * cap
			var sag := minf(a.distance_to(b) * float(wire.sag), wire.sag_most_m)
			bag.put(StreetKit.cable(a, b, sag, wire.cable_radius_m), Transform3D.IDENTITY)
			if cap == StreetKit.CAPS[1]:
				bag.put(StreetKit.lanterns(a, b, sag), Transform3D.IDENTITY)
				# Directly below each paper lantern, at the height of the ledge.
				var count := int(a.distance_to(b) / float(wire.lantern_gap_m))
				for k: int in count:
					var base := a.lerp(b, (k + 0.5) / count) - cap
					if _on_rock(grid, base, radius):
						_pools.append(Vector4(base.x, base.y, base.z, radius))


func _batch(kind: StringName, model: StreetKit.Bag, poses: Array) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = model.mesh()
	multi.instance_count = poses.size()
	for i: int in poses.size():
		multi.set_instance_transform(i, poses[i])
	var drawing := MultiMeshInstance3D.new()
	drawing.name = kind
	drawing.multimesh = multi
	drawing.material_override = _skin
	drawing.set_meta(ZoneTrail.PLACED_META, poses)
	add_child(drawing)
