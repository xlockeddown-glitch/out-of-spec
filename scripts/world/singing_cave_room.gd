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
	return _part(CuteLook.box_mesh(size), at, tint, turn_deg)


## A ball, stretched to its size.
func _lump(at: Vector3, size: Vector3, tint: Color, turn_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = _part(TunnelLook.sphere(0.5), at, tint, turn_deg)
	part.scale = size
	return part


static func _wobble(cell: Vector2i) -> float:
	return float(posmod(cell.x * 7 + cell.y * 13, 5)) / 4.0


## How high the rock of a cell stands (CrawlGround draws it): two tall walls at the back, two low rims toward the
## camera, and the pillars.
static func rock_top(cell: Vector2i) -> float:
	var far: Vector2i = SingingCave.SIZE - Vector2i.ONE
	if (cell.y == 0 or cell.x == 0) and cell.y != far.y:
		return WALL_M + _wobble(cell) * 0.7
	if cell.y == far.y or cell.x == far.x or cell.y == 0 or cell.x == 0:
		return RIM_M if absi(cell.x - SingingCave.HATCH.x) > 1 or cell.y != far.y else 0.12
	return 1.7 + _wobble(cell) * 0.3


## The rock round the curtains' holes, the way out and a few stones. CrawlGround draws the rest of the rock.
func _rocks() -> void:
	for cell: Vector2i in SingingCave.NOOKS:
		_nook_rock(cell, _scene.area.cell_to_world(cell), ROCK.lightened(0.2))
	var group := MaybeYardProps._group(self, "WayOutAndStones")
	# The way out, with daylight on the step.
	var door: Vector3 = _scene.area.cell_to_world(Vector2i(SingingCave.HATCH.x, SingingCave.SIZE.y - 1))
	_put_art(group, SingingCaveArt.way_out_mesh(), "WayOut", door)
	# Small stones along the back walls, out of the way.
	var spots: Array[Vector3] = [Vector3(-14.4, 0.0, -9.4), Vector3(-1.2, 0.0, -9.5), Vector3(6.2, 0.0, -9.4), Vector3(-14.5, 0.0, 1.2), Vector3(13.9, 0.0, -9.2)]
	for idx: int in spots.size():
		_put_art(group, SingingCaveArt.small_stone_cluster_mesh(idx), "SmallStone%d" % idx, spots[idx])


## A hole in the wall: its back, its sides, and the rock over it.
func _nook_rock(cell: Vector2i, at: Vector3, tint: Color) -> void:
	var into: Vector3 = Vector3(0, 0, -1) if cell.y == 0 else Vector3(-1, 0, 0)
	var along := Vector3(into.z, 0, into.x).abs()
	var tall: float = WALL_M + _wobble(cell) * 0.7
	_box(at + Vector3.UP * (tall + 2.4) * 0.5, Vector3(WalkArea.CELL_M, tall - 2.4, WalkArea.CELL_M), tint)
	_box(at + Vector3(0, 1.25, 0) + into * 0.95, along * 2.0 + into.abs() * 0.1 + Vector3.UP * 2.5, ROCK_DARK)
	_box(at + Vector3(0, 0.02, 0), Vector3(2, 0.04, 2), ROCK_SHADE)
	# The rock beside it leans back, so the hole has sides of its own.
	for side: float in [-1.0, 1.0]:
		_box(at + along * side + Vector3.UP * tall * 0.5, along * 0.24 + into.abs() * 2.0 + Vector3.UP * tall, tint)


func _put_art(parent: Node3D, mesh: ArrayMesh, node_name: String, at: Vector3 = Vector3.ZERO, turn_y: float = 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = at
	node.rotation.y = turn_y
	parent.add_child(node)
	return node


## Every face of crystal, a cluster of faceted spires seated in a rocky foot.
## Each cluster keeps a glow of its own, so it can light up when it sings.
func _crystals() -> void:
	var group := MaybeYardProps._group(self, "Crystals")
	for face: Dictionary in SingingCave.crystals():
		var from: Vector2i = face.from
		var to: Vector2i = face.to
		var step: Vector2i = (to - from).sign()
		var cell: Vector2i = from
		while true:
			_pane(cell, face.way, group)
			if cell == to:
				break
			cell += step


func _pane(cell: Vector2i, way: Vector2i, group: Node3D = self) -> void:
	var index: int = _spots.size()
	var out := Vector3(way.x, 0, way.y)
	var at: Vector3 = _scene.area.cell_to_world(cell) + out * WalkArea.CELL_M * 0.5
	var low: bool = way == Vector2i.UP and cell.y == SingingCave.SIZE.y - 1 or way == Vector2i.LEFT and cell.x == SingingCave.SIZE.x - 1
	var tier: int = 0 if low else (1 if cell.x > 0 and cell.y > 0 else 2)
	var variant: int = posmod(cell.x * 3 + cell.y * 5 + index, 5)
	var tint: Color = CRYSTALS[index % CRYSTALS.size()]
	var glow := StandardMaterial3D.new()
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.albedo_color = tint
	glow.roughness = 0.22
	glow.emission_enabled = true
	glow.emission = tint
	glow.emission_energy_multiplier = REST_GLOW
	var yaw_jit: float = deg_to_rad(float(posmod(index * 19 + cell.x * 7 + cell.y * 13, 37) - 18))
	var yaw: float = atan2(out.x, out.z) + yaw_jit
	var s_xz: float = 0.86 + float(posmod(index * 11 + cell.x * 5, 7)) * 0.045
	var s_y: float = (0.88 + float(posmod(index * 17 + cell.y * 3, 5)) * 0.04) if tier == 0 else (0.82 + float(posmod(index * 17 + cell.y * 3, 7)) * 0.055)
	var cluster := _put_art(group, SingingCaveArt.crystal_cluster_mesh(tier, variant), "Crystal%d" % index, at, yaw)
	cluster.scale = Vector3(s_xz, s_y, s_xz)
	cluster.material_override = glow
	var foot := _put_art(group, SingingCaveArt.crystal_foot_mesh(tier, variant), "CrystalFoot%d" % index, at, yaw)
	foot.scale = Vector3(s_xz, 1.0, s_xz)
	_glows.append(glow)
	_spots.append(at)
	_rung.append(0.0)


## A listening stone, in the cozy she knitted for it.
func _stone(stone: int) -> void:
	var group: Node3D = get_node_or_null("ListeningStones") as Node3D
	if group == null:
		group = MaybeYardProps._group(self, "ListeningStones")
	var at: Vector3 = _scene.area.cell_to_world(SingingCave.STONES[stone]) + Vector3(-0.75, 0, -0.75)
	var cozy: Color = EchoCase.COZIES[stone]
	_put_art(group, SingingCaveArt.listening_stone_mesh(stone, cozy), "Stone%d" % stone, at)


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
	_put_art(_into, SingingCaveArt.curtain_mesh(nook, opened, CLOTHS[nook]), "Curtain")


func _note(at: Vector3) -> void:
	_put_art(_into, SingingCaveArt.note_mesh(), "Note", at)


## The odd things she left behind the other curtains.
func _find(nook: int) -> void:
	_put_art(_into, SingingCaveArt.find_mesh(nook), "Find%d" % nook)
	match nook:
		2:
			_note(Vector3(0.28, 0.84, -0.40))
		3:
			_note(Vector3(-0.30, 0.24, 0.02))
		4:
			var sign := TunnelLook.label("WET\nPAINT", Vector3(0, 1.3, -0.36), Color("#2e222e"))
			sign.modulate = Color("#2e222e")
			sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			sign.outline_size = 0
			sign.font_size = 52
			sign.pixel_size = 0.0046
			_into.add_child(sign)
		5:
			_note(Vector3(0, 1.08, -0.48))


## The kettle, the folding table and four cups, and Nana Bea until she goes home.
func _tea_table(gone: bool) -> void:
	var at := Vector3(0.4, 0, 0.22)  # out past the curtain, or its right half hides the cups
	_put_art(_into, SingingCaveArt.tea_table_mesh(not gone), "TeaTable", at)
	if gone:
		_note(at + Vector3(0.08, 0.78, 0.24))
		return
	var steam := MaybeShed.Puffs.new()
	steam.position = at + Vector3(-0.21, 0.96, 0.11)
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
	_put_art(props, SingingCaveArt.gallery_door_frame_mesh(), "GalleryDoorFrame", door)
	var cloth := _put_art(props, SingingCaveArt.gallery_cloth_mesh(), "GalleryCloth", at + Vector3.RIGHT * 0.14)
	var closed := _scene._click(door, _hint(GalleryQuests.line("shut")), _scene._toast.bind(GalleryQuests.line("shut")), "gallery:cloth", true)
	var refresh_door := func() -> void:
		closed.enabled = not LowerGallery.is_open(GameState)
		closed.collision_layer = 8 if closed.enabled else 0
		cloth.visible = closed.enabled
		_scene.refresh()
	GameState.side_changed.connect(refresh_door)
	refresh_door.call()
	var set_at: Vector3 = _scene.area.cell_to_world(LowerGallery.RADIO)
	_put_art(props, SingingCaveArt.radio_mesh(), "GalleryRadio", set_at)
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
