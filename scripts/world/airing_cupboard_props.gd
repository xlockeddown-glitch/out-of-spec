class_name AiringCupboardProps
extends Node3D
## What stands in the Airing Cupboard (slice 606). One function per thing, so each can be swapped for a
## finer one later. All of it is made of lump(), so nothing has a machined edge. Tints are [PLACEHOLDER].

const INK := Color("#182236")
const PALE := Color("#e9d7ad")
const CORD := Color("#dbae71")
const RUST := Color("#994f3e")
const SOCK := Color("#d45150")
const ROCK := Color("#6d8496")
const MOSS := Color("#86b06a")
const SAND := Color("#c07a55")
const ACROSS: int = 12
const UPWARD: int = 7

static var _made: Dictionary[String, Mesh] = {}
var _washing: MeshInstance3D
var _last_load: Array = []
## The middle of the day's sock, while one is out.
var drop_at := Vector3.ZERO
var _thread: MeshInstance3D
var _plate: MeshInstance3D
var _strips: Array[SilkStrip] = []


## A worn stone of `size`. `square` 1 is an egg, less is blockier. Darker at the foot, lighter on top.
static func lump(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color, square: float = 0.6, turn := Basis.IDENTITY) -> void:
	var rings: Array[PackedVector3Array] = []
	var odd: float = at.x * 3.1 + at.z * 1.7 + size.y
	# Every ring has the same outline, so it is worked out once: rooms draw a hundred stones at the first visit.
	var across := PackedFloat64Array()
	var along := PackedFloat64Array()
	var swell := PackedFloat64Array()
	for i: int in ACROSS:
		var angle: float = TAU * i / ACROSS
		across.append(signf(cos(angle)) * pow(absf(cos(angle)), square))
		along.append(signf(sin(angle)) * pow(absf(sin(angle)), square))
		swell.append(1.0 + 0.055 * sin(2.0 * angle + odd))
	for row: int in UPWARD + 1:
		var tall: float = -cos(PI * row / UPWARD)
		var wide: float = pow(sin(PI * row / UPWARD), square) if row % UPWARD else 0.0
		var high: float = signf(tall) * pow(absf(tall), square)
		var ring := PackedVector3Array()
		for i: int in ACROSS:
			var angle: float = TAU * i / ACROSS
			var bump: float = swell[i] + 0.04 * sin(3.0 * angle + odd * 2.0 + row)
			var out := Vector3(across[i], 0, along[i]) * wide * bump
			out.y = high
			ring.append(at + turn * (out * size * 0.5))
		rings.append(ring)
	for row: int in UPWARD:
		st.set_color(tint.darkened(0.16 * (1.0 - row / float(UPWARD - 1))))
		var low: PackedVector3Array = rings[row]
		var top: PackedVector3Array = rings[row + 1]
		for i: int in ACROSS:
			var next: int = (i + 1) % ACROSS
			if row > 0:
				st.add_vertex(low[i])
				st.add_vertex(low[next])
				st.add_vertex(top[next])
			if row < UPWARD - 1:
				st.add_vertex(low[i])
				st.add_vertex(top[next])
				st.add_vertex(top[i])


## The mesh called `called`, drawn by `draw` the first time only: the room is built at every visit.
static func made(parent: Node3D, called: String, draw: Callable) -> MeshInstance3D:
	if not _made.has(called):
		var st: SurfaceTool = UmbraCamp._begin()
		draw.call(st)
		var first: MeshInstance3D = UmbraCamp._finish(parent, st, called)
		_made[called] = first.mesh
		return first
	var part := MeshInstance3D.new()
	part.name = called
	part.mesh = _made[called]
	part.material_override = UmbraCamp._paint
	parent.add_child(part)
	return part


## Makes a part solid, as big as it is drawn.
func _solid(part: MeshInstance3D) -> void:
	var drawn: AABB = part.mesh.get_aabb()
	ClaimPatch.solid(part, drawn.size, drawn.get_center() + Vector3.DOWN * drawn.size.y * 0.5)


