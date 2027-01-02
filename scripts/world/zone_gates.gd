extends Node3D
## The four hubs share the same landing. Keep the entire foot of
## every piece on rock, even beside an empty camp or an unopened quest. Only
## the pennants pass over the road. Neither the floor nor the deal needs a mask.

const TABLE := "res://data/zone_gates.json"
const TRACKS := "res://data/track_gates.json"

var pieces: Array[Dictionary] = []
var _skin: ShaderMaterial
var _lamps: Array[OmniLight3D] = []
var _glass: Array[Vector3] = []
var _light: Dictionary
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
		if kind == &"steam_pot":
			var mist := OuterFill.steam_at(self, pose * (Vector3.UP * float(farm.steam_height_m)))
			mist.use_fixed_seed = true
			mist.seed = ZoneDepth.mix(world_seed, pieces.size())

	# The two wired tracks keep their steady glow, independent of the farm.
	_skin = StreetKit.material().duplicate() as ShaderMaterial
	_skin.set_shader_parameter("glow", StreetKit.table().numbers.glow_night)
	var joined := StreetKit.Bag.new()
	if wired:
		_wires(joined, groups, farm)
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
	if track.has("light"):
		_add_lights(groups.get(&"lamp", []), table.lamp_height_m, track.light)


func _add_lights(poses: Array, height: float, settings: Dictionary) -> void:
	_light = settings
	if _light.has("tint"):
		_skin.set_shader_parameter("glow_tint", Vector3(_light.tint[0], _light.tint[1], _light.tint[2]))
	for i: int in mini(poses.size(), int(_light.count)):
		var lamp := OmniLight3D.new()
		lamp.name = "GateLamp%d" % i
		_glass.append(poses[i] * (Vector3.UP * height))
		_lamps.append(lamp)
		add_child(lamp)
	_refresh_lights()


func _ready() -> void:
	set_process(not _lamps.is_empty())


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s > 0.0 and _day == GameClock.get_day_index():
		return
	_poll_s = RoadLamps.POLL_S
	_refresh_lights()


func _refresh_lights() -> void:
	# Guests can cross dawn without a day_started signal. Only the lamps
	# follow the clock and the day's storm. The rock never needs a new deal.
	var today := GameClock.get_day_index()
	var on := RoadLamps.glow_now()
	if today == _day and on == _lit:
		return
	_day = today
	_lit = on
	var numbers: Dictionary = StreetKit.table().numbers
	_skin.set_shader_parameter("glow", numbers.glow_night if on else numbers.glow_day)
	for i: int in _lamps.size():
		var lamp := _lamps[i]
		# The aquifer lends its landing light to the gate after dark.
		if not on and _light.get("landing", false):
			lamp.position = FloodedAquifer.LANDING_LAMP_AT
			lamp.light_color = AquiferLook.CAVERN_LIGHT_COLOR
			lamp.light_energy = AquiferLook.CAVERN_LIGHT_ENERGY
			lamp.omni_range = AquiferLook.CAVERN_LIGHT_RANGE_M
		else:
			lamp.position = _glass[i]
			lamp.light_color = Color(_light.color)
			lamp.light_energy = _light.energy if on else 0.0
			lamp.omni_range = _light.range_m
			lamp.visible = on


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
	if kind == &"lamp" and track.has("light"):
		# Recolor the glass in this copy only. The farm shares the cached model.
		var glass := Color(track.light.color)
		for i: int in bag.colors.size():
			if bag.colors[i].a == 1.0:
				bag.colors[i] = glass
	if String(kind) in track.caps:
		bag.put(StreetKit.model(track.foot, String(kind)), trim)
	return bag


static func _wires(bag: StreetKit.Bag, groups: Dictionary, farm: Dictionary) -> void:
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
