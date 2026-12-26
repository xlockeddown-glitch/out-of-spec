class_name CrawlMarks
extends RefCounted
## One shared drawing per mark, with the floor at local zero.

const PAINT := {"ore": Color(0.79, 0.58, 0.43), "crystal": Color(0.65, 0.54, 0.87), "ice": Color(0.56, 0.86, 0.92)}
const DARK := Color("394455")
const GOLD := Color("ffcf41")
static var _made: Dictionary[String, ArrayMesh] = {}


static func hatch() -> ArrayMesh:
	if _made.has("hatch"):
		return _made.hatch
	var k := MoonProps.Contour.new(GOLD)
	k.point(Vector3.UP * 0.052, GOLD)
	k.row(1, true)
	# A continuous rolled collar, with a narrow dark gasket inside the stripes.
	for band: Vector3 in [Vector3(0.51, 0.052, 0), Vector3(0.55, 0.032, 1), Vector3(0.58, 0.032, 1),
			Vector3(0.62, 0.069, 0), Vector3(0.75, 0.069, 0), Vector3(0.79, 0.03, 2), Vector3(0.79, -0.016, 1)]:
		for i: int in 40:
			var a: float = TAU * i / 40
			var r: float = band.x / pow(pow(absf(cos(a)), 5) + pow(absf(sin(a)), 5), 0.2)
			k.point(Vector3(r * cos(a), band.y, r * sin(a)), [GOLD, DARK, WalkAreaScene.HATCH_COLOR][int(band.z)])
		k.row(40)
	for i: int in 4:
		for j: int in range(-2, 3):
			var at := Vector3(0.196 * j, 0.069, 0.68 - 0.005 * j * j).rotated(Vector3.UP, i * PI / 2)
			k.stripe(at + Vector3.UP * 0.001, 0.079, 0.135, deg_to_rad(90 * i + 30), DARK)
	var pivot := Vector3(0, 0.074, -0.08)
	k.lathe(pivot, PackedVector2Array([Vector2(0.15, 0), Vector2(0.18, -0.029), Vector2(0.21, 0),
		Vector2(0.18, 0.029), Vector2(0.15, 0)]), DARK, [], 14)
	k.rod(pivot - Vector3.RIGHT * 0.18, pivot + Vector3.RIGHT * 0.18, 0.021, DARK)
	k.can(pivot - Vector3.UP * 0.036, 0.059, 0.065, MoonProps.STEEL, 0.018, 8)
	MoonProps.tracks(k, Vector3(-0.37, 0.052, 0.35), 3, WalkAreaScene.HATCH_COLOR)
	_made.hatch = k.finish()
	return _made.hatch


