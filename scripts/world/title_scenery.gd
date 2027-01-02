class_name TitleScenery
extends CanvasLayer
## What stands behind the title's paper: the farm as the lamps come on, with the dome, the tractor, a few
## ripe rows and Mika, Timo and Tuss. Built from the farm's own models, so there is no picture to load.
## It is on a layer of its own under the menu, so a menu that is made larger on a phone leaves it alone.
## Only a picture: it takes no input. Every size, place and color is a [PLACEHOLDER].

## Where the three stand: on the ground (x, z), and how far each is turned to the middle.
const PLACES: Dictionary[String, Vector3] = { "mika": Vector3(-1.55, 1.5, 0.3), "timo": Vector3(0.1, 2.0, 0.05), "tuss": Vector3(1.7, 1.45, -0.25) }
const DOME := Vector2(4.2, -12.0)
const DOME_TURN: float = -0.3
const DOME_SCALE: float = 0.2
const MODEL_SCALE: float = 0.1
const TRACTOR := Vector2(-5.4, -6.0)
## The rows: where the nearest left plant is, and how far apart the plants are.
const ROWS := Vector2(-2.3, -3.0)
const ROW_STEP := Vector2(1.15, -1.25)
const ROW_COUNT := Vector2i(4, 3)
## Small things beside the path: the model, where, how far turned.
const THINGS: Array[Array] = [
	["pot_tree", 6.4, -2.2, 0.0], ["flower_mound", 7.4, 0.9, 0.4], ["flower_a", 3.5, 1.2, 0.0], ["flower_b", -3.0, 0.9, 1.0],
	["grass_a", 4.3, 0.2, 0.0], ["bush_a", 7.6, -3.6, 0.6], ["watering_can", -2.7, 2.2, -0.5], ["basket", -3.4, -0.6, 0.3],
	["low_fence", 5.8, 0.4, 0.2], ["pebbles_a", 2.6, 2.9, 0.0], ["flower_b", 5.0, 1.6, 2.0], ["wind_spinner", 2.6, -3.4, 0.3],
	["grass_b", -5.6, 2.4, 0.0], ["bush_b", -10.8, -5.6, 0.0], ["sapling", -9.0, -7.0, 0.0],
]
const SKY: Array[Color] = [Color("#6F6BB0"), Color("#B184BE"), Color("#F0A3A6"), Color("#FFD3A1")]
const SKY_AT: Array[float] = [0.0, 0.34, 0.62, 0.8]
const HILLS: Array[Color] = [Color("#C588A8"), Color("#AD7196")]
const MOON := Color("#FFF1D6")
const GROUND := Color("#D9926F")
const GROUND_LOW := Color("#BD7462")
const PATH := Color("#F0C598")
const SOIL := Color("#8A5147")
const AIR := Color("#C9B2E8")
const SUN := Color("#FFD2A0")
const LAMP := Color("#FFC46B")
## One of the three jumps now and then, this long apart.
const CHEER_S: float = 7.0

## The part of the window the menu leaves free: the three stand in the middle of it. On a phone that is
## less, and the picture shows more around them.
const FREE: float = 0.64
const FREE_PHONE: float = 0.35
const FOV: float = 30.0
const FOV_PHONE: float = 42.0

var _camera: Camera3D
var _people: Array[WalkerModel] = []
var _next_s: float = 1.2
var _turn: int = 1


func _init() -> void:
	layer = -1
	name = "Scenery"


func _ready() -> void:
	var sky := Dusk.new()
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.handle_input_locally = false
	holder.add_child(view)
	_light(view)
	_camera = Camera3D.new()
	view.add_child(_camera)
	_camera.look_at_from_position(Vector3(0.0, 2.5, 11.5), Vector3(0.0, 1.75, 0.0))
	view.add_child(_ground())
	_put(view, "geodesic_lab", DOME_SCALE, DOME, DOME_TURN)
	_put(view, "tractor", MODEL_SCALE, TRACTOR, 2.5)
	for x: int in ROW_COUNT.x:
		for z: int in ROW_COUNT.y:
			_put(view, "crop_stage_3" if (x + z) % 3 > 0 else "crop_stage_2", MODEL_SCALE, ROWS + ROW_STEP * Vector2(x, z), x * 1.3 + z)
	for thing: Array in THINGS:
		_put(view, "cute_fill_" + thing[0], 1.0, Vector2(thing[1], thing[2]), thing[3])
	for hero: String in HeroBody.ids():
		if not PLACES.has(hero):
			continue
		var walker := WalkerModel.new("", hero)
		var at: Vector3 = PLACES[hero]
		walker.position = Vector3(at.x, height(Vector2(at.x, at.y)), at.y)
		walker.rotation.y = PI + at.z
		view.add_child(walker)
		_people.append(walker)
	get_viewport().size_changed.connect(_frame)
	_frame()


## Moves the picture sideways, so the three stand beside the menu and not behind it.
func _frame() -> void:
	if not is_inside_tree():
		return  # the menu has just been left
	var room: Vector2 = get_viewport().get_visible_rect().size
	var small: bool = PhoneZoom.is_small()
	_camera.fov = FOV_PHONE if small else FOV
	var wide: float = 2.0 * 10.0 * tan(deg_to_rad(_camera.fov * 0.5)) * room.x / maxf(1.0, room.y)
	_camera.h_offset = wide * (0.5 - (FREE_PHONE if small else FREE) * 0.5)


