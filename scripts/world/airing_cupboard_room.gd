class_name AiringCupboardRoom
extends Node3D

const Room: GDScript = preload("res://scripts/world/airing_cupboard.gd")
var _last_color := Color.BLACK
var _light := SpotLight3D.new()
var _beam := StandardMaterial3D.new()
var _dust := StandardMaterial3D.new()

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
	var props := AiringCupboardProps.new()
	add_child(props)
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if not area.is_solid(cell):
				continue
			# The toe of the rock meets the grid solid before the wall rolls up.
			if CrawlGround.AROUND.any(func(d: Vector2i) -> bool: return not area.is_solid(cell + d)):
				var h: float = minf(0.59, rock_top(area, cell) * 0.67)
				props.stone(area.cell_to_world(cell) + Vector3.UP * (h * 0.5 - 0.04), Vector3(2, h, 2), Color("#556d80"))
	_shelf(Vector3(-7.8, 0, 3.0), Vector2(4.1, 3.0), 0.29)
	_shelf(Vector3(8.3, 0, 3.3), Vector2(4.2, 2.74), 0.48)
	var hole: Vector3 = area.cell_to_world(Room.HOLE)
	var top: Vector3 = hole + Vector3(0.52, 7, 0)
	var bench: Vector3 = area.cell_to_world(Room.CELLS.sunbeam_bench)
	props.bench(bench)
	props.five_gaps(area.cell_to_world(Room.CELLS.breathing_gap))
	props.pea_trough(area.cell_to_world(Room.CELLS.pea_wall))
	props.sock(area.cell_to_world(Room.CELLS.sock))
	props.washing_lines()
	props.rope(hole + Vector3(-0.82, 0, -0.45), top)
	var door: Vector3 = area.cell_to_world(Room.EXIT) + Vector3(0, 0.24, 1)
	props.stone(door, Vector3(1.34, 0.57, 0.67), props.INK)
	for side: int in [-1, 1]:
		props.stone(door + Vector3(side * 0.87, 0.14, 0.13), Vector3(0.58, 1.06, 0.48), Color("#8ea2ae")).rotation.z = side * 0.16
	_sun(top, bench + Vector3(0, 0.42, -0.98))

# A broad sloping lip lets a walker climb the ledge from either side.
func _shelf(at: Vector3, radius: Vector2, h: float) -> void:
	var st: SurfaceTool = UmbraCamp._begin()
	var rim: Array[Vector3] = []
	for i: int in 18:
		var p := Vector2.from_angle(i * TAU / 18) * radius * (1 + 0.048 * sin(5 * i))
		rim.append(Vector3(p.x, 0, p.y))
	var up := Vector3.UP * h
	for i: int in rim.size():
		var a: Vector3 = rim[i - 1]
		var b: Vector3 = rim[i]
		var c: Vector3 = a * 0.73 + up
		var d: Vector3 = b * 0.73 + up
		UmbraCamp._tri(st, a, b, c, Color("#708895"))
		UmbraCamp._tri(st, c, b, d, Color("#80999e"))
		UmbraCamp._tri(st, up, c, d, Color("#91a9aa"))
	var shelf: MeshInstance3D = UmbraCamp._finish(self, st, "Ledge%d" % roundi(h * 100))
	shelf.position = at
	shelf.create_trimesh_collision()

func _sun(top: Vector3, end: Vector3) -> void:
	var axis: Vector3 = top - end
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.73
	shaft.bottom_radius = 1.64
	shaft.height = axis.length()
	shaft.cap_top = false
	shaft.cap_bottom = false
	_beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for paint: StandardMaterial3D in [_beam, _dust]:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var rays: MeshInstance3D = TunnelLook.part(shaft, top.lerp(end, 0.5), _beam)
	rays.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rays)
	var st: SurfaceTool = UmbraCamp._begin()
	for i: int in 54:
		var p: Vector3 = end.lerp(top, i / 55.0) + Vector3(sin(i * 12), cos(i * 7), sin(i * 3)) * 0.55
		UmbraCamp._tube(st, p, p + Vector3.UP * 0.037, Vector2.ONE * 0.024, Color.WHITE, 4)
	UmbraCamp._finish(self, st, "Dust").material_override = _dust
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
	_beam.albedo_color = Color(color, 0.14 if day else 0.09)
	_dust.albedo_color = color
