class_name PoolShore
extends RefCounted
## The shore of one aquifer pool: a rounded waterline inside the pool's straight slab, a broken rock apron
## that hides the slab's edge, stones in groups, and the bed of a pool without deep water.
## Every shape follows from the pool's place, never from chance. Nothing here is solid.

## How far inside the slab's edge the water may end. Rock covers the rest, so the edge itself never shows.
const PULL_MIN_M: float = 0.25
const PULL_MAX_M: float = 1.6
## Stones keep this far from a spot that must stay clear, plus half their own size.
const CLEAR_M: float = 0.75

const _BANK_WIDE: int = 6
const _FILM_WIDE: int = 7
const _WET := Color(0.10, 0.17, 0.18)
const _DRY_BED := Color(0.72, 0.61, 0.46)
const _DAMP_BED := Color(0.27, 0.23, 0.20)
const _CRACK := Color(0.13, 0.12, 0.11)
const _PUDDLE := Color(0.12, 0.25, 0.27)


## The line round the pool `rect`, one entry to a spoke: "rim" on the slab's edge (corners rounded), "in" the
## way to the middle of the water, "room" how far that is, "pull" where the water ends, "round" 0 to TAU and
## the cells "beyond". `corner` is where cell 0, 0 begins.
static func waterline(rect: Rect2i, corner: Vector2) -> Array[Dictionary]:
	var cells: Array[Vector2i] = []
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			cells.append(Vector2i(x, y))
	var line: Array = CaveRocks._outlines(cells)[0]
	var key: int = _key(rect)
	var low: Vector2 = Vector2(rect.position) * TunnelRock.CELL_M + corner
	var high: Vector2 = Vector2(rect.end) * TunnelRock.CELL_M + corner
	var spine: float = minf(minf(high.x - low.x, high.y - low.y) * 0.5, 2.6)
	# A small pool keeps most of its water.
	var most: float = minf(PULL_MAX_M, minf(high.x - low.x, high.y - low.y) * 0.17)
	var corners: Array[Vector2] = [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]
	var out: Array[Dictionary] = []
	for i: int in line.size():
		var rim: Vector2 = (line[i]["at"] as Vector2) * TunnelRock.CELL_M + corner
		var middle: Vector2 = rim.clamp(low + Vector2.ONE * spine, high - Vector2.ONE * spine)
		var around: float = TAU * i / line.size()
		var lobes: float = maxf(3.0, roundf(line.size() / 14.0))
		var wave: float = 0.65 * sin(around * lobes + TAU * CaveRocks._pick(key, 1)) + 0.35 * sin(around * (lobes * 2.0 + 1.0) + TAU * CaveRocks._pick(key, 2))
		var pull: float = 0.75 + 0.5 * wave
		for c: int in 4:
			var near: float = rim.distance_to(corners[c]) / 1.7
			pull += lerpf(0.15, 0.9, CaveRocks._pick(key, 3 + c)) * exp(-near * near)
		out.append({"rim": rim, "in": (middle - rim).normalized(), "room": rim.distance_to(middle),
				"pull": clampf(pull * most / PULL_MAX_M * 1.15, PULL_MIN_M, most), "wave": wave, "round": around, "beyond": line[i]["beyond"]})
	return out


