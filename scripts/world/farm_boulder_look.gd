class_name FarmBoulderLook
extends RefCounted
## The farm's four boulders as rounded, layered rock: worn ledges with dark seams between them, a few
## chips off the shoulders and a bank of dust round the foot. Only drawn: each one fills the solid it
## always had, and the big scatter's rocks keep their own models. Looks are [PLACEHOLDER].

## How far a rock may be drawn past the sides and the top of its solid.
const MARGIN_M: float = 0.02
## The foot runs on this far under the ground at the rock's middle, for the low side of a slope.
const BURIED_M: float = 0.6
const AROUND: int = 24
const DUST := Color("#C98B62")
const SEAM := Color("#7E4A4C")
const PALE := Color("#FFC08B")

## The color each rock had before, and its humps: middle x, z, half width x, z, height, lean x, z, tilt
## of the layers x, z. All are shares, stretched to fill the solid at the end.
const LOOKS: Dictionary[StringName, Dictionary] = {
	&"RockA": {"tint": Color("#DC886C"), "humps": [
		[-0.30, -0.12, 0.70, 0.88, 1.0, 0.05, -0.05, 0.05, -0.03],
		[0.48, 0.26, 0.54, 0.70, 0.60, 0.05, 0.03, -0.09, 0.05]]},
	&"RockB": {"tint": Color("#E8A078"), "humps": [
		[0.0, -0.10, 0.94, 0.86, 1.0, -0.10, -0.06, 0.09, 0.04],
		[0.36, 0.66, 0.50, 0.36, 0.34, 0.02, 0.02, -0.05, 0.05]]},
	&"RockC": {"tint": Color("#BC7978"), "humps": [
		[0.10, -0.06, 0.84, 0.88, 1.0, 0.04, 0.05, -0.05, 0.07],
		[-0.52, 0.50, 0.46, 0.46, 0.46, -0.03, 0.02, 0.08, -0.03]]},
	&"RockD": {"tint": Color("#E49A81"), "humps": [
		[-0.32, 0.02, 0.62, 0.80, 1.0, -0.04, 0.03, 0.06, 0.03],
		[0.44, -0.10, 0.54, 0.74, 0.66, 0.05, -0.02, -0.08, 0.05]]},
}
## Height, width, how much dust covers it and which layer it is in, from the buried foot to the crown.
## A layer below 0 is a seam.
const ROWS: Array[Vector4] = [
	Vector4(-0.20, 1.08, 1.0, 0), Vector4(0.0, 1.08, 1.0, 0), Vector4(0.035, 1.02, 0.9, 0), Vector4(0.07, 0.97, 0.45, 0),
	Vector4(0.14, 0.99, 0.12, 0), Vector4(0.27, 0.98, 0.0, 0), Vector4(0.305, 0.91, 0.0, -1), Vector4(0.34, 0.96, 0.0, 1),
	Vector4(0.45, 0.99, 0.0, 1), Vector4(0.56, 0.98, 0.0, 1), Vector4(0.595, 0.90, 0.0, -1), Vector4(0.63, 0.92, 0.0, 2),
	Vector4(0.74, 0.93, 0.0, 2), Vector4(0.86, 0.90, 0.0, 2), Vector4(0.93, 0.83, 0.0, 3), Vector4(0.975, 0.70, 0.0, 3),
	Vector4(1.0, 0.42, 0.0, 3),
]

static var _meshes: Dictionary[StringName, ArrayMesh] = {}


## Puts the rock's look in `slot`, over the shared boulder model, which stays there unseen. A rock with a
## plain model node, not a slot, keeps it.
static func dress(id: StringName, slot: ModelSlot, solid: CollisionShape3D) -> void:
	if slot == null or not CuteLook.enabled() or not LOOKS.has(id) or not slot.has_model() or slot.has_node("Layers"):
		return
	for part: Node in slot.get_children():
		if part is Node3D:
			(part as Node3D).visible = false
	var drawing := MeshInstance3D.new()
	drawing.name = "Layers"
	drawing.mesh = mesh_of(id, (solid.shape as BoxShape3D).size)
	slot.add_child(drawing)


## The rock's mesh, its foot at the origin.
static func mesh_of(id: StringName, size: Vector3) -> ArrayMesh:
	if not _meshes.has(id):
		_meshes[id] = _build(id, size)
	return _meshes[id]


