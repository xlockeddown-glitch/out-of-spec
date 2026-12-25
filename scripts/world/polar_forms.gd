extends RefCounted
## Closed rings of ice and snow. All profile sizes and colour blends are [PLACEHOLDER].

const BLUE := Color(0.23, 0.56, 0.81)


## Join each rim to the previous one, closing both ends with fans.
static func _ring(pile: CaveRocks.Pile, rim: PackedVector3Array, centre: Vector3, tint: Color,
		first: bool, last: bool) -> void:
	if first:
		pile.vertices.append(centre)
		pile.normals.append(Vector3.DOWN)
		pile.colors.append(tint)
	var start: int = pile.vertices.size()
	var n: int = rim.size()
	for i: int in n:
		var p: Vector3 = rim[i]
		pile.vertices.append(p)
		var out := Vector3(p.x - centre.x, 0.0, p.z - centre.z).normalized()
		var up: float = 1.5 if last else (0.0 if first else 0.45)
		pile.normals.append((out + Vector3.UP * up).normalized())
		pile.colors.append(tint)
		var a: int = start + i
		var b: int = start + (i + 1) % n
		if not first:
			pile.indices.append_array([a - n, b - n, a, a, b - n, b])
		if first or last:
			pile.indices.append_array([start - 1, b, a] if first else [start + n, a, b])
	if last:
		pile.vertices.append(centre)
		pile.normals.append(Vector3.UP)
		pile.colors.append(tint)


static func _crystal(pile: CaveRocks.Pile, rng: RandomNumberGenerator, base: Vector3, lean: Vector3,
		height: float, radius: float) -> Vector3:
	var turn: float = rng.randf_range(0.0, TAU)
	var shoulder: float = rng.randf_range(0.69, 0.80)
	var tip: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn) * radius * 0.26
	var widths: Array[float] = [0.83, 1.0, 0.90, 0.79, 0.18]
	var levels: Array[float] = [0.0, 0.16, shoulder, shoulder + 0.05, 0.98]
	var tones: Array[Color] = [BLUE.darkened(0.22), BLUE, PolarLook.ICE_PALE_BLUE, PolarLook.ICE_PALE_BLUE, PolarLook.ICE_WHITE]
	for row: int in levels.size():
		var t: float = levels[row]
		var centre: Vector3 = base + (lean + Vector3.UP * height) * t + tip * smoothstep(shoulder, 1.0, t)
		var rim := PackedVector3Array()
		# Paired corners cut narrow bevels between the broad faces.
		for i: int in 12:
			var angle: float = turn + TAU * floorf(i * 0.5) / 6.0 + (0.09 if i % 2 else -0.09)
			var offset := Vector3(cos(angle), 0.0, sin(angle)) * radius * widths[row]
			if row in [2, 3]:
				offset.y = sin(angle) * height * 0.037
			rim.append(centre + offset)
		_ring(pile, rim, centre + Vector3.UP * (height * 0.02 if row == 4 else 0.0), tones[row], row == 0, row == 4)
	return base + (lean + Vector3.UP * height) * (shoulder + 0.06) + Vector3.BACK * radius * 0.65


static func _mound(pile: CaveRocks.Pile, rng: RandomNumberGenerator, at: Vector3, size: Vector3) -> void:
	var edge := PackedVector3Array()
	for i: int in 16:
		var angle: float = TAU * i / 16.0
		edge.append(Vector3(cos(angle), 0.0, sin(angle)) * size * rng.randf_range(0.82, 1.0))
	for row: int in 3:
		var rim := PackedVector3Array()
		var centre: Vector3 = at + Vector3.UP * size.y * [0.0, 0.48, 0.89][row]
		for p: Vector3 in edge:
			rim.append(centre + p * [1.0, 0.87, 0.54][row])
		_ring(pile, rim, centre, PolarLook.ICE_PALE_BLUE if row == 0 else PolarLook.SNOW_WHITE, row == 0, row == 2)