## The shore as one mesh: the rock with all its stones, and a tint for the shallow band and the damp floor.
## `water` is the height of the water's surface. No loose stones along the `rocky` cells or near the `clear` spots.
## The flat slabs do run on into the rock there, up to a meter deep, where its walls hide them.
static func mesh(rect: Rect2i, corner: Vector2, water: float, drained: bool, shallow: bool, rocky: Array[Vector2i],
		clear: Array[Vector2], rock: Material, tint: Material) -> ArrayMesh:
	var line: Array[Dictionary] = waterline(rect, corner)
	var key: int = _key(rect)
	var tones: Array[Color] = AquiferLook.POOL_ROCK_TONES
	var pile := CaveRocks.Pile.new(tones[0].lightened(0.06))
	var film := CaveRocks.Pile.new(AquiferLook.POOL_SHELF)
	var crest: float = maxf(water, 0.0) + 0.07
	var wet: Color = _WET.lerp(tones[1], 0.6) if drained else _WET
	var pale: Color = AquiferLook.POOL_SHELF.lightened(0.18)
	var open: Array[bool] = []
	for i: int in line.size():
		var spoke: Dictionary = line[i]
		open.append(true)
		var pull: float = spoke["pull"]
		var rough: float = CaveRocks._pick(key + i, 20)
		var wave: float = spoke["wave"]
		var top: float = crest + 0.08 * rough
		var body: Color = tones[1].lerp(tones[0], rough)
		# From under the water, over the slab's edge, down into the floor.
		for ring: Array in [[-minf(pull + 0.35, float(spoke["room"]) * 0.95), water - 0.06, wet], [-pull, water + 0.004, wet],
				[-pull * lerpf(0.42, 0.62, rough), lerpf(water, top, lerpf(0.45, 0.8, rough)) + 0.01, wet.lerp(body, 0.55)],
				[-0.04, top, body], [0.4 + 0.2 * rough, crest * 0.85, body.lerp(tones[1], 0.6)],
				[0.8 + 0.2 * wave + 0.4 * (1.0 - rough), -0.02, tones[1].lerp(tones[0], 0.15)]]:
			pile.vertices.append(_along(spoke, ring[0], ring[1]))
			pile.normals.append(Vector3.UP)
			pile.colors.append(ring[2])
		# The shallow band is wide in one place and narrow in the next.
		var wide: float = 0.65 + 0.35 * sin(float(spoke["round"]) * 2.0 + TAU * CaveRocks._pick(key, 8))
		wide *= minf(1.0, (float(spoke["room"]) - pull) * 0.42)  # spokes crowd in the middle, which would crease it
		for ring: Array in [[pull + 1.5 * wide, Color(AquiferLook.POOL_SHELF, 0.0)], [pull + 0.8 * wide, Color(AquiferLook.POOL_SHELF, 0.34)],
				[pull + 0.3 * wide, Color(AquiferLook.POOL_SHELF.lerp(pale, 0.5), 0.62)], [pull - 0.02, Color(pale, 0.85)]]:
			film.vertices.append(_along(spoke, -minf(ring[0], float(spoke["room"]) * 0.97), water + 0.012))
			film.colors.append(ring[1])
		for ring: Vector2 in [Vector2(0.75, 0.55), Vector2(1.3 + 0.2 * wave, 0.3), Vector2(1.95 + 0.35 * wave, 0.0)]:
			film.vertices.append(_along(spoke, ring.x, 0.012))
			film.colors.append(Color(tones[1], ring.y))
		for ring: int in _FILM_WIDE:
			film.normals.append(Vector3.UP)
	CaveRocks._rings(pile, 0, open, _BANK_WIDE, [0, 1, 2, 3, 4])
	CaveRocks._rings(film, 0, open, _FILM_WIDE, [4, 5] if drained else [0, 1, 2, 4, 5])
	_ledges(pile, line, key, water, crest, clear)
	_stones(pile, line, key, water, crest, rocky, clear)
	if drained or shallow:
		_bed_stones(pile, line, key, water)
	# Stones are dark where the water wets them.
	var tide: float = water + (0.0 if drained else 0.10)
	for i: int in pile.chip_vertices.size():
		var over: float = pile.chip_vertices[i].y - tide
		if over < 0.08:
			pile.chip_colors[i] = pile.chip_colors[i].lerp(wet, 0.8 * (1.0 - smoothstep(-0.02, 0.08, over)))
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pile.broken_arrays())
	made.surface_set_material(0, rock)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, film.arrays())
	made.surface_set_material(1, tint)
	return made


