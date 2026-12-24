class_name HubRocks
extends RefCounted
## Everything here is shared drawing geometry. A scatter pose lifts the center of the
## recipe box off the slab, so its skirt has to reach through the box's bottom.

const BURIAL := 0.08
static var _sources: Dictionary[StringName, Mesh] = {}
static var _made: Dictionary[String, ArrayMesh] = {}


static func scatter(place: String, kind: StringName, size: Vector3, model: Mesh, fit: Transform3D) -> Mesh:
	if model != null:
		return _seated(kind, model, fit, size.y)
	var key := place + "/" + String(kind)
	if _made.has(key):
		return _made[key]
	var warm := place == Shuttle.DEIMOS
	var dust: Color = MoonGround.LOOKS[StringName(place)]["ground"]
	var stone := Color("a18875") if warm else Color("686979")
	var k := MoonProps.Contour.new(dust)
	match kind:
		&"service_crate":
			_chip(k, stone, Vector3(-0.13, 1, -0.07), Vector2(0.37, 0.43), 8, 0.4)
			_chip(k, stone.lightened(0.08), Vector3(0.27, 0.48, 0.2), Vector2(0.23, 0.3), 6, 2.0)
		&"cable":
			_windrow(k)
		&"regolith_pile":
			_chip(k, Color("867d79"), Vector3(0, 1, 0), Vector2(0.5, 0.5), 10, 1.4, true)
			_chip(k, stone, Vector3(0.28, 0.63, 0.15), Vector2(0.14, 0.16), 6, 0.6)
			_chip(k, stone.darkened(0.14), Vector3(0.1, 0.38, 0.36), Vector2(0.09, 0.11), 5, 3.0)
		&"abandoned_kit":
			_chip(k, stone, Vector3(-0.24, 1, -0.08), Vector2(0.26, 0.37), 7, 2.2)
			_chip(k, stone.darkened(0.13), Vector3(0.08, 0.76, 0.21), Vector2(0.2, 0.29), 6, 4.0)
			_chip(k, stone.lightened(0.12), Vector3(0.34, 0.52, -0.16), Vector2(0.16, 0.24), 6, 0.8)
		_:
			# The leaning stone also stands in for a missing import.
			_chip(k, stone, Vector3(0, 1, 0), Vector2(0.5, 0.5), 11, 0.0)
	# Fit in meters after shaping, keeping the nominal crest and a common buried edge.
	k.fit(size + Vector3.UP * BURIAL, Vector3.DOWN * BURIAL * 0.5)
	if kind == &"pod":
		for i: int in k._matte.vertices.size():
			var p: Vector3 = k._matte.vertices[i]
			var flat := Vector2(p.x, p.z).limit_length(size.x * 0.5)
			k._matte.vertices[i] = Vector3(flat.x, p.y, flat.y)
	_made[key] = k.finish()
	return _made[key]


## The two dark bands at the foot follow the plain. Above them a windward
## shoulder rolls over into a chipped face. Neighbor stones share the same soil.
static func _chip(k: MoonProps.Contour, body: Color, peak: Vector3, half: Vector2, n: int, phase: float, dune: bool = false) -> void:
	var base := Vector3(peak.x, 0, peak.z)
	var lean := Vector3(-0.36 * half.x, 0, 0.18 * half.y)
	var cap := body.lightened(0.29)
	k.point(peak + lean, cap)
	k.row(1, true)
	for j: int in 4:
		var radius: float = [0.45, 0.76, 0.87, 1.0][j]
		var level: float = [0.9, 0.66, 0.12, 0][j]
		if dune:
			radius = [0.24, 0.56, 0.84, 1.0][j]
			level = [0.84, 0.46, 0.1, 0][j]
		var first := k._matte.indices.size()
		for i: int in n:
			var a := TAU * i / n + phase
			var dent := sin(3 * a + phase) + 0.6 * cos(5 * a + level)
			var r := radius * (1.0 + 0.075 * dent)
			var p := Vector3(cos(a) * half.x * r, peak.y * level, sin(a) * half.y * r)
			p.y *= 1.0 + 0.05 * dent
			if i == 1 and j < 2 and not dune:
				p *= Vector3(0.72, 0.81, 0.72)
			var color: Color = [body.lightened(0.14 + 0.08 * dent), body, body.darkened(0.22).lerp(k.dust, 0.65), k.dust][j]
			k.point(base + lean * level + p, color)
		k.row(n)
		if j == 1 and not dune:
			_fracture(k, first, body)


## Split just one facet off the smooth shoulder, leaving the adjacent arcs soft.
static func _fracture(k: MoonProps.Contour, first: int, body: Color) -> void:
	for i: int in [first, first + 3]:
		var a: Vector3 = k._matte.vertices[k._matte.indices[i]]
		var b: Vector3 = k._matte.vertices[k._matte.indices[i + 1]]
		var c: Vector3 = k._matte.vertices[k._matte.indices[i + 2]]
		var normal := (c - a).cross(b - a).normalized()
		for j: int in 3:
			var old: int = k._matte.indices[i + j]
			k._matte.indices[i + j] = k._matte.vertices.size()
			k.point(k._matte.vertices[old], body.darkened(0.2))
			k._matte.normals[-1] = normal


static func _windrow(k: MoonProps.Contour) -> void:
	for i: int in 11:
		var u := i * 0.2 - 1.0
		var bend := 0.48 * u * u + 0.12 * sin(4 * u)
		var rise := (1.0 - u * u) * (0.8 - 0.2 * cos(TAU * u))
		for j: int in 5:
			var v := j * 0.5 - 1.0
			var y: float = rise * ([0, 0.59, 1, 0.76, 0][j] as float)
			k.point(Vector3(u, y, bend + v * (0.24 + 0.51 * rise)), k.dust.lerp(Color("aaa29c"), y))
		k.row(5, i == 0, false)


## Retain every surface of the rounded salvage, beacon, boulder and grooved rock.
## Stretch down from the crown in recipe space, leaving the instance fit alone.
static func _seated(kind: StringName, source: Mesh, fit: Transform3D, height: float) -> ArrayMesh:
	var key := String(kind)
	if _made.has(key) and _sources.get(kind) == source:
		return _made[key]
	_sources[kind] = source
	var mesh := ArrayMesh.new()
	var scale_by := 1.0 + BURIAL / height
	var stretch := Transform3D(Basis.from_scale(Vector3(1, scale_by, 1)), Vector3.DOWN * BURIAL * 0.5)
	var local := fit.affine_inverse() * stretch * fit
	var normals := local.basis.inverse().transposed()
	for s: int in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in points.size():
			points[i] = local * points[i]
			directions[i] = (normals * directions[i]).normalized()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(s, source.surface_get_material(s))
	_made[key] = mesh
	return mesh