static func spire(parent: Node3D, height: float, key: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var ice := CaveRocks.Pile.new(PolarLook.SNOW_WHITE)
	var snow := CaveRocks.Pile.new(PolarLook.SNOW_WHITE)
	var side: float = rng.randf_range(0.24, 0.38) * (-1.0 if key % 2 else 1.0)
	var shoulder: Vector3 = _crystal(ice, rng, Vector3(-side * 0.5, 0.0, -0.08), Vector3(side, 0.0, 0.12),
			height, rng.randf_range(0.33, 0.40))
	var count: int = rng.randi_range(2, 4)
	for i: int in count:
		# Keep the short pair either side of the main crystal in the fixed view.
		var turn: float = -0.58 + TAU * i / count + rng.randf_range(-0.24, 0.24)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		_crystal(ice, rng, out * 0.33, out * rng.randf_range(0.19, 0.28),
				height * (0.66 - 0.12 * i + rng.randf_range(-0.05, 0.05)), rng.randf_range(0.20, 0.25))
	_mound(snow, rng, Vector3.ZERO, Vector3(0.74, 0.24, 0.70))
	_mound(snow, rng, shoulder, Vector3(rng.randf_range(0.21, 0.30), 0.13, 0.17))
	var spike := TunnelLook.part(ice.broken(), Vector3.ZERO, _ice_material())
	spike.name = "Spike"
	parent.add_child(spike)
	parent.add_child(TunnelLook.part(snow.mesh(), Vector3.ZERO, VoxelRock.material()))


static func _ice_material() -> StandardMaterial3D:
	var mat := PolarLook.ice_mat(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return mat


## Four beds share a wavering cut. Each has its own chips and a rolled lip.
static func layers(size: Vector2, height: float, key: int) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var pile := CaveRocks.Pile.new(PolarLook.SNOW_WHITE)
	var tones: Array[Color] = [PolarLook.ICE_DEEP_BLUE, Color(0.78, 0.55, 0.56), PolarLook.ICE_PALE_BLUE, PolarLook.SNOW_WHITE]
	var cuts: Array[float] = [0.0, 0.36, 0.44, 0.77, 1.0]
	var phase: float = rng.randf_range(0.0, TAU)
	for bed: int in 4:
		var edge := PackedVector3Array()
		for i: int in 24:
			var a: float = TAU * i / 24.0
			var x: float = signf(cos(a)) * pow(absf(cos(a)), 0.46)
			var z: float = signf(sin(a)) * pow(absf(sin(a)), 0.46)
			var scale: float = 1.0 if i % 6 == 0 else rng.randf_range(0.89, 1.0)
			var wave: float = 0.034 * sin(a * 2.0 + phase) + 0.016 * cos(a * 5.0)
			edge.append(Vector3(x * size.x * scale * 0.5, wave * height, z * size.y * scale * 0.5))
		for row: int in 4:
			var t: float = [0.0, 0.17, 0.82, 1.0][row]
			var y: float = lerpf(cuts[bed], cuts[bed + 1], t)
			var width: float = (1.0 - bed * 0.044) * (0.92 if row in [0, 3] else 1.0)
			var rim := PackedVector3Array()
			var centre: Vector3 = Vector3.UP * height * y
			for p: Vector3 in edge:
				var ripple: float = t if bed == 0 else (1.0 - t if bed == 3 else 1.0)
				rim.append(centre + Vector3(p.x * width, p.y * ripple, p.z * width))
			_ring(pile, rim, centre, tones[bed], row == 0, row == 3)
	return TunnelLook.part(pile.broken(), Vector3.ZERO, _ice_material())


## Unit footprints, scaled along the wall or turned on the open floor.
static func patch(bank: bool) -> ArrayMesh:
	var pile := CaveRocks.Pile.new(PolarLook.FLOOR_SNOW)
	var tones: Array[Color] = [PolarLook.ICE_PALE_BLUE, PolarLook.ICE_WHITE, PolarLook.SNOW_WHITE]
	var widths: Array[float] = [1.0, 0.83, 0.52]
	if not bank:
		tones = [PolarLook.FLOOR_SNOW, PolarLook.ICE_PALE_BLUE, PolarLook.ICE_DEEP_BLUE.lerp(BLUE, 0.28)]
		widths = [1.0, 0.88, 0.68]
	var levels: Array[float] = [0.0, 0.52, 0.94]
	for row: int in 3:
		var rim := PackedVector3Array()
		var centre := Vector3.UP * levels[row]
		for i: int in 16:
			var a: float = TAU * i / 16.0
			var r: float = widths[row] * (0.83 + 0.12 * sin(a * 3.0) + 0.05 * cos(a * 7.0))
			rim.append(centre + Vector3(cos(a) * r, 0.0, sin(a) * r))
		_ring(pile, rim, centre, tones[row], row == 0, row == 2)
	var mesh := pile.mesh()
	if not bank:
		mesh.surface_set_material(0, _ice_material())
	return mesh
