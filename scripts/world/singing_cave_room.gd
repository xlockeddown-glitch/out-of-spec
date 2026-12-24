class_name SingingCaveRoom
extends Node3D
## What stands in the singing cave (slice 462): flat faces of crystal that sing when somebody
## passes, three stones in knitted cozies, and six curtains laced shut with green wool. An
## opened curtain shows what was behind it. Nana's own is only drawn once she is found, so
## nothing in here gives her away. The faces are drawn where SingingCave.crystals() says they
## are, which is what the echoes are worked out from. Sizes and tints are [PLACEHOLDER].

const ROCK := Color("#9a6a62")
const ROCK_SHADE := Color("#7d5358")
const ROCK_DARK := Color("#3b2733")
const CRYSTALS: Array[Color] = [Color("#b79be8"), Color("#8fc4ec"), Color("#e6a2cf")]
const WOOD := Color("#935435")
const STEEL := Color("#9fb0b4")
const BRASS := Color("#d8a540")
const CREAM := Color("#fff0ce")
const INK := Color("#453443")
const LACE := Color("#5f9a6a")
const WOOL := Color("#c2577a")
const TEA := Color("#8a5a2c")
const LAMP := Color("#ffca81")
## Each curtain's cloth and what is knitted on it. The pattern tells them apart, not the color.
const CLOTHS: Array[Color] = [Color("#7fb3d0"), Color("#f0e2c0"), Color("#c56a5c"), Color("#6f7fb8"), Color("#b9a68c"), Color("#f0c9cf")]
const WALL_M: float = 3.1
const RIM_M: float = 0.45
const REST_GLOW: float = 0.35
const RUNG_GLOW: float = 1.8
const FADE_PER_S: float = 1.6
## A walker this near a crystal sets it going.
const PASS_M: float = 1.9
const TURN_RATE: float = 5.0

var sounds := SingingCaveSounds.new()
var nana: NpcFigure
var _scene: WalkAreaScene
var _nooks: Array[Node3D] = []
var _into: Node3D = self
var _glows: Array[StandardMaterial3D] = []
var _spots: Array[Vector3] = []
var _ringing: Dictionary[int, bool] = {}
var _rung: Array[float] = []
var _shown: String = ""


func build(scene: WalkAreaScene) -> void:
	name = "SingingCaveRoom"
	_scene = scene
	add_child(sounds)
	_rocks()
	_gallery()
	_crystals()
	for stone: int in SingingCave.STONES.size():
		_stone(stone)
	for nook: int in SingingCave.NOOKS.size():
		var piece := Node3D.new()
		piece.name = "Nook%d" % nook
		var face := Vector2(SingingCave.faces(nook))
		piece.position = scene.area.cell_to_world(SingingCave.NOOKS[nook]) + Vector3(face.x, 0, face.y) * WalkArea.CELL_M * 0.5
		piece.rotation.y = atan2(face.x, face.y)
		add_child(piece)
		_nooks.append(piece)
	for at: Vector3 in [scene.area.cell_to_world(SingingCave.HATCH) + Vector3(0, 2.4, -1), Vector3(-9, 2.8, -4), Vector3(8, 2.8, -4)]:
		var light := OmniLight3D.new()
		light.position = at
		light.light_color = LAMP
		light.light_energy = 1.1
		light.omni_range = 11.0
		add_child(light)
	GameState.second_changed.connect(_refresh)
	_refresh()


# --- What the key does ------------------------------------------------------------

static func _hint(said: String) -> String:
	return "[%s] %s" % [Controls.prompt(&"interact"), said]


static func stone_hint(stone: int) -> String:
	return _hint(EchoCase.line("hint_stone") % EchoCase.stone_name(stone))


