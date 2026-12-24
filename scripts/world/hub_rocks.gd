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
	var soil := (BURIAL + 0.055) / (size.y + BURIAL)
	match kind:
		&"service_crate":
			_chip(k, stone, Vector3(-0.08, 1, -0.04), Vector2(0.42, 0.46), 9, 0.4, soil)
			_chip(k, stone.lightened(0.08), Vector3(0.3, 0.52, 0.24), Vector2(0.22, 0.26), 6, 2.0, soil)
		&"cable":
			_windrow(k)
		&"regolith_pile":
			_chip(k, Color("756b66"), Vector3(0, 1, 0), Vector2(0.5, 0.5), 11, 1.4, soil, true)
			_chip(k, stone, Vector3(0.24, 0.72, 0.17), Vector2(0.13, 0.15), 6, 0.6, soil)
			_chip(k, stone.darkened(0.14), Vector3(0.02, 0.5, 0.36), Vector2(0.09, 0.11), 5, 3.0, soil)
		&"abandoned_kit":
			_chip(k, stone, Vector3(-0.2, 1, -0.08), Vector2(0.3, 0.42), 8, 2.2, soil)
			_chip(k, stone.darkened(0.13), Vector3(0.14, 0.74, 0.24), Vector2(0.21, 0.29), 6, 4.0, soil)
			_chip(k, stone.lightened(0.12), Vector3(0.37, 0.62, -0.14), Vector2(0.15, 0.24), 6, 0.8, soil)
		_:
			# The leaning stone also stands in for a missing import.
			_chip(k, stone, Vector3(0, 1, 0), Vector2(0.5, 0.5), 11, 0.0, soil)
	# Fit in meters after shaping, keeping the nominal crest and a common buried edge.
	k.fit(size + Vector3.UP * BURIAL, Vector3.DOWN * BURIAL * 0.5)
	if kind == &"pod":
		for i: int in k._matte.vertices.size():
			var p: Vector3 = k._matte.vertices[i]
			var flat := Vector2(p.x, p.z).limit_length(size.x * 0.5)
			k._matte.vertices[i] = Vector3(flat.x, p.y, flat.y)
	_made[key] = k.finish()
	return _made[key]


## A broad worn shoulder under a low crown, chipped on one side. `soil` is where the
## stone meets the plain, as a share of the whole height: dust banks up over it, so
## the skirt below never shows a cut edge. Neighbor stones share the same soil.
static func _chip(k: MoonProps.Contour, body: Color, peak: Vector3, half: Vector2, n: int, phase: float, soil: float, dune: bool = false) -> void:
	var base := Vector3(peak.x, 0, peak.z)
	# The crown leans away from the chip and slopes down to it, so no stone stands like a peg.
	var chip := TAU / n + phase
	var lean := Vector3(cos(chip) * half.x, 0, sin(chip) * half.y) * (-0.42 if dune else -0.24)
	var cap := body.lightened(0.1 if dune else 0.24)
	k.point(peak + lean, cap)
	k.row(1, true)
	for j: int in 4:
		var radius: float = [0.54, 0.86, 0.85, 1.0][j]
		var level: float = [0.96, 0.6, 0.0, 0.0][j]
		if dune:
			# A long back and a round crest. No point at the top, or it reads as a cone.
			radius = [0.24, 0.55, 0.84, 1.0][j]
			level = [0.92, 0.5, 0.1, 0.0][j]
		var first := k._matte.indices.size()
		for i: int in n:
			var a := TAU * i / n + phase
			var dent := sin(3 * a + phase) + 0.6 * cos(5 * a + level)
			var r := radius * (1.0 + (0.05 if dune else 0.085) * dent)
			var p := Vector3(cos(a) * half.x * r, 0, sin(a) * half.y * r)
			var top := lerpf(soil, peak.y, level * (1.0 + 0.05 * dent))
			if j < 2 and not dune:
				top = lerpf(top, soil, 0.13 * (1.0 + cos(a - chip)))
				if i == 1:
					p *= 0.82
			p.y = 0.0 if j == 3 else top
			var color: Color = [body.lightened(0.05 if dune else 0.13 + 0.08 * dent), body, body.lerp(k.dust, 0.85), k.dust][j]
			k.point(base + lean * level + p, color)
		k.row(n)
		if j == 1 and not dune:
			_fracture(k, first, body)
	# Light the bank like the plain it runs into, or the foot reads as a cut edge.
	for i: int in 2 * n:
		k._matte.normals[-1 - i] = k._matte.normals[-1 - i].normalized() + Vector3.UP * (3.0 if i < n else 0.8)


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
			k.point(Vector3(u, y, bend + v * (0.24 + 0.51 * rise)), k.dust.lerp(Color("8d857f"), y))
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
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _lods(source, s))
		mesh.surface_set_material(s, source.surface_get_material(s))
	_made[key] = mesh
	return mesh


