class_name SingingCave
extends RefCounted
## The cave that hums, from the inside (slice 462): one on-foot area, data only, no hazards,
## and the arithmetic of its echoes. The plan below is the only one there is: the floor, what
## the room draws and every echo are worked out from it. Sound goes straight, or off one flat
## face of crystal the way light goes off a mirror; plain rock and wool give nothing back, and
## the two pillars are in the way. All sizes, cells and colors are [PLACEHOLDER].

const ID: String = "singing_cave"
const SIZE := Vector2i(17, 12)
## Cells of rock that stand in the room: x, y, width, height.
const PILLARS: Array[Rect2i] = [Rect2i(4, 4, 1, 1), Rect2i(8, 6, 2, 1)]
## Where a player stands to listen, one for each cozy.
const STONES: Array[Vector2i] = [Vector2i(14, 5), Vector2i(5, 9), Vector2i(2, 6)]
## The wall cells with a nook behind a curtain, all in the two walls the camera sees.
const NOOKS: Array[Vector2i] = [Vector2i(6, 0), Vector2i(3, 0), Vector2i(9, 0), Vector2i(13, 0), Vector2i(0, 8), Vector2i(0, 3)]
const HATCH := Vector2i(8, 10)
const SPAWN := Vector2i(8, 9)
## Bare rock either side of the way in.
const DOOR_CELLS: Array[int] = [7, 8, 9]
const SOUND_MPS: float = 240.0  ## This cave's cold, thin air.
const OUT_M: float = 2.0  ## How far in front of the mouth a player comes out.
const CRYSTAL_CELLS: int = 2  ## A face shorter than this is too small to give an echo back.
## A distance points at every curtain within this of it, or at the nearest one.
const POINT_M: float = 0.6
## Farther than the farthest curtain by this much, and it points at none of them.
const BEYOND_M: float = 3.0
## What makes a nook fair to hide in.
const ECHO_LATE_M: float = 1.4
const ECHO_APART_M: float = 0.5

static var _heard: Dictionary[Vector2i, Dictionary] = {}
static var _homes: Array[int] = []


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.nodes = HandMining.nodes_for(ID)
	area.title = "THE SINGING CAVE"  # [PLACEHOLDER]
	var rows := PackedStringArray()
	for y: int in SIZE.y:
		var row: String = ""
		for x: int in SIZE.x:
			row += "#" if rock(Vector2i(x, y)) else "."
		rows.append(row)
	area.rows = rows
	area.spawn_cell = SPAWN
	area.hatch_cell = HATCH
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.exit_text = "Back outside"  # [PLACEHOLDER]
	area.look = {"wall": Color("#8a5a5c"), "floor": Color("#a8786a"),
		"ambient": Color("#e6d6f2"), "bg": Color("#2a1f30"), "ambient_energy": 0.75}
	return area


static func rock(cell: Vector2i) -> bool:
	if cell.x <= 0 or cell.y <= 0 or cell.x >= SIZE.x - 1 or cell.y >= SIZE.y - 1:
		return true
	return PILLARS.any(func(pillar: Rect2i) -> bool: return pillar.has_point(cell))


## True for a spot on the cave's floor.
static func on_floor(area: WalkArea, at: Vector3) -> bool:
	return area.char_at(area.world_to_cell(at)) == WalkArea.FLOOR and absf(at.y) <= CoopWalkers.AREA_ENTRY_M


## The farm scene asks once as it opens: did this player just come out of here?
static func take_arrival() -> bool:
	if not ZoneDepth.arrive_pending or ZoneDepth.arrive_from != ID:
		return false
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	return true


## Where a player stands after coming out: in front of the mouth, on the side it opens to.
static func door_spot(dug: Dictionary, mouth: Vector2) -> Vector3:
	var out: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(NanaWorld.FACE_VIEW_DEG)) * OUT_M
	var at: Vector2 = mouth + Vector2(out.x, out.z)
	return Vector3(at.x, Terrain.height(at, dug), at.y)


# --- The plan, in meters: cell (x, y)'s middle is (2x, 2y) ------------------------