static func pool(spot: String = "") -> ArrayMesh:
	var key: String = spot if spot in Fishing.LOCAL_POOLS else "pool"
	if _made.has(key):
		return _made[key]
	var blue: Color = WalkAreaScene.POOL_COLOR
	var bank: Color = MoonProps.STEEL
	# [PLACEHOLDER] Warm stone, soft teal and two chips on the far bank.
	var gallery: bool = key == "gallery_pool"
	match key:
		"gallery_pool":
			bank = LowerGallery.STONE
			blue = Color("5ac5bb")
		"seep_pool":
			bank = Color("bf7730")
			blue = Color("38c9c6")
		"drill_well":
			bank = Color("985735")
			blue = Color("399ddd")
		"vent_pool":
			bank = Color("492d38")
			blue = Color("60d9ce")
	# Sink the lip and pebbles into the uneven gallery floor.
	var foot: float = -CrawlGround.RELIEF_M if gallery else -0.011
	var pebble_y: float = 0.018 if gallery else 0.045
	var foam := Color("dcffff")
	var k := MoonProps.Contour.new(foam)
	k.point(Vector3.UP * 0.028, blue.darkened(0.56))
	k.row(1, true)
	for j: int in 8:
		for i: int in 36:
			var a: float = TAU * i / 36
			var wave: float = sin(5 * a) + 0.52 * cos(11 * a)
			if key == "drill_well":
				wave = 0.0
			var radius: float = [0.34, 0.55, 0.585, 0.61, 0.65, 0.71, 0.755, 0.76][j]
			var rim: float = 0.089 + 0.011 * wave
			var y: float = [0.028, 0.028, 0.03, 0.059, rim, rim - 0.009, 0.043, foot][j]
			var stone: Color = bank.lightened(0.19 + 0.09 * wave)
			if key == "drill_well":
				stone = bank.lightened(0.12 if i % 3 else 0.31)
			var tint: Color = [blue.darkened(0.22), blue, blue.lightened(0.26), DARK, stone.lightened(0.27), stone, DARK, DARK][j]
			if key != "pool" and j == 3:
				tint = foam
			k.point(MoonProps._ring_at(radius + 0.021 * wave, a, y), tint)
		k.row(36)
	if key != "pool":
		for angle: float in [0.4, 0.7, 2.6, 4.3, 4.6, 4.85]:
			var radius: float = 0.102 + 0.024 * cos(angle * 5)
			k.ball(MoonProps._ring_at(0.766, angle, pebble_y), radius, bank.lightened(0.32 + 0.18 * sin(angle * 9)))
	for turn: float in [0, 90]:
		k.box(Vector3(-0.34, 0.035, 0.17), Vector3(0.145, 0.01, 0.033), foam, 0.004, turn)
	var rings: int = k._matte.vertices.size()
	for r: float in [0.18, 0.35]:
		k.lathe(Vector3(0.08, 0.031, -0.07), PackedVector2Array([Vector2(r + 0.012, 0), Vector2(r - 0.006, 0)]), foam, [], 24, 0, 0)
	var steam: int = k._matte.vertices.size()
	if key == "vent_pool":
		for i: int in 3:
			var puff := Vector3(-0.23 + i * 0.15, 0.22 + i * 0.15, -0.14)
			k.ball(puff, 0.065 + i * 0.02, Color("ffe6d9"))
			k.ball(puff + Vector3(0.085, -0.02, 0), 0.05 + i * 0.017, foam)
	var base: ArrayMesh = k.finish()
	if gallery:
		var art := preload("res://scripts/world/gallery_form.gd").new()
		art.crystal(Vector3(-0.71, 0.01, -0.04), Vector3(-0.055, 0.23, 0.035), 0.094)
		art.crystal(Vector3(-0.67, 0.01, -0.24), Vector3(0.01, 0.205, -0.044), 0.077)
		# Keep both chips in the still part of the ripple surface.
		var chips: ArrayMesh = art.mesh()
		var joined := SurfaceTool.new()
		joined.append_from(chips, 0, Transform3D.IDENTITY)
		joined.append_from(base, 0, Transform3D.IDENTITY)
		base = joined.commit()
		rings += chips.surface_get_array_len(0)
		steam += chips.surface_get_array_len(0)
	_made[key] = base if key == "pool" else _moving_pool(base, rings, steam)
	return _made[key]


# A single surface even in the vent. Only the last two groups of vertices move.
static func _moving_pool(base: ArrayMesh, rings: int, steam: int) -> ArrayMesh:
	var parts: Array = base.surface_get_arrays(0)
	var points: PackedVector3Array = parts[Mesh.ARRAY_VERTEX].duplicate()
	for i: int in range(rings, steam):
		points[i] *= Vector3(1.2, 1, 1.2)
	for i: int in range(steam, points.size()):
		points[i] += Vector3(0.06, 0.15, 0)
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = parts[Mesh.ARRAY_NORMAL]
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Ripple")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts, [shape])
	mesh.surface_set_material(0, MoonKit.paint())
	return mesh


