class_name WinterGardenRoom
extends Node3D

const G := preload("res://scripts/world/winter_garden.gd")
const Q := preload("res://scripts/quest/watches_quest.gd")
const P := preload("res://scripts/world/maybe_yard_props.gd")
const ICE := Color("#d3edf4")
const IRON := Color("#395563")
const LINE := Vector3(4, 0, -4)
static var _scenery: PackedScene
var _scene: WalkAreaScene
var _snow: Node3D
var _green: Node3D
var _sun := Node3D.new()
var _shaft := Node3D.new()
var _dust := Node3D.new()
var _philippa: NpcFigure

static func rock_top(area: WalkArea, cell: Vector2i) -> float:
	for bed: Rect2i in G.BEDS:
		if bed.has_point(cell):
			return 0.0
	for side: Vector2i in [Vector2i.LEFT, Vector2i.UP] + MaybeYardRoom.BEHIND:
		if not area.is_solid(cell + side):
			return 0.3 + 0.12 * posmod(cell.x + cell.y * 3, 5)
	return 2.5 + 0.17 * posmod(cell.x * 3 + cell.y, 4)

func build(scene: WalkAreaScene) -> void:
	name = "WinterGardenRoom"
	_scene = scene
	scene.camera.target = self
	scene.camera.follow_smoothing = 0
	scene.camera.v_offset = 1.3
	scene.camera.show_height(21)
	var fixed: Node3D = _fixed_scenery(scene.area)
	add_child(fixed)
	_snow = fixed.get_node("Snow")
	_green = fixed.get_node("Flowers")
	_philippa = NpcFigure.make("philippa")
	_philippa.position = Vector3(8.7, 0, 4.15)
	_philippa.rotation.y = -2.0
	add_child(_philippa)
	_light()
	for spot: String in G.CELLS:
		var hint: String = "[%s] %s" % [Controls.prompt(&"interact"), Q.line("spots/" + spot)]
		scene._click(scene.area.cell_to_world(G.CELLS[spot]), hint, _use.bind(spot), "watches:" + spot, true)
	_refresh()
	GameState.side_changed.connect(_refresh)

func _use(spot: String) -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	if spot in ["beds", "photo"]:
		_scene._toast(Q.line(spot))
	elif spot == "radio" and row.stage == "chosen" and Q.philippa_in_garden(GameState):
		_scene._toast(Q.later(row, GameClock.get_day_index()))
	elif spot == "noon" and row.found & 128:
		var result: String = "right" if row.pick == "set" else "proof"
		_scene._toast(Q.line(result if Q.noon_window() else "sun"))
	elif spot == "radio" and row.stage != "proved":
		_scene._toast(Q.radio_line(row))
	elif spot == "crank" and row.stage != "timed":
		_scene._toast(Q.line("clear" if row.stage == "clear" else "swept"))
	else:
		var task: Array = {"noon": [&"side_read", 7], "crank": [&"side_step", "open"], "radio": [&"side_step", "play"]}[spot]
		var reply: Variant = await FarmCommands.request(task[0], [Q.ID, task[1]])
		if is_inside_tree():
			_scene._toast(WellUI.said_by(reply))