## A flat stone in the sun, on two others, worn pale where people will sit. Moss likes the light too.
func bench(at: Vector3) -> void:
	_solid(made(self, "Bench", func(st: SurfaceTool) -> void:
		lump(st, at + Vector3(-0.74, 0.14, -0.96), Vector3(0.86, 0.5, 0.94), ROCK)
		lump(st, at + Vector3(0.7, 0.13, -1.0), Vector3(0.98, 0.5, 0.9), ROCK.lightened(0.08))
		lump(st, at + Vector3(0, 0.45, -0.98), Vector3(2.7, 0.36, 1.2), PALE, 0.62, Basis(Vector3.UP, 0.05))))
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	for i: int in 16:
		var round_it := Vector2.from_angle(i * 2.4) * Vector2(1.75 + 0.12 * (i % 4), 1.05 + 0.1 * (i % 3))
		var size: float = 0.17 + 0.05 * ((i * 5) % 4)
		poses.append(Transform3D(Basis(Vector3.UP, i).scaled(Vector3(size * 1.4, size * 0.7, size * 1.3)), at + Vector3(round_it.x, 0.03, round_it.y - 0.98)))
		tints.append(MOSS.lightened(0.06 * (i % 3)))
	add_child(CupboardCrack.pebbles("Moss", poses, tints))


## Five slits in the back wall. Slice 607 measures them by name. The fourth tugs at a loose thread.
func five_gaps(at: Vector3) -> void:
	for i: int in 5:
		var tall: float = 1.45 + sin(i) * 0.32
		var gap: MeshInstance3D = made(self, "Gap%d" % i, func(st: SurfaceTool) -> void:
			lump(st, Vector3.ZERO, Vector3(0.46, tall + 0.3, 0.26), ROCK.lightened(0.1), 0.85)
			lump(st, Vector3(0, 0, 0.05), Vector3(0.23, tall, 0.26), INK, 1.0))
		gap.position = at + Vector3((i - 2) * 0.92, 0.82, -0.94)
		gap.rotation.z = cos(i * 4) * 0.19
		var strip := SilkStrip.new()  # Slice 607: hung by whoever read this gap.
		strip.name = "Strip%d" % i
		strip.position = gap.position + Vector3(0, 0.4, SilkStrip.PEG_M + 0.1)
		strip.rotation.y = -PI / 2  # Its +X is out of the wall.
		add_child(strip)
		_strips.append(strip)
		if i == 3:
			var thread: MeshInstance3D = made(self, "Thread", func(yarn: SurfaceTool) -> void:
				var last := Vector3.ZERO
				for k: int in range(1, 8):
					var next := Vector3(sin(k * 1.1) * 0.07, -0.012 * k * k, k * 0.1)
					UmbraCamp._tube(yarn, last, next, Vector2.ONE * 0.022, PALE, 5)
					last = next)
			thread.position = gap.position + Vector3(0, -0.08, 0.17)
			_thread = thread
			var tug: Tween = thread.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			tug.tween_property(thread, "rotation:x", -0.42, 1.2)
			tug.tween_property(thread, "rotation:x", 0.1, 2.2)


## Slice 607: over the gap that breathes, once its cave is measured.
func plate(at: Vector3) -> void:
	_plate = made(self, "Plate", func(st: SurfaceTool) -> void: lump(st, Vector3.ZERO, Vector3(1.5, 0.36, 0.12), RUST, 0.35))
	_plate.position = at + Vector3((HillQuests.LUNG - 2) * 0.92, 2.15, -0.5)
	var words: Label3D = ClaimPatch.label(HillQuests.line("plate"), 32, 0.0045)
	words.position.z = 0.08
	_plate.add_child(words)


## Slice 607: called once everything hangs. _ready() is too early: the room is in the tree while it is built.
func follow_quest() -> void:
	GameState.side_changed.connect(refresh)
	refresh()