func _process(delta: float) -> void:
	if _people.is_empty() or GameSettings.reduced_effects():
		return
	_next_s -= delta
	if _next_s <= 0.0:
		_next_s = CHEER_S
		_people[_turn % _people.size()].cheer()
		_turn += 1


static func _light(view: SubViewport) -> void:
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = AIR
	air.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = air
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26, 48, 0)
	sun.light_color = SUN
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32.0
	sun.shadow_blur = CuteLook.SHADOW_BLUR
	view.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(DOME.x - 1.5, 2.0, DOME.y + 8.5)
	lamp.light_color = LAMP
	lamp.light_energy = 1.6
	lamp.omni_range = 6.0
	view.add_child(lamp)


## How high the ground is: soft rises with a level middle, where the three stand.
static func height(at: Vector2) -> float:
	var wave: float = sin(at.x * 0.55 + 1.0) * 0.16 + sin(at.y * 0.7 + at.x * 0.25) * 0.13
	return wave * smoothstep(2.5, 7.0, at.length()) + 0.05 * sin(at.x * 2.1) * sin(at.y * 1.7)


## The ground is one sheet with real rises in it, a lighter path to the dome and dark soil under the rows.
static func _ground() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const HALF := Vector2i(64, 44)
	const STEP: float = 0.5
	for z: int in range(-HALF.y, 18):
		for x: int in range(-HALF.x, HALF.x + 1):
			var at := Vector2(x, z) * STEP
			tool.set_color(_color(at))
			tool.add_vertex(Vector3(at.x, height(at) + _furrow(at), at.y))
	var wide: int = HALF.x * 2 + 1
	for z: int in HALF.y + 17:
		for x: int in wide - 1:
			var i: int = z * wide + x
			for corner: int in [i, i + 1, i + wide, i + 1, i + wide + 1, i + wide]:
				tool.add_index(corner)
	tool.generate_normals()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 1.0
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var out := MeshInstance3D.new()
	out.mesh = tool.commit()
	out.material_override = look
	return out


static func _in_rows(at: Vector2) -> float:
	var last: Vector2 = ROWS + ROW_STEP * Vector2(ROW_COUNT - Vector2i.ONE)
	var off := Vector2(maxf(ROWS.x - at.x, at.x - last.x), maxf(last.y - at.y, at.y - ROWS.y))
	return 1.0 - smoothstep(0.5, 1.1, maxf(off.x, off.y))


static func _furrow(at: Vector2) -> float:
	return _in_rows(at) * 0.07 * cos((at.y - ROWS.y) / ROW_STEP.y * TAU)


static func _color(at: Vector2) -> Color:
	var out: Color = GROUND_LOW.lerp(GROUND, clampf(0.55 + height(at) * 2.4 + 0.12 * sin(at.x * 1.3 + at.y * 2.2), 0.0, 1.0))
	var along: float = clampf((2.5 - at.y) / (2.5 - DOME.y), 0.0, 1.0)
	var middle: float = lerpf(0.0, DOME.x - 1.6, along) + 0.35 * sin(at.y * 0.6)
	out = out.lerp(PATH, (1.0 - smoothstep(0.8, 1.7, absf(at.x - middle))) * 0.85)
	return out.lerp(SOIL, _in_rows(at))


static func _put(view: Node, model: String, scale: float, at: Vector2, turn: float) -> void:
	var slot := ModelSlot.new()
	slot.model_path = "res://assets/voxels/%s.glb" % model
	slot.model_scale = scale
	slot.position = Vector3(at.x, height(at), at.y)
	slot.rotation.y = turn
	view.add_child(slot)


## The sky at dusk, two rows of hills and a small moon, drawn flat behind the models.
class Dusk:
	extends Control

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i: int in SKY.size() - 1:
			var top: float = SKY_AT[i] * size.y
			var foot: float = SKY_AT[i + 1] * size.y
			draw_polygon([Vector2(0, top), Vector2(size.x, top), Vector2(size.x, foot), Vector2(0, foot)], [SKY[i], SKY[i], SKY[i + 1], SKY[i + 1]])
		draw_rect(Rect2(0, SKY_AT[-1] * size.y, size.x, size.y), SKY[-1])
		var some := RandomNumberGenerator.new()
		some.seed = 1271
		for i: int in 70:
			var at := Vector2(some.randf() * size.x, pow(some.randf(), 1.6) * size.y * 0.42)
			draw_circle(at, some.randf_range(1.2, 3.0), Color(MOON, 0.85 - at.y / size.y * 1.6), true, -1.0, true)
		var moon := Vector2(size.x * 0.12, size.y * 0.17)
		draw_circle(moon, 74, Color(MOON, 0.14), true, -1.0, true)
		draw_circle(moon, 46, MOON, true, -1.0, true)
		for crater: Vector3 in [Vector3(-14, -8, 9), Vector3(12, 10, 12), Vector3(14, -18, 6)]:
			draw_circle(moon + Vector2(crater.x, crater.y), crater.z, MOON.darkened(0.1), true, -1.0, true)
		for row: int in HILLS.size():
			var hill := PackedVector2Array()
			for i: int in 65:
				var x: float = i / 64.0
				hill.append(Vector2(x * size.x, size.y * (0.52 + row * 0.055 - 0.05 * sin(x * 9.0 + row * 2.4) - 0.025 * sin(x * 21.0 + row))))
			hill.append_array([size, Vector2(0, size.y)])
			draw_colored_polygon(hill, HILLS[row])
