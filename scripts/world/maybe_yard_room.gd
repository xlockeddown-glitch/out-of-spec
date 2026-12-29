class_name MaybeYardRoom
extends Node3D
## The Test Yard as it is drawn (slice 604): where its things stand, the walls' heights, the
## patched roof and the light that falls through its holes. The roof and the tall walls stay on
## the two far sides, so nothing comes between the camera and a player. Numbers are [PLACEHOLDER].

const WALL_M: float = 2.2
const RIM_M: float = 0.35
const GATE_RIM_M: float = 0.12
const ROOF_M: float = 3.95
const TARPS: Array[Color] = [Color("#c9705a"), Color("#d8b25c"), Color("#5f86ad")]
const PANE := Color(0.78, 0.92, 0.9, 0.4)
## Which way the late sun shines.
const SUN := Vector3(0.55, -0.8, 0.4)
const TARP_CUTS: int = 6  ## Stripes in a tarpaulin, and folds along each.
const BULBS: Array[Color] = [Color("#ffb35c"), Color("#ff7f6e"), Color("#8fe0b0"), Color("#8fc4ff"), Color("#ffe27a")]
## A tall wall or a roof over a cell would hide a player who stands on one of these from it.
const BEHIND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(-2, -2)]


## The cloud: it swings on its string, unless effects are reduced.
class Sway extends Node3D:
	var _s: float = 0.0

	func _process(delta: float) -> void:
		_s = 0.0 if GameSettings.reduced_effects() else fmod(_s + delta, TAU * 10.0)
		rotation = Vector3(sin(_s * 0.7) * 0.05, sin(_s * 0.3) * 0.3, sin(_s * 0.9) * 0.09)


## Where the clouds hang: the first on the oven's string, the second beside it, clear of the awning.
const CLOUDS_AT: Array[Vector3] = [Vector3(-13.0, 3.78, -3.0), Vector3(-11.5, 3.3, -4.5)]
var _clouds: Array[Node3D] = []
var _sky := Vector2i(-1, -1)  ## Whether they are white, and how many.
static var _pane: StandardMaterial3D
static var _scenery: PackedScene
static var _stripes: Array[ArrayMesh] = []  ## One tarp's cloth, shared by all while the roof is built.


var _tray: Node3D
var _top: Node3D
var _crumbs: Node3D
var _stage: String = ""
var _flight: float = 1.0
const LAND := Vector3(-2.4, RIM_M, 2.6)

func _tea() -> void:
	var stage: String = TrayQuest.stage_now()
	var slow: bool = stage == "braked"
	_top.get_node("Blur").visible = not slow
	_top.get_node("Spokes").visible = slow
	_tray.get_node("Lamp/Face/Dial").text = str(TrayQuest.LAMP_SECOND if stage in ["doubled", "named", "braked"] else TrayQuest.LAMP_FIRST)
	_crumbs.visible = stage in ["thrown", "still", "doubled", "named"]
	# Only a live first look throws it. A visitor sees where it landed.
	if _stage == "asked" and stage == "thrown" and not GameSettings.reduced_effects():
		_flight = 0.0
	elif not _crumbs.visible:
		_flight = 1.0
	_stage = stage
	set_process(slow or _flight < 1.0)
	_process(0.0)

func _process(delta: float) -> void:
	if _stage == "braked":
		_top.rotate_y(TAU * delta / 60.0)
		return
	if _flight < 1.0:
		_flight = 1.0 if GameSettings.reduced_effects() else minf(1.0, _flight + delta / 0.9)
	if _flight == 1.0:
		_crumbs.position = LAND
		set_process(false)
	else:
		var at := Vector3(0, 1.1, -0.63).lerp(LAND, _flight)
		_crumbs.position = at + Vector3.UP * 5.0 * _flight * (1.0 - _flight)


const AT_TABLE := Vector3(9.86, 0.92, -10.12)
const ASIDE := Vector3(10.56, 0.9, -10.12)
var _guest: PlushSpider
var _web: Node3D
var _move: Tween
var _sitting_out: bool = false

