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
const BULBS: Array[Color] = [Color("#ffb35c"), Color("#ff7f6e"), Color("#8fe0b0"), Color("#8fc4ff"), Color("#ffe27a")]
## A tall wall or a roof over a cell would hide a player who stands on one of these from it.
const BEHIND: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(-2, -2)]


## The cloud: it swings on its string, unless effects are reduced.
class Sway extends Node3D:
	var _s: float = 0.0

	func _process(delta: float) -> void:
		_s = 0.0 if GameSettings.reduced_effects() else fmod(_s + delta, TAU * 10.0)
		rotation = Vector3(sin(_s * 0.7) * 0.05, sin(_s * 0.3) * 0.3, sin(_s * 0.9) * 0.09)


static var _pane: StandardMaterial3D
static var _scenery: PackedScene


func build(scene: WalkAreaScene) -> void:
	name = "MaybeYardRoom"
	add_child(_fixed_scenery(scene.area))
	var cloud := Sway.new()
	cloud.name = "Sway"
	cloud.position = Vector3(-13.0, 3.78, -3.0)
	var drawn := MaybeYardProps.storm_cloud()
	cloud.add_child(drawn)
	add_child(cloud)
	_join(drawn)
	var steam := MaybeShed.Puffs.new()
	steam.name = "Steam"
	steam.position = Vector3(15.6, 0.9, -2.0)
	for puff: Vector3 in [Vector3(-0.3, 0, 0.1), Vector3(0.2, 0.2, -0.2)]:
		steam.add_puff(puff, Color("#f2f5f4"))
	add_child(steam)
	_lights()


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
	_bulbs(scenery)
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
		[MaybeYardProps.tea_tray(), Vector3(-5.0, 0, 10.0)],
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
	JoinedParts.solid(node, apart)


## How high the rock stands in a wall cell of the yard; 0 is none at all.
static func rock_top(area: WalkArea, cell: Vector2i) -> float:
	if MaybeYard.TERRACE.has(cell):
		return MaybeYard.TERRACE[cell]
	var beside: bool = false
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			beside = beside or area.char_at(cell + Vector2i(x, y)) != WalkArea.WALL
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


## Tarpaulin, panes and holes on crooked beams. The sun comes in at the holes.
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
			if kind < 5:
				var turn := Vector3(kind * 2.0 - 4.0, kind * 3.0 - 6.0, 5.0 - kind * 2.0)
				var panel := MaybeYardProps.box(root, at, Vector3(1.9, 0.07, 1.8), TARPS[kind % 3], turn)
				if kind > 2:
					panel.material_override = _pane
				elif kind == 0:
					MaybeYardProps.box(root, at + Vector3(0.2, 0.06, -0.1), Vector3(0.7, 0.05, 0.6), MaybeYardProps.CREAM, turn)
			for along: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				if roofed(area, cell + along):
					_beam(root, at + Vector3.DOWN * 0.14, _roof_at(area, cell + along) + Vector3.DOWN * 0.14, 0.15, MaybeYardProps.WOOD)
			if area.char_at(cell) == WalkArea.WALL and (x + y) % 3 == 0:
				MaybeYardProps.drum(root, at + Vector3.DOWN * 1.1, 0.1, 2.0, MaybeYardProps.WOOD, Vector3(0, 0, kind * 2.0 - 5.0))
	JoinedParts.clear(root, _pane, "Panes")
	JoinedParts.solid(root, []).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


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
			MaybeYardProps.ball(line, here + Vector3.DOWN * 0.12, Vector3(0.16, 0.2, 0.16), tint).material_override = TunnelLook.glow_mat(tint, 1.6)
		last = here
	_join(line)


## Four lights: the late sun, the bulbs, the cold corner by the cloud, and a glow by the baths.
func _lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "LateSun"
	sun.light_color = Color("#ffcf8a")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.basis = Basis.looking_at(Vector3(0.55, -0.8, 0.4))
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