## Clear blue ice. The pale floor and walls would swallow the usual ice tint.
const POLAR_ICE := Color(0.10, 0.36, 0.66)


static func ore(kind: String, area: WalkArea = null) -> ArrayMesh:
	var base: Color = PAINT[kind]
	# Keep the frost line against a dark edge and the ore brighter than the red rock.
	if area != null:
		if area.id == PolarCrawl.ID and kind == "ice":
			base = POLAR_ICE
		elif area.id == VallesCrawl.ID and kind == "ore":
			base = area.look.ambient
		elif area.id == OlympusCrawl.ID and kind == "ore":
			base = OlympusCrawl.LABEL_COLOR
	var key: String = kind + base.to_html()
	if _made.has(key):
		return _made[key]
	var k := MoonProps.Contour.new(base)
	if kind == "ore":
		k.point(Vector3.UP * 0.42, base)
		k.row(1, true)
		for band: Vector2 in [Vector2(0.2, 0.38), Vector2(0.34, 0.28), Vector2(0.4, 0.12), Vector2(0.36, -0.023)]:
			for i: int in 13:
				var a: float = TAU * i / 13
				var wobble: float = 0.035 * sin(3 * a) - 0.012 * cos(5 * a)
				k.point(MoonProps._ring_at(band.x + wobble, a, band.y * (1 + wobble * 4)), base.darkened(0.27 + wobble))
			k.row(13)
		for i: int in 4:
			var at: Vector3 = MoonProps._ring_at(0.185, i * 1.63, 0.32 + 0.04 * i)
			k.can(at - Vector3.UP * 0.18, 0.15, 0.3, base, 0.067, 7, 0, base.lightened(0.4), 0, Vector3(17, 25 * i, -12))
	elif kind == "crystal":
		for i: int in 6:
			var a: float = i * TAU / 5
			var r: float = 0.13 if i == 5 else 0.093
			var h: float = 0.75 if i == 5 else 0.32 + i * 0.069
			var at: Vector3 = Vector3.ZERO if i == 5 else MoonProps._ring_at(0.138, a, 0)
			var lean: Vector3 = MoonProps._ring_at(0.045 if i == 5 else 0.19, a, h)
			var core: Color = base.lightened(0.6)
			k.point(at + lean, core)
			k.row(1, true)
			for band: Vector2 in [Vector2(0.36, 0.98), Vector2(0.92, 0.77), Vector2(1, 0.71), Vector2(1, 0.08), Vector2(0.85, -0.04)]:
				for side: int in 6:
					var tint: Color = core if band.y > 0.9 or side == 1 else base.darkened(0.23 * (1 - band.y) + 0.13 * (side % 2))
					k.point(at + lean * band.y + MoonProps._ring_at(band.x * r, side * PI / 3, 0), tint)
				k.row(6)
	else:
		# Fractured shelves, with a white frost line above a deep blue edge.
		for i: int in 4:
			var at := Vector3(0.044 * sin(i * 2), 0.097 + 0.142 * i, 0)
			var tilt := Basis.from_euler(Vector3(0.06 * i, 1.3 * i, -0.09 * i))
			k.point(at + tilt * Vector3.UP * 0.135, base.lightened(0.82))
			k.row(1, true)
			for band: Vector3 in [Vector3(0.74, 0.121, 0.7), Vector3(0.93, 0.088, 0.64), Vector3(1, 0.04, 0.1),
					Vector3(0.97, -0.061, 0.02), Vector3(0.8, -0.12, 0.24)]:
				for side: int in 9:
					var a: float = TAU * side / 9
					var r: float = band.x * (0.36 - i * 0.036) * (1 + 0.17 * cos(i + 3 * a))
					var p := Vector3(cos(a) * r, band.y, sin(a) * r * 0.74)
					k.point(at + tilt * p, base.lightened(band.z).darkened(0.09 * (side % 2)))
				k.row(9)
	_made[key] = k.finish()
	return _made[key]