## What the quest has done to the room so far.
func refresh() -> void:
	_grow()
	var row: Dictionary = GameState.side_state[HillQuests.ID]
	var stage: int = HillQuests.STAGES.find(row.stage)
	var found: bool = stage >= HillQuests.STAGES.find("found")
	var others: int = (1 << HillQuests.GAPS) - 1 - (1 << HillQuests.LUNG)
	_thread.visible = found
	for i: int in _strips.size():
		_strips[i].visible = bool(row.found & (1 << i))
		_strips[i].still = not found or i != HillQuests.LUNG  # Only the gap that breathes moves its strip.
	if found and row.found & others == others:
		_strips[0].visible = false  # There are four strips, so the fifth gap got the first one again.
	_plate.visible = stage >= HillQuests.STAGES.find("measured")


static func _cord(line: float, t: float) -> Vector3:
	var start := Vector3(-15.82, 2.87, -5.8 + line * 1.25)
	var end := Vector3(-3.61 + line * 1.08, 2.73, -8.83)
	return start.lerp(end, t) - Vector3.UP * sin(PI * t) * 0.64


## Three lines waiting for washing, with a few pegs left on them.
func washing_lines() -> void:
	made(self, "WashingLines", func(st: SurfaceTool) -> void:
		for i: int in 3:
			var start := _cord(i, 0)
			var end := _cord(i, 1)
			var last: Vector3 = start
			for k: int in range(1, 13):
				var next: Vector3 = _cord(i, k / 12.0)
				UmbraCamp._tube(st, last, next, Vector2.ONE * 0.031, PALE, 5)
				if (k + i) % 4 == 0 and k < 12:
					lump(st, next + Vector3.DOWN * 0.07, Vector3(0.1, 0.3, 0.1), [SOCK, MOSS, CORD][(k / 4 + i) % 3])
				last = next
			for post: Vector3 in [start, end]:
				UmbraCamp._tube(st, Vector3(post.x, 0, post.z - 0.12), post + Vector3.UP * 0.12, Vector2.ONE * 0.075, RUST)
				lump(st, post + Vector3.UP * 0.14, Vector3(0.24, 0.24, 0.24), CORD, 1.0))


## Pale stone that ran down the wall and set, old hooks in it, and a trough of earth with nothing in it.
func pea_trough(at: Vector3) -> void:
	made(self, "PeaWall", func(st: SurfaceTool) -> void:
		for i: int in 8:
			var x: float = (i - 3.5) * 0.53
			var tall: float = 2.25 + 0.55 * sin(i * 2.3)
			lump(st, at + Vector3(x, tall * 0.5 - 0.1, -1.24 + 0.07 * cos(i * 1.9)), Vector3(0.84, tall, 0.7), PALE.darkened(0.05 * (i % 3)), 0.7)
			lump(st, at + Vector3(x + 0.1, 0.08, -0.98), Vector3(0.78, 0.4, 0.62), PALE.darkened(0.12))
		for i: int in range(-2, 3):
			var hook: Vector3 = at + Vector3(i * 0.68, 1.6 + 0.07 * (i % 2), -0.95)
			lump(st, hook, Vector3(0.22, 0.22, 0.16), RUST, 1.0)
			var bend: Array[Vector3] = [hook, hook + Vector3(0, -0.05, 0.22), hook + Vector3(0, 0.01, 0.32), hook + Vector3(0, 0.15, 0.34)]
			for k: int in 3:
				UmbraCamp._tube(st, bend[k], bend[k + 1], Vector2.ONE * 0.045, RUST, 6))
	_solid(made(self, "PeaTrough", func(st: SurfaceTool) -> void:
		lump(st, at + Vector3(0, 0.27, -0.78), Vector3(3.2, 0.62, 0.66), RUST, 0.35)
		lump(st, at + Vector3(0, 0.5, -0.78), Vector3(2.9, 0.22, 0.44), Color("#4a3330"), 0.4)))


