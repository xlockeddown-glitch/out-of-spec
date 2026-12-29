class_name AiringCupboardRoom
extends Node3D
## The Airing Cupboard's walls, ledges and light (slice 606): cool and still, with one warm beam in it.

const Room: GDScript = preload("res://scripts/world/airing_cupboard.gd")
const Art := preload("res://scripts/world/airing_cupboard_art.gd")
const Trim := preload("res://scripts/world/cupboard_trim.gd")
const STONE := Color("#4f6579")
const STONE_PALE := Color("#7d93a2")
const LEDGE_LOW := Color("#5a6675")
const LEDGE_TOP := Color("#8d9a9b")
var props := AiringCupboardProps.new()
var _last_color := Color.BLACK
var _light := SpotLight3D.new()
var _beam := StandardMaterial3D.new()
var _dust := StandardMaterial3D.new()


## How high the wall stands over `cell`: low toward the camera, so nobody walks behind it unseen.
static func rock_top(area: WalkArea, cell: Vector2i) -> float:
	var rise: float = SingingCaveRoom._wobble(cell)
	if cell.x == 7 and cell.y in [5, 6]:
		return 2.1 + rise
	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP, Vector2i(-1, -1)]:
		if not area.is_solid(cell + side):
			return 0.52 + rise * 0.36
	return 2.75 + rise * 1.15


func build(area: WalkArea) -> void:
	name = "AiringCupboard"
	add_child(props)
	_rubble(area)
	_shelf(Vector3(-7.8, 0, 3.0), Vector2(4.1, 3.0), 0.29)
	_shelf(Vector3(8.3, 0, 3.3), Vector2(4.2, 2.74), 0.48)
	var hole: Vector3 = area.cell_to_world(Room.HOLE)
	var top: Vector3 = hole + Vector3(0.52, 7, 0)
	var bench: Vector3 = area.cell_to_world(Room.CELLS.sunbeam_bench)
	props.bench(bench)
	props.five_gaps(area.cell_to_world(Room.CELLS.breathing_gap))
	props.pea_trough(area.cell_to_world(Room.CELLS.pea_wall))
	props.sock(area.cell_to_world(Room.CELLS.sock))
	RoundKit.node(props, "WashingLines", "cupboard_lines", Art.washing_lines.bind(area, top))
	props.plate(area.cell_to_world(Room.CELLS.breathing_gap))
	RoundKit.node(props, "Trim", "cupboard_trim", Trim.finish.bind(area))
	RoundKit.node(props._plate, "PlateRim", "plate_rim", Trim.plate)
	props.follow_quest()
	props.rope(hole + Vector3(-0.82, 0, -0.45), top)
	props.crack(area.cell_to_world(Room.EXIT) + Vector3(0, 0, 1))
	_sun(top, bench + Vector3(0, 0.42, -0.98))


## Stones along the foot of the walls, where the grid stops a walker before the wall rolls up.
func _rubble(area: WalkArea) -> void:
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if not area.is_solid(cell):
				continue
			var tall: float = minf(0.8, rock_top(area, cell) * 0.75)
			for side: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if area.is_solid(cell + side):
					continue
				var out := Vector3(side.x, 0, side.y)
				for i: int in 4:
					var pick: float = absf(sin(x * 12.7 + y * 7.3 + i * 4.1 + side.x * 2.0 + side.y))
					var size := Vector3(0.62 + 0.4 * pick, tall * (0.6 + 0.6 * pick), 0.62 + 0.3 * pick)
					var along: Vector3 = out.cross(Vector3.UP) * (i - 1.5) * 0.5
					poses.append(Transform3D(Basis.looking_at(out).rotated(Vector3.UP, 0.3 * sin(i * 5 + x)) * Basis.from_scale(size),
							area.cell_to_world(cell) + out * (1.04 - size.z * 0.5) + along + Vector3.UP * size.y * 0.22))
					tints.append(STONE.lerp(STONE_PALE, pick))
	add_child(CupboardCrack.pebbles("Rubble", poses, tints))