func _soup() -> void:
	var stage: String = SoupQuest.stage_now()
	_web.visible = stage == "served"
	var away: bool = stage in ["refused", "read", "known", "set"]
	var live: bool = _guest.visible and stage != "" and away != _sitting_out
	_guest.visible = stage != ""
	if _guest.position != Vector3.ZERO and away == _sitting_out:
		return
	_sitting_out = away
	var seat: Vector3 = ASIDE if away else AT_TABLE
	var yaw: float = PI / 4.0 if away else -3.0 * PI / 4.0
	if _move != null:
		_move.kill()
	if live and not GameSettings.reduced_effects():
		_move = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_move.tween_property(_guest, "position", seat, 0.42)
		_move.tween_property(_guest, "rotation:y", yaw, 0.42)
	else:
		_guest.position = seat
		_guest.rotation.y = yaw


func build(scene: WalkAreaScene) -> void:
	name = "MaybeYardRoom"
	add_child(_fixed_scenery(scene.area))
	_tray = MaybeYardProps.tea_tray()
	_tray.position = Vector3(-5.5, 0, 9.8)
	add_child(_tray)
	_top = _tray.get_node("Pedestal/Top")
	_crumbs = _tray.get_node("Crumbs")
	_tea()
	GameState.side_changed.connect(_tea)
	_guest = PlushSpider.make("orbital_silk_spinner", PlushLooks.Form.YOUNG)
	_guest.scale = Vector3.ONE * 0.86
	_guest.visible = false
	add_child(_guest)
	_web = MaybeYardProps.review()
	add_child(_web)
	_soup()
	GameState.side_changed.connect(_soup)
	_weather()
	GameState.side_changed.connect(_weather)
	DipTest.put_in(self, scene)
	var phone := YardQuests.PhoneLine.new()
	phone.scene = scene
	add_child(phone)
	var steam := MaybeShed.Puffs.new()
	steam.name = "Steam"
	steam.position = Vector3(15.3, 0.9, -1.5)  # Clear of the sign behind the tub.
	for puff: Vector3 in [Vector3(-0.35, 0, 0.15), Vector3(0.25, 0.1, -0.2), Vector3(0.05, 0, 0.35), Vector3(-0.1, 0.15, -0.35), Vector3(0.4, 0, 0.2)]:
		steam.add_puff(puff, Color("#f2f5f4"))
	add_child(steam)
	_lights()


## The clouds that hang here now. While the storm is out with a player, its string is empty.
func _weather() -> void:
	var row: Dictionary = YardQuests.row_now()
	var white: bool = row.stage in ["baked", "settled"]
	var count: int = 0 if row.stage in StormCloud.OUT else 2 if white and not StormCloud.over_dome() else 1
	var sky := Vector2i(int(white), count)
	if sky == _sky:
		return
	_sky = sky
	for at: int in _clouds.size():
		remove_child(_clouds[at])
		_clouds[at].queue_free()
	_clouds.clear()
	for at: int in count:
		var cloud := Sway.new()
		cloud.name = "Sway" if at == 0 else "Sway2"
		cloud.position = CLOUDS_AT[at]
		# The second one is the storm, back and white: only it still frowns.
		var drawn: Node3D = StormCloud.made(white, at == 1 or not white, at == 0)
		drawn.position.y = -StormCloud.MIDDLE_M
		cloud.add_child(drawn)
		add_child(cloud)
		_clouds.append(cloud)


## Keep the merged art and collision shapes for the next visit.
static func _fixed_scenery(area: WalkArea) -> Node3D:
	if _scenery != null:
		return _scenery.instantiate() as Node3D
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	for prop: Array in props():
		var node: Node3D = prop[0]
		node.position = prop[1]
		scenery.add_child(node)
		_join(node)
	_ledges(scenery, area)
	_roof(scenery, area)
	_stripes.clear()
	_bulbs(scenery)
	MaybeRoomArt.lamp_holders(scenery.get_node("Bulbs") as Node3D, area)
	scenery.add_child(MaybeYardFloor.build(SUN))
	for child: Node in scenery.find_children("*", "", true, false):
		child.owner = scenery
	_scenery = PackedScene.new()
	_scenery.pack(scenery)
	return scenery