## The rope, the ring of roof it hangs from, and what fell in when the roof went.
func rope(at: Vector3, top: Vector3) -> void:
	made(self, "Skylight", func(st: SurfaceTool) -> void:
		var anchor: Vector3 = top + Vector3(-1.18, 0, -0.46)
		UmbraCamp._tube(st, at + Vector3.UP * 0.14, anchor, Vector2.ONE * 0.064, CORD)
		for i: int in range(1, 10):
			var knot: Vector3 = at.lerp(anchor, i * 0.1)
			UmbraCamp._tube(st, knot, knot + Vector3.UP * 0.13, Vector2.ONE * 0.106, CORD)
		for i: int in 13:
			var turn := Basis(Vector3.UP, -i * TAU / 13)
			var away: float = 1.32 + 0.16 * sin(i * 2.7)
			lump(st, top + turn * Vector3(away, 0.12 * sin(i * 1.9), 0), Vector3(0.95 + 0.4 * sin(i * 1.3), 0.62, 0.86), ROCK.darkened(0.1 * (i % 3)), 0.7, turn))
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	for i: int in 18:
		var size: float = 0.2 + 0.09 * ((i * 7) % 4)
		var spot := Vector2.from_angle(i * 2.4) * sqrt(i / 18.0) * 1.05
		poses.append(Transform3D(Basis(Vector3.UP, i).scaled(Vector3(size * 1.2, size * 0.7, size)), at + Vector3(spot.x, 0.03, spot.y)))
		tints.append(ROCK.lightened(0.08 * (i % 4)))
	add_child(CupboardCrack.pebbles("Fallen", poses, tints))


## One striped sock, lying as it was dropped.
func sock(at: Vector3) -> void:
	_washing = made(self, "Sock", func(st: SurfaceTool) -> void:
		for i: int in 8:
			var from := Vector3(-0.2 + 0.02 * i, 0.11, i * 0.11 - 0.62)
			UmbraCamp._tube(st, at + from, at + from + Vector3(0.02, 0, 0.115), Vector2(0.19, 0.09) * (1.12 if i == 0 else 1.0), PALE if i % 2 else SOCK, 10)
		lump(st, at + Vector3(-0.03, 0.11, 0.34), Vector3(0.44, 0.22, 0.42), SOCK, 0.9)
		for i: int in 3:
			UmbraCamp._tube(st, at + Vector3(0.1 + i * 0.1, 0.11, 0.37), at + Vector3(0.205 + i * 0.1, 0.11, 0.38), Vector2(0.18, 0.09), SOCK if i % 2 else PALE, 10)
		lump(st, at + Vector3(0.47, 0.11, 0.385), Vector3(0.36, 0.22, 0.37), SOCK, 0.9))


## The way back to the farm: a dark crack between two boulders, with red sand blown in through it.
func crack(at: Vector3) -> void:
	made(self, "Crack", func(st: SurfaceTool) -> void:
		lump(st, at + Vector3(0, 0.3, 0.12), Vector3(1.3, 0.95, 0.7), INK, 0.8)
		for side: int in [-1, 1]:
			lump(st, at + Vector3(side * 0.95, 0.4, 0.1), Vector3(0.95, 1.3 - side * 0.35, 0.95), ROCK, 0.7, Basis(Vector3.BACK, side * 0.16))
			lump(st, at + Vector3(side * 1.5, 0.16, 0.0), Vector3(0.7, 0.6, 0.7), ROCK.darkened(0.1), 0.8)
		lump(st, at + Vector3(0.1, 0.0, -0.8), Vector3(1.9, 0.14, 2.0), SAND, 1.0))

# The rock and its hooks are shared by all farms. Only these two meshes belong to this visit.
var _vines: MeshInstance3D
var _strings: MeshInstance3D
var _age: int = -1
var _pick: String = ""
var _day: int
var _sway: float = 0.0

func _process(delta: float) -> void:
	if _day != GameClock.get_day_index():
		_grow()
	if _age > 0:
		_sway += delta
		_vines.rotation.x = 0.0 if GameSettings.reduced_effects() else 0.022 * sin(_sway * 1.7)