## The lighter far versions the importer made, which a mesh built from arrays would lose:
## at play zoom the hubs would draw every salvage piece at full detail.
static func _lods(source: Mesh, surface: int) -> Dictionary:
	var out := {}
	var data := RenderingServer.mesh_get_surface(source.get_rid(), surface)
	var wide: bool = int(data.get("vertex_count", 0)) > 65535
	for lod: Dictionary in data.get("lods", []):
		var bytes: PackedByteArray = lod.index_data
		var indices := PackedInt32Array()
		if wide:
			indices = bytes.to_int32_array()
		else:
			indices.resize(bytes.size() / 2)
			for i: int in indices.size():
				indices[i] = bytes.decode_u16(i * 2)
		out[float(lod.edge_length)] = indices
	return out


## The survey reads each fitting in its original frame. Fit the vertices, never
## change the pivot, the axes of the node or its neighbors' clearance.
static func fitting(piece: MeshInstance3D, style: String) -> void:
	var size := piece.mesh.get_aabb().size
	var key := style + str(size)
	if not _made.has(key):
		var k := MoonProps.Contour.new(MoonLook.STEEL)
		match style:
			"sheath", "strap", "roll":
				# Rotate the turned ends onto the long axis before flattening the tube.
				var rot := Vector3(90, 0, 0) if style == "roll" else Vector3(0, 0, -90)
				var bevel := 0.18 if style == "strap" else 0.018
				k.lathe(Vector3.ZERO, [Vector2(0, -1), Vector2(0.75, -1), Vector2(1, bevel - 1),
						Vector2(1, 1 - bevel), Vector2(0.75, 1), Vector2(0, 1)], Color.WHITE, [], 8, 0, 0, rot)
			"molt", "leg":
				_curl(k, style == "leg")
			"vent":
				k.lathe(Vector3.ZERO, [Vector2(0.91, 0), Vector2(1, 0.05), Vector2(1, 0.15),
						Vector2(0.91, 0.18), Vector2(0.9, 0.83), Vector2(1, 0.86),
						Vector2(0.98, 0.95), Vector2(0.82, 1), Vector2(0, 1)], Color.WHITE, [], 12)
				# A flat mount for the lit panel, out to the drum's front: the waist curves away from it.
				k.box(Vector3(0, 0.6, 0.67), Vector3(1.6, 0.46, 0.66), Color.WHITE, 0.04)
			"panel":
				# A dark rolled binding around the inset, with the front still at +0.06 m.
				var wood := MoonLook.BOARD_WOOD
				k.box(Vector3.ZERO, Vector3(2.96, 1.76, 0.12), wood, 0.046)
				for side: float in [-1, 1]:
					k.rod(Vector3(-1.44, side * 0.84, 0), Vector3(1.44, side * 0.84, 0), 0.06, wood.lightened(0.2))
					k.rod(Vector3(side * 1.44, -0.85, 0), Vector3(side * 1.44, 0.85, 0), 0.06, wood.darkened(0.27))
		k.fit(size)
		_made[key] = k.finish()
	piece.mesh = _made[key]
	if style == "panel":
		piece.material_override = null


## A tapered empty shell curls back at the tip. The four legs use the same
## section turned lengthwise with a tighter hook.
static func _curl(k: MoonProps.Contour, leg: bool) -> void:
	var turn := Basis(Vector3.UP, -PI * 0.5 if leg else 0.0)
	for i: int in 10:
		var t := i / 9.0
		var a := lerpf(-0.8, 2.3 if leg else 1.7, t)
		var center := Vector3(sin(a), -cos(a), 0.12 * sin(4 * t))
		var r := (0.11 if leg else 0.38) * (1 - 0.65 * t)
		if i in [0, 9]:
			k.point(turn * center, Color.WHITE)
			k.row(1, i == 0)
		else:
			for j: int in 8:
				var b := TAU * j / 8.0
				var rim := Vector3(-sin(a) * cos(b), cos(a) * cos(b), sin(b))
				k.point(turn * (center + rim * r), Color.WHITE)
			k.row(8)