## The way a nook looks into the room.
static func faces(nook: int) -> Vector2i:
	return Vector2i(0, 1) if NOOKS[nook].y == 0 else Vector2i(1, 0)


## The floor cell in front of a nook, where a player unlaces its curtain.
static func front(nook: int) -> Vector2i:
	return NOOKS[nook] + faces(nook)


static func stone_m(stone: int) -> Vector2:
	return Vector2(STONES[stone]) * WalkArea.CELL_M


## Where a tap in a nook comes from: the middle of its curtain, flush with the wall.
static func curtain_m(nook: int) -> Vector2:
	return Vector2(NOOKS[nook]) * WalkArea.CELL_M + Vector2(faces(nook)) * WalkArea.CELL_M * 0.5


static func _runs(first: int, last: int, bare: Array[int]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var from: int = -1
	for at: int in range(first, last + 2):
		var crystal: bool = at <= last and at not in bare
		if crystal and from < 0:
			from = at
		elif not crystal and from >= 0:
			if at - from >= CRYSTAL_CELLS:
				out.append(Vector2i(from, at - 1))
			from = -1
	return out


## Every flat face of crystal: { from, to (its end cells), way (what it looks toward) }.
static func crystals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var north: Array[int] = []
	var west: Array[int] = []
	for nook: Vector2i in NOOKS:
		if nook.y == 0:
			north.append(nook.x)
		else:
			west.append(nook.y)
	var far: Vector2i = SIZE - Vector2i.ONE
	for run: Vector2i in _runs(1, far.x - 1, DOOR_CELLS):
		out.append({ "from": Vector2i(run.x, far.y), "to": Vector2i(run.y, far.y), "way": Vector2i.UP })
	for run: Vector2i in _runs(1, far.x - 1, north):
		out.append({ "from": Vector2i(run.x, 0), "to": Vector2i(run.y, 0), "way": Vector2i.DOWN })
	for run: Vector2i in _runs(1, far.y - 1, west):
		out.append({ "from": Vector2i(0, run.x), "to": Vector2i(0, run.y), "way": Vector2i.RIGHT })
	out.append({ "from": Vector2i(far.x, 1), "to": Vector2i(far.x, far.y - 1), "way": Vector2i.LEFT })
	for pillar: Rect2i in PILLARS:
		var last: Vector2i = pillar.end - Vector2i.ONE
		if pillar.size.x >= CRYSTAL_CELLS:
			out.append({ "from": pillar.position, "to": Vector2i(last.x, pillar.position.y), "way": Vector2i.UP })
			out.append({ "from": Vector2i(pillar.position.x, last.y), "to": last, "way": Vector2i.DOWN })
		if pillar.size.y >= CRYSTAL_CELLS:
			out.append({ "from": pillar.position, "to": Vector2i(pillar.position.x, last.y), "way": Vector2i.LEFT })
			out.append({ "from": Vector2i(last.x, pillar.position.y), "to": last, "way": Vector2i.RIGHT })
	return out


## Whether nothing stands between two spots. The room's own outline is a box, so only the
## pillars can.
static func open_line(from: Vector2, to: Vector2) -> bool:
	for pillar: Rect2i in PILLARS:
		var box := Rect2(Vector2(pillar.position) * WalkArea.CELL_M - Vector2.ONE * WalkArea.CELL_M * 0.5, Vector2(pillar.size) * WalkArea.CELL_M).grow(-0.01)
		if box.has_point(from) or box.has_point(to):
			return false
		var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
		for index: int in 4:
			if Geometry2D.segment_intersects_segment(from, to, corners[index], corners[(index + 1) % 4]) != null:
				return false
	return true


## What one tap in `nook` does at `stone`: { straight (m), clear, echoes: [{ m, hit }] nearest
## first }. `straight` is how far it is, heard or not.
static func paths(nook: int, stone: int) -> Dictionary:
	var key := Vector2i(nook, stone)
	if _heard.has(key):
		return _heard[key]
	var from: Vector2 = curtain_m(nook)
	var to: Vector2 = stone_m(stone)
	var echoes: Array[Dictionary] = []
	for face: Dictionary in crystals():
		var way := Vector2(face.way)
		var on: Vector2 = Vector2(face.from) * WalkArea.CELL_M + way * WalkArea.CELL_M * 0.5
		var off_from: float = (from - on).dot(way)
		var off_to: float = (to - on).dot(way)
		if off_from <= 0.05 or off_to <= 0.05:
			continue
		# As in a mirror: the straight line from the tap's picture behind the face.
		var picture: Vector2 = from - way * 2.0 * off_from
		var hit: Vector2 = picture.lerp(to, off_from / (off_from + off_to))
		var along: Vector2 = Vector2(face.to - face.from).abs().sign()
		var low: float = Vector2(face.from).dot(along) * WalkArea.CELL_M - WalkArea.CELL_M * 0.5
		var high: float = Vector2(face.to).dot(along) * WalkArea.CELL_M + WalkArea.CELL_M * 0.5
		if hit.dot(along) <= low or hit.dot(along) >= high:
			continue
		if open_line(from, hit) and open_line(hit, to):
			echoes.append({ "m": from.distance_to(hit) + hit.distance_to(to), "hit": hit })
	echoes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.m < b.m)
	_heard[key] = { "straight": from.distance_to(to), "clear": open_line(from, to), "echoes": echoes }
	return _heard[key]