func _grow() -> void:
	var row: Dictionary = GameState.side_state[PeasQuest.ID]
	_day = GameClock.get_day_index()
	if _age == PeasQuest.age(row) and _pick == row.pick:
		return
	_age = PeasQuest.age(row)
	_pick = row.pick
	if is_instance_valid(_vines):
		_vines.free()
		_strings.free()
	if _age < 0:
		return
	var foot: Vector3 = WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.CELLS.pea_wall) + Vector3(0, 0.597, -0.71)
	var cord := RoundKit.new()
	for i: int in range(-2, 3):
		cord.rod(Vector3(i * 0.65, 0, 0), Vector3(i * 0.68, 0.96 + 0.07 * (i % 2), 0.045), 0.012, PALE, 5)
	_strings = _plant_mesh("Strings", cord, foot)
	var kit := RoundKit.new()
	var all_in: bool = _pick == "all"
	var count: int = PeasQuest.LEFT if all_in else PeasQuest.SOME
	if _age > 0:
		count = PeasQuest.UP_OF_THIRTY if all_in else PeasQuest.UP_OF_SOME
	var gap: int = 0 if all_in else PeasQuest.UP_OF_THIRTY - PeasQuest.UP_OF_SOME
	var span: int = count + gap - 1
	for i: int in count:
		# Leave the middle string bare. The neighbours still grow shoulder to shoulder.
		var slot: int = i if i < count / 2 else i + gap
		var x: float = (float(slot) / span - 0.5) * 2.66
		var p := Vector3(x, 0, 0.058 if i % 2 else -0.053)
		if _age == 0:
			kit.ball(Vector3(0.14, 0.093, 0.13), Color("#814733"), p, Vector3.ZERO, 7)
		else:
			_climber(kit, p, i)
	_vines = _plant_mesh("PeaPlants", kit, foot)