## Everything that stands still: [node, where].
static func props() -> Array[Array]:
	var out: Array[Array] = [
		[MaybeYardProps.cloud_oven(), Vector3(-13.0, 0, -3.0)],
		[MaybeYardProps.dip_baths(), Vector3(14.4, 0, -2.0)],
		[MaybeYardProps.thimble_stove(), Vector3(8.0, 0, -10.7)],
		[MaybeYardProps.machine_heap(), Vector3(0, 0, 0.8)],
		[MaybeYardProps.scones(), Vector3(-16.5, 0, -2.6)],
		[MaybeYardProps.back_door(), Vector3(-8.0, 0, -10.9)],
		[MaybeYardProps.gate(), Vector3(10.0, 0, 11.0)],
	]
	for id: String in MaybeYardProps.PLANS:
		out.append([MaybeYardProps.plan(id), Vector3(-16.92, 0, (MaybeYard.CELLS[id].y - 6) * WalkArea.CELL_M)])
	return out


## One mesh for what stands still in `node`. What glows keeps its own material.
static func _join(node: Node3D) -> void:
	var apart: Array[Node3D] = []
	for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if (part.material_override as StandardMaterial3D).emission_enabled:
			apart.append(part)
	_kitchen_front(MaybeRoomArt.yard_prop(node, apart))


# The fixed camera never sees the backs or undersides. Like the kitchen, these fixed batches cast no shadows.
static func _kitchen_front(part: MeshInstance3D) -> void:
	var to_camera: Vector3 = (part.get_parent() as Node3D).basis.inverse() * Vector3.ONE
	var arrays: Array = part.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var front := PackedInt32Array()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = vertices[faces[i]]
		var normal: Vector3 = (vertices[faces[i + 2]] - a).cross(vertices[faces[i + 1]] - a)
		if normal.dot(to_camera) > 0.0:
			front.append_array(faces.slice(i, i + 3))
	arrays[Mesh.ARRAY_INDEX] = front
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, part.mesh.surface_get_material(0))
	part.mesh = mesh


## How high the rock stands in a wall cell of the yard; 0 is none at all.
static func rock_top(area: WalkArea, cell: Vector2i) -> float:
	if MaybeYard.TERRACE.has(cell):
		return MaybeYard.TERRACE[cell]
	var beside: bool = false
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var side := cell + Vector2i(x, y)
			beside = beside or area.char_at(side) != WalkArea.WALL or MaybeYard.TERRACE.has(side)
	if not beside:
		return 0.0
	if absi(cell.x - MaybeYard.GATE_CELL.x) <= 1 and cell.y == MaybeYard.GATE_CELL.y + 1:
		return GATE_RIM_M
	var near: Array[Vector2i] = [Vector2i.LEFT, Vector2i.UP]
	for side: Vector2i in near + BEHIND:
		if not area.is_solid(cell + side):
			return RIM_M + 0.08 * posmod(cell.x * 3 + cell.y, 3)
	return WALL_M + 0.2 * posmod(cell.x * 7 + cell.y * 13, 4)


# --- Ledges and roof -------------------------------------------------------------------

## A curb round each pit, and the solid that keeps people out of it.
static func _ledges(parent: Node3D, area: WalkArea) -> void:
	var root := Node3D.new()
	root.name = "Ledges"
	parent.add_child(root)
	for y: int in area.height():
		for x: int in area.width():
			if area.char_at(Vector2i(x, y)) == WalkArea.LEDGE:
				var pit := ledge()
				pit.name = "Pit%d_%d" % [x, y]
				pit.position = area.cell_to_world(Vector2i(x, y))
				root.add_child(pit)
	_join(root)