## A taut ridge between two bows. The hem rests flat against the whole mat.
static func canopy() -> ArrayMesh:
	if _made.has("tent"):
		return _made.tent
	var k := MoonProps.Contour.new(MoonGround.TAN)
	var seam := Color("6f4837")
	var cloth := Color("cb955c")
	var tape := Color("ffdda2")
	var arch: Array[Vector2] = [Vector2(0.99, 0.03), Vector2(-0.99, 0.03), Vector2(-1, 0.16),
		Vector2(-0.97, 0.56), Vector2(-0.89, 0.78), Vector2(-0.68, 1.04), Vector2(-0.4, 1.24),
		Vector2(-0.14, 1.34), Vector2(0, 1.36), Vector2(0.14, 1.34), Vector2(0.4, 1.24),
		Vector2(0.68, 1.04), Vector2(0.89, 0.78), Vector2(0.97, 0.56), Vector2(1, 0.16)]
	k.point(Vector3(0, 0.69, 1.08), seam)
	k.row(1, true)
	for z: float in [1.08, 1.04, 0.98, 0.55, 0, -0.55, -0.98, -1.04, -1.08]:
		for p: Vector2 in arch:
			var slack := maxf(0, 1 - z * z)
			var y := p.y * (1 - 0.06 * slack * absf(p.x))
			var color := cloth.lightened(0.17 * y)
			if p.y < 0.18:
				color = seam
			elif absf(z) > 1.0 or absf(p.x) < 0.15:
				color = tape
			k.point(Vector3(p.x * (1 - 0.04 * slack), y, z), color)
		k.row(arch.size())
	k.point(Vector3(0, 0.69, -1.08), cloth)
	k.row(1)
	k.rod(Vector3(0, 1.355, -1.1), Vector3(0, 1.355, 1.1), 0.045, seam)
	for side: float in [-1, 1]:
		var peak := Vector3(0, 1.34, side * 1.065)
		# From the foot up: a rod drawn straight down comes out pointing up.
		k.rod(Vector3(0, 0.04, side * 1.065), peak, 0.035, seam)
		for x: float in [-0.62, 0.62]:
			k.rod(Vector3(x, 0.04, side * 1.07), peak, 0.028, tape, 6)
	for i: int in 10:
		k.rod(Vector3(-0.84 + i * 0.18, 0.12, 1.083), Vector3(-0.75 + i * 0.18, 0.12, 1.083), 0.015, tape, 5)
	k.fit(Vector3(2, 1.4, 2.2))
	_made.tent = k.finish()
	return _made.tent


## Two round rings and two poles. Every star retains the size it drew.
static func star(size: float) -> ArrayMesh:
	var key := "star" + str(size)
	if not _made.has(key):
		var k := MoonProps.Contour.new(Color.WHITE)
		k.point(Vector3.UP * 0.5, Color.WHITE)
		k.row(1, true)
		for y: float in [0.22, -0.22]:
			for i: int in 8:
				k.point(MoonProps._ring_at(0.5, TAU * i / 8, y), Color.WHITE)
			k.row(8)
		k.point(Vector3.DOWN * 0.5, Color.WHITE)
		k.row(1)
		k.fit(Vector3.ONE * size)
		_made[key] = k.finish()
	return _made[key]


## The dark pan sits just over the plates. Continue the rolled edge below the
## deepest seam so the rim still has support where the daily floor changes.
static func lift() -> ArrayMesh:
	if _made.has("lift"):
		return _made.lift
	var brass := MoonLook.HATCH_RIM
	var iron := MoonLook.DARK_METAL
	var k := MoonProps.Contour.new(brass)
	var crown := 0.118
	var floor_y := 0.03
	k.lathe(Vector3.ZERO, [
		Vector2(1, -0.07), Vector2(1, 0.054), Vector2(0.978, 0.091),
		Vector2(0.934, crown), Vector2(0.811, crown), Vector2(0.768, 0.097),
		Vector2(0.756, 0.05), Vector2(0.734, floor_y), Vector2(0.68, floor_y),
		Vector2(0, floor_y)], brass, [
		iron, brass.darkened(0.27), brass.lightened(0.24), brass, brass.lightened(0.36),
		iron.darkened(0.36), iron, iron.darkened(0.25), iron.lightened(0.09)], 40, 0, 0)
	# In the camera's frame, +Z points down the screen.
	var view := Basis(Vector3.UP, PI / 4)
	var paint := Color("ffcb64")
	for side: float in [-1, 1]:
		var hinge := Vector3(side * 0.29, 0.09, -0.732)
		k.rod(view * (hinge - Vector3.RIGHT * 0.155), view * (hinge + Vector3.RIGHT * 0.155), 0.04, MoonLook.STEEL)
		var post := view * Vector3(side * 0.18, floor_y, -0.24)
		k.can(post, 0.041, 0.058, brass, 0.01, 6)
		for row: int in 2:
			var at := view * Vector3(side * 0.149, floor_y + 0.003, 0.19 + row * 0.205)
			k.stripe(at, 0.36, 0.098, PI / 4 + side * 0.53, paint.darkened(0.12 * row))
	k.rod(view * Vector3(-0.2, 0.091, -0.24), view * Vector3(0.2, 0.091, -0.24), 0.034, MoonLook.STEEL)
	_made.lift = k.finish()
	return _made.lift