## Flat slabs of rock that lie over each other along the water, so the bank is no smooth curb.
static func _ledges(pile: CaveRocks.Pile, line: Array[Dictionary], key: int, water: float, crest: float, clear: Array[Vector2]) -> void:
	var tones: Array[Color] = AquiferLook.POOL_ROCK_TONES
	for i: int in range(0, line.size(), 2):
		var pick: int = key + 700 + i * 5
		if CaveRocks._pick(pick, 70) < 0.35:
			continue
		var spoke: Dictionary = line[i]
		var pull: float = spoke["pull"]
		var long: float = lerpf(0.8, 2.1, pow(CaveRocks._pick(pick, 71), 1.6))
		var out: float = lerpf(-pull, 0.15, CaveRocks._pick(pick, 72))
		var at: Vector3 = _along(spoke, out, 0.0)
		if clear.any(func(spot: Vector2) -> bool: return Vector2(at.x, at.z).distance_to(spot) < CLEAR_M + long * 0.7):
			continue
		at.y = lerpf(water, crest, clampf(1.0 + out / pull, 0.0, 1.0)) - 0.05
		CaveRocks._lay(pile, pick, at, Vector3(long, lerpf(0.16, 0.32, CaveRocks._pick(pick, 73)), long * lerpf(0.5, 0.75, CaveRocks._pick(pick, 75))),
				tones[1].lerp(tones[0], 0.7 * CaveRocks._pick(pick, 74)), CaveRocks.SMALL)


## Groups of stones with bare shore between them: a big one, a few beside it and pebbles round them.
static func _stones(pile: CaveRocks.Pile, line: Array[Dictionary], key: int, water: float, crest: float, rocky: Array[Vector2i], clear: Array[Vector2]) -> void:
	var groups: int = maxi(5, roundi(line.size() / 7.0))
	for group: int in groups:
		var salt: int = key + group * 53
		var lead: float = line.size() * (group + 0.7 * CaveRocks._pick(salt, 30)) / groups
		var most: float = lerpf(0.45, 1.0, CaveRocks._pick(salt, 31))
		for i: int in 6:
			var pick: int = salt + i * 7
			var big: float = most if i == 0 else most * lerpf(0.4, 0.65, CaveRocks._pick(pick, 32)) if i < 3 else lerpf(0.12, 0.26, CaveRocks._pick(pick, 32))
			var aside: float = 0.0 if i == 0 else (1.0 if i % 2 == 0 else -1.0) * lerpf(0.9, 2.2, CaveRocks._pick(pick, 33)) * maxf(1.0, most)
			var spoke: Dictionary = line[posmod(roundi(lead + aside), line.size())]
			if (spoke["beyond"] as Array).any(func(cell: Vector2i) -> bool: return rocky.has(cell)):
				continue
			var pull: float = spoke["pull"]
			# Most lie on the bank, some of the small ones in the water's edge or out on the floor.
			var out: float = lerpf(-pull * 0.75, 0.1, CaveRocks._pick(pick, 34)) if i < 3 else lerpf(-pull - 0.35, 0.8, CaveRocks._pick(pick, 34))
			var at: Vector3 = _along(spoke, out, 0.0)
			if clear.any(func(spot: Vector2) -> bool: return Vector2(at.x, at.z).distance_to(spot) < CLEAR_M + big * 0.7):
				continue
			at.y = water - 0.04 if out < -pull else lerpf(water, crest, clampf(1.0 + out / pull, 0.0, 1.0)) - 0.02 if out < 0.3 else 0.0
			var tone: Color = tones_of(pick)
			CaveRocks._lay(pile, pick, at, Vector3(big * 1.2, minf(big * lerpf(0.5, 0.75, CaveRocks._pick(pick, 35)), 0.42), big), tone,
					CaveRocks.ROUGH if big > 0.42 else CaveRocks.SMALL)


## The color of a stone: mostly the middle tones, seldom the palest.
static func tones_of(pick: int) -> Color:
	var tones: Array[Color] = AquiferLook.POOL_ROCK_TONES
	return tones[0].lerp(tones[4] if pick % 3 == 0 else tones[2], 0.5 * CaveRocks._pick(pick, 36))