static func ledge() -> Node3D:
	var pit := Node3D.new()
	for side: float in [-1.0, 1.0]:
		MaybeYardProps.box(pit, Vector3(0, 0.1, side * 0.88), Vector3(1.96, 0.3, 0.2), MaybeYardProps.STEEL)
		MaybeYardProps.box(pit, Vector3(side * 0.88, 0.1, 0), Vector3(0.2, 0.26, 1.96), MaybeYardProps.RUST)
	MaybeYardProps.drum(pit, Vector3(0.2, -0.45, -0.5), 0.16, 0.9, MaybeYardProps.STEEL, Vector3(70, 0, 0))
	MaybeYardProps.solid_box(pit, 1.96, 1.96)
	return pit


## Whether a roof over `cell` hides nobody: along the two far sides, with no floor behind it.
static func roofed(area: WalkArea, cell: Vector2i) -> bool:
	if cell.x < 1 or cell.y < 1 or (cell.x > 2 and cell.y > 2) or cell.x > area.width() - 3 or cell.y > area.height() - 3:
		return false
	for side: Vector2i in BEHIND:
		if not area.is_solid(cell + side):
			return false
	return true


## Sagging striped tarpaulins, framed panes and holes, on crooked beams.
static func _roof(parent: Node3D, area: WalkArea) -> void:
	var root := Node3D.new()
	root.name = "Roof"
	parent.add_child(root)
	if _pane == null:
		_pane = TunnelLook.flat_mat_unique(PANE)
		_pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if not roofed(area, cell):
				continue
			var at: Vector3 = _roof_at(area, cell)
			var kind: int = posmod(x * 5 + y * 3, 7)
			var turn := Vector3(kind * 2.0 - 4.0, kind * 3.0 - 6.0, 5.0 - kind * 2.0)
			if kind < 3:
				_tarp(root, at, turn, TARPS[kind])
			elif kind < 5:
				_window(root, at, turn)
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if roofed(area, cell + along):
					_beam(root, at + Vector3.DOWN * 0.14, _roof_at(area, cell + along) + Vector3.DOWN * 0.14, 0.15, MaybeYardProps.WOOD)
			if area.char_at(cell) == WalkArea.WALL and (x + y) % 3 == 0:
				MaybeYardProps.drum(root, at + Vector3.DOWN * 1.1, 0.1, 2.0, MaybeYardProps.WOOD, Vector3(0, 0, kind * 2.0 - 5.0))
	JoinedParts.clear(root, _pane, "Panes")
	_kitchen_front(JoinedParts.solid(root))  # The shade is MaybeYardFloor's.


## Cloth tied up at its corners: it hangs in the middle, and its stripes hang with it.
static func _tarp(into: Node3D, at: Vector3, turn: Vector3, tint: Color) -> void:
	var cloth := Node3D.new()
	cloth.position = at
	cloth.rotation_degrees = turn
	into.add_child(cloth)
	if _stripes.is_empty():
		_cut_stripes()
	for stripe: int in TARP_CUTS:
		cloth.add_child(TunnelLook.part(_stripes[stripe], Vector3.ZERO, TunnelLook.flat_mat(MaybeYardProps.CREAM if stripe % 2 == 1 else tint)))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		MaybeYardProps.box(cloth, Vector3(corner.x * 0.95, 0.12, corner.y * 0.95), Vector3.ONE * 0.13, MaybeYardProps.WOOD)


static func _cut_stripes() -> void:
	for stripe: int in TARP_CUTS:
		var corners := PackedVector3Array()
		var normals := PackedVector3Array()
		for along: int in TARP_CUTS:
			var quad: Array[Vector3] = [_hang(stripe, along), _hang(stripe + 1, along), _hang(stripe + 1, along + 1), _hang(stripe, along + 1)]
			for corner: int in [0, 1, 2, 0, 2, 3]:
				corners.append(quad[corner])
				normals.append((quad[3] - quad[0]).cross(quad[1] - quad[0]).normalized())
		var made: Array = []
		made.resize(Mesh.ARRAY_MAX)
		made[Mesh.ARRAY_VERTEX] = corners
		made[Mesh.ARRAY_NORMAL] = normals
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
		_stripes.append(mesh)