func _plant_mesh(label: String, kit: RoundKit, foot: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = kit.mesh()
	part.position = foot
	add_child(part)
	return part

func _climber(kit: RoundKit, p: Vector3, i: int) -> void:
	var tint := Color("#308450").lerp(Color("#a3d84b"), 0.48 + 0.45 * sin(i * 7.4))
	if _age < PeasQuest.DAYS:
		var h: float = _age * 0.16 + 0.045 * sin(i)
		var end: Vector3 = p + Vector3(0.062, h - 0.058, 0.025)
		kit.tube([p, p + Vector3(-0.024, h, 0), end], 0.022, tint, 5)
		kit.ball(Vector3(0.096, 0.063, 0.074), tint.lightened(0.2), end, Vector3.ZERO, 6)
		return
	var top := Vector3(p.x * 1.06, 1.14 + 0.12 * sin(i * 2), p.z + 0.112)
	var mid: Vector3 = p.lerp(top, 0.5) + Vector3(0.035 * cos(i), 0, 0.043)
	kit.tube([p, mid, top], 0.018, tint, 4)
	for j: int in 5:
		var side: int = 1 if (i + j) % 2 else -1
		var leaf: Vector3 = p.lerp(top, (j + 0.53) / 5) + Vector3(side * 0.065, 0, 0.043)
		kit.ball(Vector3(0.245, 0.172, 0.082), tint.lightened(0.04 * j), leaf, Vector3(-26, 0, side * 36), 10)
	if i % 4 == 1:
		var curl: Array[Vector3] = [top]
		for n: int in 11:
			var a: float = n * 0.71
			curl.append(top + Vector3(0.083 + sin(a) * 0.069, 0.086 - cos(a) * 0.064, n * 0.01))
		kit.tube(curl, 0.012, tint, 4, 0.4)
	if i % 5 == 0:
		for j: int in 3:
			var a: float = j * TAU / 3
			kit.ball(Vector3.ONE * 0.093, Color("#fff9dc"), top + Vector3(cos(a) * 0.044, sin(a) * 0.044, 0.083), Vector3.ZERO, 6)
	elif i % 4 == 2:
		kit.tube([mid, mid + Vector3(0.08, -0.097, 0.15), mid + Vector3(0.06, -0.25, 0.2)], 0.052, Color("#bbdf56"), 6, 0.48)


# Peg numbers on the back and front cords. Leave the old pegs and knots clear.
const RAIL: Array[Vector2] = [Vector2(0, 0.76), Vector2(0, 2.14), Vector2(2, 0.93), Vector2(2, 2.52),
	Vector2(2, 6.92), Vector2(2, 8.12), Vector2(2, 9.35), Vector2(2, 11.06)]
const WOOL: Array[Color] = [Color("#ffbf26"), Color("#639848"), Color("#297bcc"), Color("#fff0cf"),
	Color("#a957bf"), Color("#8493aa"), Color("#ff87a3"), SOCK]
const TRIM: Array[Color] = [RUST, Color("#cbff70"), Color.WHITE, Color("#559ee3"),
	Color("#ffbe77"), INK, Color("#fff275"), PALE]


func laundry(farm: Node) -> void:
	var found: Array = farm.odd_socks.found
	var place := AiringCupboard.slot(farm)
	var load_key: Array = [farm.world_seed, found.duplicate(), place]
	if _last_load == load_key:
		return
	_last_load = load_key
	var kit := RoundKit.new()
	for i: int in RAIL.size():
		if AiringCupboard.halves(found, AiringCupboard.PAIRS[i]) != 2:
			continue
		var line: float = RAIL[i].x
		for side: int in [-1, 1]:
			var t: float = (RAIL[i].y + side * (0.32 if line == 0 else 0.26)) / 12.0
			var at := _cord(line, t)
			kit.frame = RoundKit.pose(at, Vector3(0, 22, side * 4))
			_knit(kit, i)
	if place >= 0:
		var next: String = AiringCupboard.order(farm.world_seed)[found.size()]
		var foot := WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.SLOTS[place])
		var index := AiringCupboard.PAIRS.find(next.get_slice("_", 0))
		var drop := Vector3(-0.14 if index == 4 else -0.46, 0.16, -0.46)
		kit.frame = RoundKit.pose(foot + drop, Vector3(-90, 34, 0)).scaled_local(Vector3(1.45, 1.45, 0.85))
		_knit(kit, index)
		drop_at = kit.frame * Vector3(0.1 if index != 4 else -0.1, -0.36, 0)
	# Keep the original floor sock and every new stitch in its single draw.
	var extra := kit.mesh()
	if extra == null:
		_washing.mesh = _made["Sock"]
	elif "striped" in found:
		_washing.mesh = extra
	else:
		var both := SurfaceTool.new()
		both.create_from(_made["Sock"], 0)
		both.index()
		both.append_from(extra, 0, Transform3D.IDENTITY)
		_washing.mesh = both.commit()


static func _knit(kit: RoundKit, i: int) -> void:
	var base := WOOL[i]
	var trim := TRIM[i]
	var left: int = -1 if i == 4 else 1
	if i == 6:
		kit.frame = kit.frame.scaled_local(Vector3.ONE * 0.76)
	var stripe: Color = trim if i in [0, 6, 7] else base
	kit.lathe([Vector2(0, -0.76), Vector2(0.17, -0.65), Vector2(0.17, -0.5), Vector2(0.17, -0.41),
		Vector2(0.17, -0.31), Vector2(0.17, -0.22), Vector2(0.17, -0.13), Vector2(0.21, -0.1),
		Vector2(0.21, 0), Vector2(0.16, 0.04), Vector2(0, 0.04)],
		[base, base, trim if i in [4, 7] else base, base, stripe, base, trim, trim, trim, trim], Vector3.ZERO, Vector3.ZERO, 10)
	kit.ball(Vector3(0.54, 0.36, 0.35), base, Vector3(left * 0.09, -0.65, 0), Vector3.ZERO, 10)
	kit.ball(Vector3(0.33, 0.35, 0.35), trim if i in [1, 3, 4, 6] else base, Vector3(left * 0.31, -0.65, 0), Vector3.ZERO, 10)
	if i == 2:
		for j: int in 11:
			kit.ball(Vector3(0.084, 0.084, 0.06), trim, Vector3(0.1 * (j % 3 - 1), -0.21 - floorf(j / 3.0) * 0.125, 0.15), Vector3.ZERO, 6)