## A few stones in two groups on the bed, sunk in it.
static func _bed_stones(pile: CaveRocks.Pile, line: Array[Dictionary], key: int, water: float) -> void:
	for i: int in 9:
		var pick: int = key + 400 + i * 3
		var spoke: Dictionary = line[posmod(roundi(line.size() * (0.2 + 0.5 * (i % 2) + 0.16 * CaveRocks._pick(pick, 40))), line.size())]
		var far: float = lerpf(float(spoke["pull"]) + 0.35, maxf(float(spoke["room"]), float(spoke["pull"]) + 0.4), CaveRocks._pick(pick, 41))
		var big: float = lerpf(0.18, 0.6, pow(CaveRocks._pick(pick, 42), 2.0))
		CaveRocks._lay(pile, pick, _along(spoke, -far, water - 0.03), Vector3(big * 1.3, big * 0.42, big), tones_of(pick),
				CaveRocks.ROUGH if big > 0.42 else CaveRocks.SMALL)


## The silt of a drained pool: uneven, dry and cracked toward the shore, damp in the middle, with the last
## puddles in it. It lies on the slab, whose top is at `water`.
static func bed(rect: Rect2i, corner: Vector2, water: float, material: Material) -> ArrayMesh:
	const RINGS: Array[float] = [1.0, 0.8, 0.6, 0.4, 0.2]
	var line: Array[Dictionary] = waterline(rect, corner)
	var key: int = _key(rect)
	var middle: Vector2 = (Vector2(rect.position) + Vector2(rect.size) * 0.5) * TunnelRock.CELL_M + corner
	var tool := IceSheets.Sheet.new()
	tool.dot(Vector3(middle.x, water + _silt(middle), middle.y), _silt_color(middle, 0.0), Vector3.UP)
	var rims := PackedVector2Array()
	for spoke: Dictionary in line:
		var edge: Vector3 = _along(spoke, 0.1 - float(spoke["pull"]), 0.0)
		rims.append(Vector2(edge.x, edge.z))
	for rim: Vector2 in rims:
		for part: float in RINGS:
			var at: Vector2 = middle.lerp(rim, part)
			var high: float = 0.003 if part == 1.0 else _silt(at)
			var slope := Vector3(_silt(at - Vector2(0.2, 0)) - _silt(at + Vector2(0.2, 0)), 0.1, _silt(at - Vector2(0, 0.2)) - _silt(at + Vector2(0, 0.2)))
			tool.dot(Vector3(at.x, water + high, at.y), _silt_color(at, part), slope)
	for spoke: int in rims.size():
		var a: int = 1 + spoke * RINGS.size()
		var b: int = 1 + (spoke + 1) % rims.size() * RINGS.size()
		tool.indices.append_array([0, b + RINGS.size() - 1, a + RINGS.size() - 1])
		for ring: int in RINGS.size() - 1:
			tool.indices.append_array([a + ring + 1, b + ring, a + ring, b + ring + 1, b + ring, a + ring + 1])
	_mud_cracks(tool, rims, middle, key, water)
	for puddle: int in 2:
		var turn: float = TAU * (puddle + 0.6 * CaveRocks._pick(key, 50 + puddle)) / 2.0
		var at: Vector2 = middle.lerp(rims[int(turn / TAU * rims.size()) % rims.size()], lerpf(0.16, 0.4, CaveRocks._pick(key, 53 + puddle)))
		var big: float = lerpf(0.55, 0.85, CaveRocks._pick(key, 56 + puddle))
		# The two may overlap. Their layers alternate, 2 mm apart, so that they flow together and never flicker.
		var high: float = water + 0.052 + 0.002 * puddle
		# Two ovals that overlap: a puddle is never quite round.
		var next: Vector2 = at + Vector2.from_angle(turn + 0.5) * big * 0.7
		tool.disc(at, Vector2(big, big * 0.62) * 1.2, turn, high, _DAMP_BED.darkened(0.3), _silt_color(at, 0.4), 14)
		tool.disc(next, Vector2(big, big * 0.7) * 0.72, turn + 1.0, high + 0.004, _DAMP_BED.darkened(0.3), _silt_color(at, 0.4), 14)
		tool.disc(at, Vector2(big, big * 0.62), turn, high + 0.008, _PUDDLE, _PUDDLE.lightened(0.06), 14)
		tool.disc(next, Vector2(big, big * 0.7) * 0.55, turn + 1.0, high + 0.012, _PUDDLE, _PUDDLE.lightened(0.06), 14)
		tool.disc(at + Vector2(-0.2, -0.1) * big, Vector2(big * 0.34, big * 0.07), -0.35, high + 0.016, Color(0.55, 0.74, 0.74), _PUDDLE.lightened(0.15), 8)
	return tool.mesh(material)