static func nook_hint(nook: int) -> String:
	var state: Dictionary = EchoCase.of(GameState.second_state)
	if int(state.found) == nook:
		return _hint(EchoCase.line("hint_table" if bool(state.met) else "hint_tea"))
	if (state.looked as Array).any(func(at: Variant) -> bool: return int(at) == nook):
		return _hint(EchoCase.line("hint_find"))
	return _hint(EchoCase.line("hint_curtain") % EchoCase.nook_name(nook))


# --- Pieces -----------------------------------------------------------------------

func _part(mesh: Mesh, at: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(mesh, at, TunnelLook.flat_mat(tint), turn_deg)
	_into.add_child(part)
	return part


func _box(at: Vector3, size: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _part(CuteLook.box_mesh(size) if CuteLook.enabled() else TunnelLook.box(size), at, tint, turn_deg)


## A ball in the cute look, a block in the classic one.
func _lump(at: Vector3, size: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if not CuteLook.enabled():
		return _box(at, size * 0.86, tint, turn_deg)
	var part: MeshInstance3D = _part(TunnelLook.sphere(0.5), at, tint, turn_deg)
	part.scale = size
	return part


static func _wobble(cell: Vector2i) -> float:
	return float(posmod(cell.x * 7 + cell.y * 13, 5)) / 4.0


## How high the rock of a cell stands in the cute look (CrawlGround), as _rocks has it.
static func rock_top(cell: Vector2i) -> float:
	var far: Vector2i = SingingCave.SIZE - Vector2i.ONE
	if (cell.y == 0 or cell.x == 0) and cell.y != far.y:
		return WALL_M + _wobble(cell) * 0.7
	if cell.y == far.y or cell.x == far.x or cell.y == 0 or cell.x == 0:
		return RIM_M if absi(cell.x - SingingCave.HATCH.x) > 1 or cell.y != far.y else 0.12
	return 1.7 + _wobble(cell) * 0.3


## Two tall walls at the back, two low rims toward the camera, and the pillars.
func _rocks() -> void:
	var far: Vector2i = SingingCave.SIZE - Vector2i.ONE
	for y: int in SingingCave.SIZE.y:
		for x: int in SingingCave.SIZE.x:
			var cell := Vector2i(x, y)
			if not SingingCave.rock(cell):
				continue
			var at: Vector3 = _scene.area.cell_to_world(cell)
			var tint: Color = ROCK if (x + y) % 2 == 0 else ROCK_SHADE
			if cell in SingingCave.NOOKS:
				_nook_rock(cell, at, ROCK.lightened(0.2) if CuteLook.enabled() else tint)
			elif CuteLook.enabled():
				continue  # CrawlGround's rock.
			elif y == 0 or x == 0:
				if y == far.y:
					_block(at, RIM_M, tint)
				else:
					_block(at, WALL_M + _wobble(cell) * 0.7, tint)
			elif y == far.y or x == far.x:
				_block(at, RIM_M if absi(x - SingingCave.HATCH.x) > 1 or y != far.y else 0.12, tint)
			else:
				_block(at, 1.7 + _wobble(cell) * 0.3, tint)
	# The way out, with daylight on the step.
	var door: Vector3 = _scene.area.cell_to_world(Vector2i(SingingCave.HATCH.x, far.y))
	_box(door + Vector3(0, 0.14, 0), Vector3(1.9, 0.06, 1.9), CREAM)
	for side: float in [-1.35, 1.35]:
		_lump(door + Vector3(side, 0.3, 0), Vector3(1.1, 0.9, 1.4), ROCK)
	# Small stones along the back walls, out of the way.
	for spot: Vector3 in [Vector3(-14.4, 0.12, -9.4), Vector3(-1.2, 0.1, -9.5), Vector3(6.2, 0.12, -9.4), Vector3(-14.5, 0.1, 1.2), Vector3(13.9, 0.14, -9.2)]:
		_lump(spot, Vector3(0.6, 0.4, 0.5), ROCK_SHADE)


func _block(at: Vector3, tall: float, tint: Color) -> void:
	_box(at + Vector3.UP * tall * 0.5, Vector3(WalkArea.CELL_M, tall, WalkArea.CELL_M), tint)


## A hole in the wall: its back, its sides, and the rock over it.
func _nook_rock(cell: Vector2i, at: Vector3, tint: Color) -> void:
	var into: Vector3 = Vector3(0, 0, -1) if cell.y == 0 else Vector3(-1, 0, 0)
	var along := Vector3(into.z, 0, into.x).abs()
	var tall: float = WALL_M + _wobble(cell) * 0.7
	_box(at + Vector3.UP * (tall + 2.4) * 0.5, Vector3(WalkArea.CELL_M, tall - 2.4, WalkArea.CELL_M), tint)
	_box(at + Vector3(0, 1.25, 0) + into * 0.95, along * 2.0 + into.abs() * 0.1 + Vector3.UP * 2.5, ROCK_DARK)
	_box(at + Vector3(0, 0.02, 0), Vector3(2, 0.04, 2), ROCK_SHADE)
	if CuteLook.enabled():  # The rock beside it leans back, so the hole has sides of its own.
		for side: float in [-1.0, 1.0]:
			_box(at + along * side + Vector3.UP * tall * 0.5, along * 0.24 + into.abs() * 2.0 + Vector3.UP * tall, tint)


## Every face of crystal, a pane to a cell with a few points growing at its foot. A pane has a
## glow of its own, so it can light up when it sings.
func _crystals() -> void:
	for face: Dictionary in SingingCave.crystals():
		var from: Vector2i = face.from
		var to: Vector2i = face.to
		var step: Vector2i = (to - from).sign()
		var cell: Vector2i = from
		while true:
			_pane(cell, face.way)
			if cell == to:
				break
			cell += step


func _pane(cell: Vector2i, way: Vector2i) -> void:
	var index: int = _spots.size()
	var out := Vector3(way.x, 0, way.y)
	var along := Vector3(way.y, 0, way.x).abs()
	var at: Vector3 = _scene.area.cell_to_world(cell) + out * WalkArea.CELL_M * 0.5
	var low: bool = way == Vector2i.UP and cell.y == SingingCave.SIZE.y - 1 or way == Vector2i.LEFT and cell.x == SingingCave.SIZE.x - 1
	var tall: float = 0.55 if low else 1.4 if cell.x > 0 and cell.y > 0 else 2.1 + _wobble(cell) * 0.5
	var glow: StandardMaterial3D = TunnelLook.glow_mat(CRYSTALS[index % CRYSTALS.size()], REST_GLOW, false)
	glow.albedo_color = CRYSTALS[index % CRYSTALS.size()].darkened(0.15)
	glow.roughness = 0.25
	var pane: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(along * 1.86 + out.abs() * 0.12 + Vector3.UP * tall), at + out * 0.03 + Vector3.UP * (tall * 0.5 + 0.05), glow)
	add_child(pane)
	for point: int in 3:
		var shard := CylinderMesh.new()
		shard.top_radius = 0.0
		shard.bottom_radius = 0.13 + 0.03 * ((index + point) % 3)
		shard.height = (0.5 if low else 0.75) + 0.2 * ((index * 2 + point) % 3)
		shard.radial_segments = 6
		var lean := Vector3(out.z, 0, -out.x) * 12.0
		add_child(TunnelLook.part(shard, at + out * 0.2 + along * (point - 1) * 0.62 + Vector3.UP * shard.height * 0.5, glow, lean))
	_glows.append(glow)
	_spots.append(at)
	_rung.append(0.0)


## A listening stone, in the cozy she knitted for it.
func _stone(stone: int) -> void:
	var at: Vector3 = _scene.area.cell_to_world(SingingCave.STONES[stone]) + Vector3(-0.75, 0, -0.75)
	var cozy: Color = EchoCase.COZIES[stone]
	_lump(at + Vector3.UP * 0.5, Vector3(0.95, 1.2, 0.95), STEEL)
	_part(TunnelLook.cylinder(0.52, 0.5), at + Vector3.UP * 0.42, cozy)
	for row: float in [0.2, 0.64]:
		_part(TunnelLook.cylinder(0.545, 0.08), at + Vector3.UP * row, CREAM)
	_lump(at + Vector3(0, 1.16, 0), Vector3(0.24, 0.24, 0.24), cozy)
	for dot: int in stone + 1:  # one, two or three bobbles, for anybody who can't tell the colors
		_lump(at + Vector3(0.38, 0.44, 0.38) + Vector3(0.17, 0, -0.17) * (dot - stone * 0.5), Vector3(0.17, 0.17, 0.17), CREAM)
	_box(at + Vector3(0.75, 0.012, 0.75), Vector3(1.3, 0.024, 1.3), cozy.darkened(0.1), Vector3(0, 45, 0))
	_box(at + Vector3(0.75, 0.02, 0.75), Vector3(1.0, 0.024, 1.0), CREAM, Vector3(0, 45, 0))


# --- The curtains -----------------------------------------------------------------

func _refresh() -> void:
	var state: Dictionary = EchoCase.of(GameState.second_state)
	var stamp: String = str([state.looked, state.found, state.met])
	if stamp == _shown:
		return
	_shown = stamp
	nana = null
	for nook: int in _nooks.size():
		var piece: Node3D = _nooks[nook]
		for old: Node in piece.get_children():
			piece.remove_child(old)
			old.queue_free()
		_into = piece
		var home: bool = int(state.found) == nook
		var opened: bool = home or (state.looked as Array).any(func(at: Variant) -> bool: return int(at) == nook)
		_curtain(nook, opened)
		if home:
			_tea_table(bool(state.met))
		elif opened:
			_find(nook)
		if opened:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(0, 1.9, -0.3)
			lamp.light_color = LAMP
			lamp.light_energy = 1.3 if home else 0.7
			lamp.omni_range = 4.0
			piece.add_child(lamp)
		var spot: Array = _scene._interactions.get("echo_nook:%d" % nook, [])
		if not spot.is_empty():
			(spot[1] as Clickable).hint = nook_hint(nook)
	_into = self


## In a nook's own space the room is toward +Z and the opening is 2 m wide.
func _curtain(nook: int, opened: bool) -> void:
	var cloth: Color = CLOTHS[nook]
	_box(Vector3(0, 2.42, 0.06), Vector3(2.1, 0.12, 0.12), WOOD)
	if opened:
		for side: float in [-0.84, 0.84]:
			_box(Vector3(side, 1.3, 0.04), Vector3(0.32, 2.1, 0.16), cloth)
			_box(Vector3(side, 1.1, 0.05), Vector3(0.36, 0.1, 0.2), LACE)
		return
	for side: float in [-0.49, 0.49]:
		_box(Vector3(side, 1.24, 0.02), Vector3(0.95, 2.26, 0.08), cloth)
	for row: int in 4:  # the laces, crossed, with a bow
		for lean: float in [-32.0, 32.0]:
			_box(Vector3(0, 0.55 + row * 0.42, 0.09), Vector3(0.42, 0.045, 0.03), LACE, Vector3(0, 0, lean))
	for side: float in [-0.13, 0.13]:
		_lump(Vector3(side, 0.32, 0.12), Vector3(0.24, 0.15, 0.08), LACE, Vector3(0, 0, side * 130.0))
	for side: float in [-0.58, 0.58]:
		_pattern(nook, side)


## What is knitted on one half of a curtain, round the line x = `mid`.
func _pattern(nook: int, mid: float) -> void:
	match nook:
		0:  # ducks
			for row: float in [0.6, 1.25, 1.9]:
				_lump(Vector3(mid, row, 0.09), Vector3(0.36, 0.22, 0.08), BRASS)
				_lump(Vector3(mid + 0.15, row + 0.17, 0.09), Vector3(0.17, 0.17, 0.08), BRASS)
				_box(Vector3(mid + 0.26, row + 0.16, 0.09), Vector3(0.09, 0.05, 0.05), Color("#e07a3c"))
		1:  # stripes
			for row: int in 5:
				_box(Vector3(mid * 0.86, 0.35 + row * 0.45, 0.07), Vector3(0.9, 0.2, 0.04), Color("#4f8f8a"))
		2:  # bobbles
			for row: int in 4:
				for side: float in [-0.17, 0.17]:
					_lump(Vector3(mid + side, 0.45 + row * 0.5 + (0.12 if side > 0 else 0.0), 0.1), Vector3(0.2, 0.2, 0.16), CREAM)
		3:  # zigzags
			for row: int in 4:
				for side: float in [-0.13, 0.13]:
					_box(Vector3(mid + side, 0.45 + row * 0.5, 0.08), Vector3(0.36, 0.09, 0.04), BRASS, Vector3(0, 0, 40.0 * signf(side)))
		5:  # hearts
			for row: float in [0.6, 1.25, 1.9]:
				for side: float in [-0.08, 0.08]:
					_lump(Vector3(mid + side, row + 0.06, 0.09), Vector3(0.2, 0.2, 0.08), Color("#c9404f"))
				_box(Vector3(mid, row - 0.01, 0.09), Vector3(0.19, 0.19, 0.06), Color("#c9404f"), Vector3(0, 0, 45))


func _note(at: Vector3) -> void:
	_box(at, Vector3(0.34, 0.24, 0.02), CREAM, Vector3(-14, 0, 5))
	for row: int in 2:
		_box(at + Vector3(0, 0.04 - row * 0.08, 0.015), Vector3(0.22, 0.025, 0.015), INK, Vector3(-14, 0, 5))


## The odd things she left behind the other curtains.
func _find(nook: int) -> void:
	match nook:
		0:  # an empty tin
			_box(Vector3(0, 0.3, -0.55), Vector3(1.0, 0.6, 0.6), WOOD)
			_part(TunnelLook.cylinder(0.3, 0.34), Vector3(-0.1, 0.77, -0.5), Color("#c9404f"))
			_part(TunnelLook.cylinder(0.24, 0.02), Vector3(-0.1, 0.945, -0.5), INK)
			_part(TunnelLook.cylinder(0.31, 0.05), Vector3(0.36, 0.86, -0.32), BRASS, Vector3(70, 0, -20))
		1:  # one long mitten
			_box(Vector3(0, 1.95, -0.6), Vector3(0.12, 0.12, 0.3), WOOD)
			_box(Vector3(0, 1.4, -0.45), Vector3(0.34, 1.0, 0.14), WOOL)
			_lump(Vector3(0, 0.82, -0.45), Vector3(0.42, 0.5, 0.18), WOOL)
			_lump(Vector3(0.25, 1.0, -0.45), Vector3(0.2, 0.32, 0.14), WOOL, Vector3(0, 0, -35))
			_box(Vector3(0, 1.86, -0.44), Vector3(0.4, 0.14, 0.17), CREAM)
		2:  # a mirror and a comb
			_part(TunnelLook.cylinder(0.42, 0.06), Vector3(0, 1.45, -0.72), BRASS, Vector3(90, 0, 0))
			_part(TunnelLook.cylinder(0.35, 0.07), Vector3(0, 1.45, -0.71), Color("#cfe6ee"), Vector3(90, 0, 0))
			_box(Vector3(0, 0.35, -0.55), Vector3(1.0, 0.7, 0.5), WOOD)
			_box(Vector3(-0.2, 0.74, -0.42), Vector3(0.4, 0.05, 0.12), WOOL)
			_note(Vector3(0.28, 0.86, -0.4))
		3:  # a rock in a scarf
			_lump(Vector3(0, 0.55, -0.5), Vector3(0.95, 1.15, 0.8), ROCK)
			_part(TunnelLook.cylinder(0.46, 0.16), Vector3(0, 0.62, -0.5), LACE)
			_box(Vector3(0.2, 0.36, -0.06), Vector3(0.2, 0.5, 0.06), LACE, Vector3(0, 0, 8))
			_note(Vector3(-0.3, 0.25, 0.0))
		4:  # the wet paint sign
			_box(Vector3(0, 0.6, -0.5), Vector3(0.1, 1.2, 0.1), WOOD)
			_box(Vector3(0, 1.3, -0.42), Vector3(1.0, 0.6, 0.08), CREAM)
			var sign := TunnelLook.label("WET\nPAINT", Vector3(0, 1.3, -0.36), INK)
			sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			sign.outline_size = 0
			sign.font_size = 48
			sign.pixel_size = 0.0045
			_into.add_child(sign)
		5:  # Ballast's chair, folded
			for side: float in [-0.26, 0.26]:
				_box(Vector3(side, 0.7, -0.5), Vector3(0.06, 1.35, 0.06), WOOD, Vector3(-14, 0, 0))
			_box(Vector3(0, 1.1, -0.6), Vector3(0.56, 0.36, 0.06), Color("#4f79a6"), Vector3(-14, 0, 0))
			_box(Vector3(0, 0.55, -0.42), Vector3(0.56, 0.42, 0.06), Color("#4f79a6"), Vector3(-14, 0, 0))
			_note(Vector3(0, 1.08, -0.48))


## The kettle, the folding table and four cups, and Nana Bea until she goes home.
func _tea_table(gone: bool) -> void:
	var at := Vector3(0.4, 0, 0.22)  # out past the curtain, or its right half hides the cups
	_part(TunnelLook.cylinder(0.46, 0.05), at + Vector3.UP * 0.62, WOOD)
	for side: float in [-1.0, 1.0]:
		_box(at + Vector3(side * 0.02, 0.31, 0), Vector3(0.05, 0.72, 0.05), WOOD, Vector3(0, 45, side * 28.0))
	_lump(at + Vector3(0, 0.8, -0.08), Vector3(0.34, 0.32, 0.34), Color("#5a86a8"))
	_part(TunnelLook.cylinder(0.025, 0.2), at + Vector3(0.2, 0.84, -0.08), Color("#5a86a8"), Vector3(0, 0, -50))
	_lump(at + Vector3(0, 0.98, -0.08), Vector3(0.08, 0.08, 0.08), BRASS)
	for cup: int in 4:
		var spot: Vector3 = at + Vector3(0.33, 0.7, 0).rotated(Vector3.UP, -0.35 + cup * 1.27 + PI)
		_part(TunnelLook.cylinder(0.075, 0.11), spot, CREAM)
		if not gone:
			_part(TunnelLook.cylinder(0.06, 0.012), spot + Vector3.UP * 0.055, TEA)
	if gone:
		_note(at + Vector3(0.08, 0.78, 0.24))
		return
	var steam := MaybeShed.Puffs.new()
	steam.position = at + Vector3(0.28, 0.98, -0.08)
	steam.scale = Vector3.ONE * 0.3
	for puff: int in 3:
		steam.add_puff(Vector3.ZERO, CREAM)
	_into.add_child(steam)
	nana = NpcFigure.make(EchoCase.NANA)
	nana.position = Vector3(-0.36, 0, -0.3)
	nana.rotation.y = PI
	_into.add_child(nana)
	var tag := nana.get_node("NameTag") as Label3D
	tag.pixel_size = 0.01
	tag.position.y = 1.62
	tag.no_depth_test = true  # her curtain hangs in front of both ends of it
	(nana.get_node("MoodIcon") as Node3D).visible = false


# --- Singing ----------------------------------------------------------------------

func _process(delta: float) -> void:
	var walkers: Array[Vector3] = [_scene.walker.global_position]
	for friend: Node3D in _scene.friends.values():
		walkers.append(friend.global_position)
	var calm: bool = GameSettings.reduced_effects()
	for index: int in _spots.size():
		var near: bool = false
		for at: Vector3 in walkers:
			near = near or at.distance_to(_spots[index]) < PASS_M
		if near and not _ringing.has(index):
			_ringing[index] = true
			_rung[index] = 1.0
			sounds.chime(index, SingingCaveSounds.SOFT)
		elif not near:
			_ringing.erase(index)
		if _rung[index] > 0.0:
			_rung[index] = maxf(0.0, _rung[index] - delta * FADE_PER_S)
			_glows[index].emission_energy_multiplier = REST_GLOW if calm else lerpf(REST_GLOW, RUNG_GLOW, _rung[index])
	if nana != null:
		var best := Vector3.INF
		for at: Vector3 in walkers:
			if at.distance_to(nana.global_position) < best.distance_to(nana.global_position):
				best = at
		var offset: Vector3 = nana.global_position - best
		if Vector2(offset.x, offset.z).length() > 0.1:
			nana.global_rotation.y = lerp_angle(nana.global_rotation.y, atan2(offset.x, offset.z), 1.0 - exp(-TURN_RATE * delta))

func _gallery() -> void:
	var props := MaybeYardProps._group(self, "GalleryEntrance")
	_into = props
	var door: Vector3 = _scene.area.cell_to_world(LowerGallery.PILLAR)
	var at: Vector3 = door + Vector3(-1.12, 0.8, 0)
	for i: int in 2:
		MaybeYardProps.drum(props, at + Vector3.RIGHT * i * 0.04, 0.87 - i * 0.11, 0.07, BRASS if i == 0 else ROCK_DARK, Vector3(0, 0, 90))
	_box(door + Vector3(-0.45, 0.05, 0), Vector3(1.25, 0.35, 1.12), WOOD, Vector3(0, 0, 15))
	var cloth := _box(at + Vector3.RIGHT * 0.14, Vector3(0.12, 1.74, 1.56), WOOL)
	var closed := _scene._click(door, _hint(GalleryQuests.line("shut")), _scene._toast.bind(GalleryQuests.line("shut")), "gallery:cloth", true)
	var refresh_door := func() -> void:
		closed.enabled = not LowerGallery.is_open(GameState)
		closed.collision_layer = 8 if closed.enabled else 0
		cloth.visible = closed.enabled
		_scene.refresh()
	GameState.side_changed.connect(refresh_door)
	refresh_door.call()
	var set_at: Vector3 = _scene.area.cell_to_world(LowerGallery.RADIO)
	_box(set_at + Vector3.UP * 0.31, Vector3(1.11, 0.71, 0.9), WOOD)
	_box(set_at + Vector3.UP * 0.96, Vector3(0.98, 0.61, 0.58), INK)
	_box(set_at + Vector3(0.35, 1.47, 0), Vector3(0.05, 0.52, 0.05), BRASS)
	for x: float in [-0.23, 0.23]:
		MaybeYardProps.drum(props, set_at + Vector3(x, 0.96, 0.31), 0.15, 0.07, LAMP, Vector3(90, 0, 0))
	_into = self
	var set_click := _scene._click(set_at, _hint(GalleryQuests.line("radio")), _radio, "gallery:radio", true)
	# No bigger than the radio: the usual box would hide the ramp behind it from the mouse.
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 1.35, 0.95)
	var shape := set_click.get_child(0) as CollisionShape3D
	shape.shape = box
	shape.position.y = box.size.y / 2 - set_click.position.y

func _radio() -> void:
	if not GameState.quest_state.has(GalleryQuests.ID):
		_scene._toast(GalleryQuests.line("idle"))
	else:
		SideCardUI.open_for(self, GalleryQuests.ID, GalleryQuests.card.bind("radio"))