static func _build(id: StringName, size: Vector3) -> ArrayMesh:
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var humps: Array = LOOKS[id]["humps"]
	for i: int in humps.size():
		_hump(points, tints, tool, humps[i], LOOKS[id]["tint"], hash(String(id)) % 97 + i * 13, size)
	# Stretched to the solid. The buried part keeps its depth.
	var low := Vector3(INF, 0.0, INF)
	var high := Vector3(-INF, -INF, -INF)
	for p: Vector3 in points:
		low = Vector3(minf(low.x, p.x), 0.0, minf(low.z, p.z))
		high = high.max(p)
	var by: Vector3 = size / (high - low)
	var middle: Vector3 = (low + high) * 0.5
	for i: int in points.size():
		var p: Vector3 = points[i]
		tool.set_color(tints[i])
		tool.add_vertex(Vector3((p.x - middle.x) * by.x, p.y * by.y if p.y > 0.0 else -BURIED_M if p.y < -0.1 else p.y, (p.z - middle.z) * by.z))
	tool.generate_normals()
	tool.set_material(VoxelRock.material())
	return tool.commit()


## One hump: rings of a rounded, uneven outline, from the foot up.
static func _hump(points: PackedVector3Array, tints: PackedColorArray, tool: SurfaceTool, hump: Array, body: Color, key: int, size: Vector3) -> void:
	var first: int = points.size()
	var half := Vector2(hump[2] * size.x, hump[3] * size.z) * 0.5
	var at := Vector2(hump[0] * size.x, hump[1] * size.z) * 0.5
	var lean := Vector2(hump[5] * size.x, hump[6] * size.z)
	var tilt := Vector2(hump[7], hump[8]) * size.y * 0.5
	var high: float = float(hump[4]) * size.y
	# Broad worn faces, as shares of the half width.
	var faces := PackedVector2Array()
	for face: int in 6:
		faces.append(Vector2.from_angle(TAU * (face + 0.55 * _pick(key, face)) / 6.0) / (0.86 + 0.14 * _pick(key, face + 10)))
	var outline := PackedVector2Array()
	for i: int in AROUND:
		var way := Vector2.from_angle(TAU * i / AROUND)
		var sum: float = 0.0
		for face: Vector2 in faces:
			sum += pow(maxf(way.dot(face), 0.0), 9.0)
		outline.append(way / pow(sum, 1.0 / 9.0))
	# Three chips off the shoulders. Their planes lean outward and up.
	var chips: Array[Plane] = []
	for i: int in 3:
		var turn: float = TAU * (_pick(key, 20 + i) * 0.2 + i / 3.0) + 0.5
		var out := Vector3(cos(turn), 0.55 + 0.35 * _pick(key, 24 + i), sin(turn)).normalized()
		chips.append(Plane(out, 1.02 + 0.07 * _pick(key, 28 + i)))
	var layers: Array[Color] = [body.darkened(0.10), body, body.lerp(PALE, 0.22), body.lerp(PALE, 0.10)]
	for row: Vector4 in ROWS:
		for i: int in AROUND:
			var turn: float = TAU * i / AROUND
			var share: Vector2 = outline[i] * row.y
			var up: float = row.x
			if up > 0.1:
				# The layers run a little uneven round the rock, and each one is worn its own way.
				up += 0.016 * sin(turn * 2.0 + key + row.w) * minf(1.0, (1.03 - up) * 8.0)
				share *= 1.0 + 0.022 * sin(turn * 3.0 + key + row.w * 2.4)
			var tint: Color = SEAM.lerp(body, 0.25) if row.w < 0.0 else layers[int(row.w)]
			if up > 0.35:
				var p := Vector3(share.x, up, share.y)
				for chip: Plane in chips:
					var over: float = chip.distance_to(p)
					if over > 0.0:
						p -= chip.normal * over * 0.8
						tint = tint.lerp(body.lerp(PALE, 0.5), minf(over * 9.0, 0.8))
				share = Vector2(p.x, p.z)
				up = p.y
			tint = tint.lerp(DUST, row.z)
			var flat: Vector2 = at + share * half + lean * maxf(up, 0.0)
			points.append(Vector3(flat.x, up * high + (tilt.dot(share) * clampf(up * 3.0, 0.0, 1.0) if up > 0.1 else 0.0), flat.y))
			tints.append(tint)
	var top := Vector3.ZERO
	var last: int = points.size() - AROUND
	for i: int in AROUND:
		top += points[last + i] / AROUND
	points.append(top + Vector3.UP * 0.02 * high)
	tints.append(layers[3])
	for ring: int in ROWS.size():
		for i: int in AROUND:
			var a: int = first + ring * AROUND + i
			var b: int = first + ring * AROUND + (i + 1) % AROUND
			for index: int in ([a, b, points.size() - 1] if ring == ROWS.size() - 1 else [a, b, a + AROUND, b, b + AROUND, a + AROUND]):
				tool.add_index(index)


## 0 to 1, the same for the same numbers.
static func _pick(key: int, channel: int) -> float:
	return float(OlympusLook.hash_int(key, channel, 630) % 1000) / 999.0