func _refresh() -> void:
	var was_snowy: bool = _snow.visible
	_snow.visible = GameState.side_state[Q.ID].stage not in ["clear", "proved", "spoken", "chosen"]
	if was_snowy and not _snow.visible and GameState.side_changed.is_connected(_refresh) and not GameSettings.reduced_effects():
		var slide := _snow.duplicate() as Node3D
		add_child(slide)
		slide.show()
		var fall := slide.create_tween()
		fall.tween_property(slide, "position", Vector3(0, -3.6, -2), 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_callback(slide.queue_free)
	_process(0)

func _process(delta: float) -> void:
	_philippa.visible = Q.philippa_in_garden(GameState)
	_green.visible = G.green(GameState.side_state[Q.ID], GameClock.get_day_index())
	var hour: float = GameClock.get_hour()
	_sun.visible = not _snow.visible and hour >= 8 and hour <= 16
	_sun.position = LINE + Vector3.RIGHT * (hour - 12)
	# Keep the shaft's top in the slot while its foot crosses the brass.
	_shaft.basis = Basis(Vector3.RIGHT, (Vector3(4, 4.5, -8) - _sun.position) / 4.55, Vector3.BACK)
	_dust.visible = not GameSettings.reduced_effects()
	_dust.rotation.y += delta * 0.4

static func _fixed_scenery(area: WalkArea) -> Node3D:
	if _scenery != null:
		return _scenery.instantiate() as Node3D
	var root := Node3D.new()
	var snow: Node3D = P._group(root, "Snow")
	var glass: StandardMaterial3D = TunnelLook.flat_mat_unique(Color(0.58, 0.88, 0.97, 0.48))
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pane := PlaneMesh.new()
	pane.size = Vector2(2, 0.68)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# The two curved eaves stop at the cutaway.
	for side: int in 2:
		var frame: Node3D = P._group(root, "Eaves%d" % side, Vector3(0, 0, -9) if side == 0 else Vector3(-11, 0, 0))
		frame.rotation.y = -PI / 2 * side
		for i: int in range(-5 if side == 0 else -3, 5 if side == 0 else 4):
			for j: int in 4:
				var at := Vector3(i * 2, 3.05 + sin(j * 0.39) * 1.65, 1.65 * (1 - cos(j * 0.39)))
				var turn := Vector3(-78 + j * 22, 0, 0)
				frame.add_child(TunnelLook.part(pane, at, glass, turn))
				if i % 2 == 0 or i == 3:
					P.box(frame, at + Vector3.LEFT, Vector3(0.09, 0.15, 0.77), IRON, turn)
				if j > 1:
					var slot: bool = side == 0 and i == 2
					P.box(snow if slot else frame, at + Vector3.UP * 0.12 + (frame.position if slot else Vector3.ZERO),
						Vector3(1.96, 0.18 + 0.05 * posmod(i, 3), 0.69), ICE, turn)
			if i % 2 == 0 or i == 3:
				P.drum(frame, Vector3(i * 2 - 1, 1.45, 0), 0.07, 3.1, IRON)
	var green := P._group(root, "Flowers")
	var bud := SphereMesh.new()
	bud.radial_segments = 5
	bud.rings = 2
	for bed: Rect2i in G.BEDS:
		var at: Vector3 = area.cell_to_world(bed.position) + Vector3(1, 0, 1)
		P.box(root, at + Vector3.UP * 0.24, Vector3(4, 0.64, 4), P.STEEL)
		P.box(root, at + Vector3.UP * 0.51, Vector3(4.02, 0.18, 4.02), P.CREAM)
		for i: int in 9:
			P.box(root, at + Vector3(0, 0.59, (i - 4) * 0.4), Vector3(3.65, 0.13, 0.39), P.BRASS.lightened(i % 3 * 0.1))
			var sprout: Vector3 = at + Vector3(i % 3 - 1, 0.66, floorf(i / 3.0) - 1)
			for sign_x: int in [-1, 1]:
				var leaf := P._part(root if i == 4 else green, bud, sprout + Vector3(0.15 * sign_x, 0.23, 0),
					Color("#68aa63") if sign_x == 1 else Color("#368572"), Vector3(i * 3, 0, -34 * sign_x))
				leaf.scale = Vector3(0.29, 0.69, 0.27)
			if i % 2 == 0:
				P._part(green, bud, sprout + Vector3.UP * 0.54, P.RED if i % 4 else P.CREAM).scale = Vector3(0.31, 0.38, 0.31)
	for i: int in range(-4, 5):
		P.box(root, LINE + Vector3(i, 0, 0), Vector3(0.09, 0.09, 5.8 if i == 0 else 0.6), P.BRASS)
	var pit := MaybeYardRoom.ledge()
	pit.position = area.cell_to_world(Vector2i(11, 6))
	root.add_child(pit)
	for cell: Vector2i in [G.HOUSE, G.FRONT]:
		var door := P._group(root, "Door" + str(cell.x), area.cell_to_world(cell))
		door.rotation.y = PI / 2 if cell == G.HOUSE else 0
		for i: int in 2:
			P.box(door, Vector3(0, 1.1, -0.84 + 0.08 * i), Vector3(1.85 - i * 0.22, 2.36 - i * 0.2, 0.14), IRON if i == 0 else P.TEAL)
		P.drum(door, Vector3(0, 1.6, -0.67), 0.47, 0.09, ICE, Vector3(90, 0, 0))
		P.ball(door, Vector3(0.59, 0.92, -0.6), Vector3.ONE * 0.19, P.BRASS)
	var crank := P._group(root, "Crank", Vector3(-2, 0, -8.5))
	P.solid_drum(crank, 0.18)
	P.drum(crank, Vector3.UP * 1.8, 0.13, 3.75, IRON)
	var wheel := TorusMesh.new()
	wheel.inner_radius = 0.51
	wheel.outer_radius = 0.68
	wheel.rings = 24
	wheel.ring_segments = 8
	P._part(crank, wheel, Vector3(0, 1.38, 0.2), P.RED, Vector3(90, 0, 0))
	for i: int in 3:
		P.drum(crank, Vector3(0, 1.38, 0.2), 0.045, 1.15, P.BRASS, Vector3(0, 0, i * 60))
	P.drum(crank, Vector3(0, 1.95, 0.43), 0.09, 0.5, P.WOOD, Vector3(90, 0, 0))
	for at: Vector3 in [Vector3(10.28, 0, 3.44), Vector3(7, 0, 4.4), Vector3(8.35, 0, 3.4)]:
		var chair: bool = at.x > 8 and at.x < 9
		P.solid_drum(P._group(root, "Foot", at), 0.68 if at.x == 7 else 0.31)
		P.drum(root, at + Vector3.UP * 0.3, 0.31, 0.72, P.WOOD, Vector3.ZERO, 0.14)
		P.drum(root, at + Vector3.UP * 0.68, 0.82 if at.x == 7 else 0.51, 0.13, P.BRICK if chair else P.WOOD)
		if chair:
			P.box(root, at + Vector3(0, 1, -0.43), Vector3(0.86, 0.76, 0.14), P.BRICK)
	var radio := P._group(root, "Radio", Vector3(10.28, 1.17, 3.44))
	P.box(radio, Vector3.ZERO, Vector3(1.21, 0.88, 0.65), P.RUST)
	P.box(radio, Vector3(0, 0, 0.32), Vector3(1.06, 0.73, 0.06), IRON)
	var dial := P.box(radio, Vector3(0, 0.19, 0.37), Vector3(0.86, 0.19, 0.05), P.LAMP)
	P._glow(dial, P.LAMP, 2)
	for x: float in [-0.38, 0.38]:
		P.drum(radio, Vector3(x, -0.16, 0.39), 0.116, 0.15, P.BRASS, Vector3(90, 0, 0))
	for i: int in 3:
		P.drum(radio, Vector3(i * 0.23 - 0.23, 0.56, 0), 0.085, 0.27, P.CREAM)
	P.box(root, Vector3(-8, 1, -6.62), Vector3(1.68, 0.16, 0.74), P.WOOD)
	for x: float in [-8.6, -7.4]:
		P.drum(root, Vector3(x, 0.42, -6.62), 0.08, 1.05, P.WOOD)
	JoinedParts.clear(root, glass, "Panes")
	JoinedParts.solid(snow)
	JoinedParts.solid(green)
	JoinedParts.solid(root, [snow, dial, green])
	var photo := SidePeople.photo()
	photo.position = Vector3(-8, 1.08, -6.62)
	photo.rotation.y = -0.75 * PI
	photo.scale = Vector3.ONE * 2
	root.add_child(photo)
	for child: Node in root.find_children("*", "", true, false):
		child.owner = root
	_scenery = PackedScene.new()
	_scenery.pack(root)
	return root

func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(Vector3(0.25, -1, 0.5))
	sun.light_color = Color("#fff0db")
	sun.shadow_enabled = true
	add_child(sun)
	for at: Vector3 in [Vector3(10, 1.6, 5), Vector3(-7, 2, -5)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.light_color = P.LAMP
		lamp.omni_range = 5
		add_child(lamp)
	add_child(_sun)
	_sun.add_child(_shaft)
	_shaft.add_child(_dust)
	var beam := TunnelLook.flat_mat_unique(Color(1, 0.9, 0.6, 0.065))
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i: int in 5:
		var oval := P.drum(_sun, Vector3.UP * 0.052, 0.87 - i * 0.14, 0.01, ICE)
		oval.scale.z = 0.62
		oval.material_override = beam
		if i < 3:
			P.drum(_shaft, Vector3.UP * 2.3, 0.7 - i * 0.14, 4.5, ICE, Vector3.ZERO, 0.2).material_override = beam
	for i: int in 18:
		P.box(_dust, Vector3(0.35 * sin(i), i * 0.22, 0.31 * cos(i * 2)), Vector3.ONE * 0.035, P.CREAM)
	JoinedParts.solid(_dust)