## The curtains a distance from `stone` points at: [] when it is farther than all of them.
static func points_at(stone: int, meters: float) -> Array[int]:
	var out: Array[int] = []
	var nearest: int = 0
	var far: float = 0.0
	for nook: int in NOOKS.size():
		var away: float = curtain_m(nook).distance_to(stone_m(stone))
		far = maxf(far, away)
		if absf(away - meters) <= POINT_M:
			out.append(nook)
		if absf(away - meters) < absf(curtain_m(nearest).distance_to(stone_m(stone)) - meters):
			nearest = nook
	if out.is_empty() and meters <= far + BEYOND_M:
		out.append(nearest)
	return out


static func ms_for(meters: float) -> int:
	return roundi(meters / SOUND_MPS * 1000.0)


static func meters_for(ms: int) -> float:
	return ms / 1000.0 * SOUND_MPS


## When a tap in `nook` arrives at `stone`, in whole ms, the first first.
static func arrivals(nook: int, stone: int) -> Array[int]:
	var heard: Dictionary = paths(nook, stone)
	var out: Array[int] = []
	if bool(heard.clear):
		out.append(ms_for(float(heard.straight)))
	for echo: Dictionary in heard.echoes:
		out.append(ms_for(float(echo.m)))
	return out


## The one stone rock hides `nook` from, or -1 unless it is exactly one.
static func round_stone(nook: int) -> int:
	var out: int = -1
	for stone: int in STONES.size():
		if not bool(paths(nook, stone).clear):
			if out >= 0:
				return -1
			out = stone
	return out


## Whether Nana could be behind this curtain and still be found by listening: one stone hears
## only echoes, the first ping at each of the other two is the straight one, only her curtain
## fits both, and no stone's first echo fits it by luck.
static func fair(nook: int) -> bool:
	var shut: int = round_stone(nook)
	if shut < 0:
		return false
	var both: Array[int] = []
	for stone: int in STONES.size():
		var heard: Dictionary = paths(nook, stone)
		var echoes: Array = heard.echoes
		if echoes.size() < 2 or float(echoes[0].m) < float(heard.straight) + ECHO_LATE_M or nook in points_at(stone, meters_for(ms_for(float(echoes[0].m)))):
			return false
		for index: int in range(1, echoes.size()):
			if float(echoes[index].m) < float(echoes[index - 1].m) + ECHO_APART_M:
				return false
		if stone == shut:
			continue
		var fits: Array[int] = points_at(stone, meters_for(ms_for(float(heard.straight))))
		both.assign(fits if both.is_empty() else both.filter(func(at: int) -> bool: return at in fits))
	return both.size() == 1 and both[0] == nook


## The nooks she may have picked, worked out from the plan.
static func homes() -> Array[int]:
	if _homes.is_empty():
		for nook: int in NOOKS.size():
			if fair(nook):
				_homes.append(nook)
	return _homes