## A low swell of worn rock. Its sides are gentle enough to walk up all round.
func _shelf(at: Vector3, radius: Vector2, h: float) -> void:
	var shelf: MeshInstance3D = AiringCupboardProps.made(self, "Ledge%d" % roundi(h * 100), func(st: SurfaceTool) -> void:
		var rings: Array[PackedVector3Array] = []
		var steps: Array[Vector2] = [Vector2(1.08, -0.06), Vector2(0.97, h * 0.3), Vector2(0.86, h * 0.72), Vector2(0.75, h * 0.94), Vector2(0.52, h), Vector2(0.26, h)]
		for step: Vector2 in steps:
			var ring := PackedVector3Array()
			for i: int in 32:
				var angle: float = i * TAU / 32
				var lobes: float = 1.0 + 0.08 * sin(2.0 * angle + at.x) + 0.07 * sin(3.0 * angle + 1.0) + 0.03 * sin(7.0 * angle)
				var flat: Vector2 = Vector2.from_angle(angle) * radius * lobes * step.x
				ring.append(Vector3(flat.x, step.y + (0.02 * sin(flat.x * 2.6 + flat.y * 1.9) if step.x < 0.9 else 0.0), flat.y))
			rings.append(ring)
		var top := Vector3.UP * h
		for level: int in rings.size():
			for i: int in 32:
				var next: int = (i + 1) % 32
				# A pale worn edge, and a top that is near the floor's own color, or it reads as a pool.
				var tint: Color = LEDGE_LOW.lerp(LEDGE_TOP, [0.0, 0.45, 1.0, 0.8, 0.62, 0.55][level]).lightened(0.08 * absf(sin(i * 0.8 + level * 1.7)) if level < 4 else 0.0)
				var a: Vector3 = rings[level][i]
				var b: Vector3 = rings[level][next]
				if level == rings.size() - 1:
					UmbraCamp._tri(st, top, a, b, tint)
					continue
				UmbraCamp._tri(st, a, b, rings[level + 1][next], tint)
				UmbraCamp._tri(st, a, rings[level + 1][next], rings[level + 1][i], tint))
	shelf.position = at
	shelf.create_trimesh_collision()
	var poses: Array[Transform3D] = []
	var tints: Array[Color] = []
	for i: int in 13:
		var size: float = 0.16 + 0.07 * ((i * 7) % 5)
		var spot: Vector2 = Vector2.from_angle(at.x + i * 0.21 + (2.6 if i % 2 else 0.0)) * radius * (0.98 if i % 3 else 0.7)
		poses.append(Transform3D(Basis(Vector3.UP, i).scaled(Vector3(size * 1.2, size * 0.7, size)), at + Vector3(spot.x, h if i % 3 == 0 else h * 0.25, spot.y)))
		tints.append(STONE.lerp(STONE_PALE, (i % 4) / 3.0))
	add_child(CupboardCrack.pebbles("LooseStones", poses, tints))


func _sun(top: Vector3, end: Vector3) -> void:
	var axis: Vector3 = top - end
	_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for paint: StandardMaterial3D in [_beam, _dust]:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Beams inside beams, so the edge is soft.
	for i: int in 5:
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.78 - i * 0.13
		shaft.bottom_radius = 1.7 - i * 0.27
		shaft.height = axis.length()
		shaft.rings = 1
		shaft.radial_segments = 24
		shaft.cap_top = false
		shaft.cap_bottom = false
		var rays: MeshInstance3D = TunnelLook.part(shaft, top.lerp(end, 0.5), _beam)
		rays.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
		rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rays)
	var dust: MeshInstance3D = AiringCupboardProps.made(self, "Dust", func(st: SurfaceTool) -> void:
		for i: int in 54:
			var p: Vector3 = end.lerp(top, i / 55.0) + Vector3(sin(i * 12), cos(i * 7), sin(i * 3)) * 0.55
			UmbraCamp._tube(st, p, p + Vector3.UP * 0.037, Vector2.ONE * 0.024, Color.WHITE, 4))
	dust.material_override = _dust
	add_child(_light)
	_light.position = top
	_light.look_at(end)
	_light.spot_range = axis.length() + 4
	_light.spot_angle = 14
	_light.spot_attenuation = 0.3
	_process(0)


func _process(_delta: float) -> void:
	var hour: float = GameClock.get_hour()
	var day: bool = hour > DataManager.get_number(&"day_night", "dawn_hour", 4.5) and hour < DataManager.get_number(&"day_night", "dusk_hour", 19.5)
	var color := Color("#ffdf95") if day else Color("#99cfff")
	if _last_color == color:
		return
	_last_color = color
	_light.light_color = color
	_light.light_energy = 22.0 if day else 10.0
	_beam.albedo_color = Color(color, 0.055 if day else 0.04)
	_dust.albedo_color = color