static func _hang(stripe: int, along: int) -> Vector3:
	var u: float = stripe * 2.0 / TARP_CUTS - 1.0
	var v: float = along * 2.0 / TARP_CUTS - 1.0
	var pull: float = maxf(u * u, v * v)
	return Vector3(u * (1.0 - 0.1 * (1.0 - v * v)), 0.12 * u * u * v * v - 0.3 * (1.0 - pull), v * (1.0 - 0.1 * (1.0 - u * u)))


## An old window laid flat: glass in a wooden frame.
static func _window(into: Node3D, at: Vector3, turn: Vector3) -> void:
	var frame := Node3D.new()
	frame.position = at
	frame.rotation_degrees = turn
	into.add_child(frame)
	MaybeYardProps.box(frame, Vector3.ZERO, Vector3(1.7, 0.04, 1.6), TARPS[0]).material_override = _pane
	for side: float in [-1.0, 0.0, 1.0]:
		var thick: float = 0.07 if side == 0.0 else 0.14
		MaybeYardProps.box(frame, Vector3(0, 0.03, side * 0.8), Vector3(1.84, 0.1, thick), MaybeYardProps.CREAM)
		MaybeYardProps.box(frame, Vector3(side * 0.85, 0.03, 0), Vector3(thick, 0.1, 1.7), MaybeYardProps.CREAM)


static func _roof_at(area: WalkArea, cell: Vector2i) -> Vector3:
	return area.cell_to_world(cell) + Vector3.UP * (ROOF_M + 0.09 * posmod(cell.x * 7 + cell.y * 5, 4))


static func _beam(into: Node3D, from: Vector3, to: Vector3, thick: float, tint: Color) -> void:
	var beam := MaybeYardProps.box(into, (from + to) * 0.5, Vector3(thick, thick, from.distance_to(to) + thick * 0.6), tint)
	beam.basis = Basis.looking_at(to - from)


# --- Light ---------------------------------------------------------------------------

## Colored bulbs on a sagging line over the kitchen.
static func _bulbs(parent: Node3D) -> void:
	var line := Node3D.new()
	line.name = "Bulbs"
	line.position = Vector3(8.0, 0, -10.3)
	parent.add_child(line)
	var last := Vector3.ZERO
	for at: int in 9:
		var t: float = at / 8.0
		var here := Vector3(t * 5.6 - 2.8, 3.1 - 1.8 * t * (1.0 - t), 0)
		if at > 0:
			_beam(line, last, here, 0.03, MaybeYardProps.INK)
		if at % 8 != 0:
			var tint: Color = BULBS[at % 5]
			MaybeYardProps.bead(line, here + Vector3.DOWN * 0.12, Vector3(0.16, 0.2, 0.16), tint).material_override = TunnelLook.glow_mat(tint, 1.6)
		last = here
	_join(line)


## Four lights: the late sun, the bulbs, the cold corner by the cloud, and a glow by the baths.
func _lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "LateSun"
	sun.light_color = Color("#ffcf8a")
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.basis = Basis.looking_at(SUN)
	add_child(sun)
	_lamp("BulbLight", Vector3(8.0, 2.3, -9.6), Color("#ffb878"), 1.2, 6.5)
	_lamp("CloudLight", Vector3(-13.4, 2.6, -1.0), Color("#8fb4ff"), 1.5, 7.0)
	_lamp("BathLight", Vector3(13.5, 2.8, 2.0), Color("#ffd9a8"), 0.7, 8.0)


func _lamp(named: String, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.name = named
	light.position = at
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	add_child(light)