## How high the silt stands at `at`, over the slab.
static func _silt(at: Vector2) -> float:
	return 0.024 + 0.010 * sin(at.x * 2.1 + at.y * 1.3) + 0.010 * sin(at.y * 2.7 - at.x * 1.1)


static func _silt_color(at: Vector2, part: float) -> Color:
	var blotch: float = 0.5 + 0.25 * sin(at.x * 1.7 - at.y * 0.8) + 0.25 * sin(at.y * 2.2 + at.x * 1.9)
	return _DAMP_BED.lerp(_DRY_BED, clampf(smoothstep(0.3, 0.85, part) * 0.75 + 0.4 * blotch - 0.12, 0.0, 1.0))


## Dried mud breaks into plates. The cracks are the sides of an uneven honeycomb, some of them left out.
static func _mud_cracks(tool: IceSheets.Sheet, rims: PackedVector2Array, middle: Vector2, key: int, water: float) -> void:
	const PLATE: float = 0.62
	var box := Rect2(middle, Vector2.ZERO)
	for rim: Vector2 in rims:
		box = box.expand(rim)
	var many := Vector2i((box.size / (PLATE * Vector2(0.866, 1.5))).ceil())
	for y: int in many.y:
		for x: int in many.x:
			# The points of a honeycomb, laid as bricks: each joins the next one, and every other one the row below.
			var from: Vector2 = _plate_corner(box.position, x, y, key, PLATE)
			var ends: Array[Vector2] = [_plate_corner(box.position, x + 1, y, key, PLATE)]
			if (x + y) % 2 == 0:
				ends.append(_plate_corner(box.position, x, y + 1, key, PLATE))
			for i: int in ends.size():
				var half: Vector2 = (from + ends[i]) * 0.5
				if CaveRocks._pick(key + x * 7 + y * 131, 60 + i) < 0.2 or not Geometry2D.is_point_in_polygon(from, rims) \
						or not Geometry2D.is_point_in_polygon(ends[i], rims) or _silt_color(half, 0.0).r > 0.32:
					continue
				var wide: float = lerpf(0.03, 0.055, CaveRocks._pick(key + x * 7 + y * 131, 62 + i))
				tool.strip(from, ends[i], wide, wide * 0.6, water + 0.05, _CRACK)


static func _plate_corner(low: Vector2, x: int, y: int, key: int, plate: float) -> Vector2:
	var dip: float = 0.25 if (x + y) % 2 == 0 else -0.25
	var off := Vector2(CaveRocks._pick(key + x * 17 + y * 211, 64), CaveRocks._pick(key + x * 17 + y * 211, 65)) - Vector2.ONE * 0.5
	return low + Vector2(x * 0.866, y * 1.5 + dip) * plate + off * plate * 0.5


## The place `out` meters past the slab's edge on a spoke (below zero is inside it).
static func _along(spoke: Dictionary, out: float, high: float) -> Vector3:
	var at: Vector2 = (spoke["rim"] as Vector2) - (spoke["in"] as Vector2) * out
	return Vector3(at.x, high, at.y)


static func _key(rect: Rect2i) -> int:
	return absi(rect.position.x * 31 + rect.position.y * 7 + rect.size.x * 3) % 997
