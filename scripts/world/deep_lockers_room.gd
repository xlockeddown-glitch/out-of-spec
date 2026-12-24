class_name DeepLockersRoom
extends Node3D

const D := preload("res://scripts/world/deep_lockers.gd")
const P := preload("res://scripts/world/b_shift_props.gd")
const MARKS: Array[Vector2] = [Vector2(730, 0.87), Vector2(2920, 1.29), Vector2(5110, 1.60), Vector2(5111, 1.60)]
var _scene: WalkAreaScene
var _parcels: Dictionary[int, MeshInstance3D] = {}
var _tap := AudioStreamPlayer3D.new()
var _dust: MeshInstance3D
var _beat: float = 7.5

func build(scene: WalkAreaScene) -> void:
	name = "DeepLockersRoom"
	_scene = scene
	scene._root.add_child(self)
	scene._torch.visible = false
	RoundKit.node(self, "Store", "deep_store", _store)
	for mark: Vector2 in MARKS:
		MaybeYardProps.words(self, str(int(mark.x)), _at("chart") + Vector3(-0.61, mark.y + (0.14 if mark.x == 5111 else 0.0), 0.1), P.CREAM, 0.0018, Vector3(0, 90, 0))
	BShiftProps.ladder(self, 2.7, scene.area.cell_to_world(D.UP) + Vector3(-0.6, -0.04, 0))
	for y: int in [4, 5]:
		add_child(scene._box_body("Ledge", Vector3(2, 1, 2), scene.area.cell_to_world(Vector2i(10, y))))
	for cell: Vector2i in [D.UP, D.SHAFT, D.CELLS.boiler, D.CELLS["7"]]:
		var lamp := OmniLight3D.new()
		lamp.position = scene.area.cell_to_world(cell) + Vector3.UP * 3
		lamp.light_color = P.WARM if cell != D.CELLS.boiler else Color("#96dafc")
		lamp.omni_range = 9
		lamp.shadow_enabled = cell == D.SHAFT
		add_child(lamp)
	for key: String in D.CELLS:
		var at: Vector3 = _at(key)
		var i: int = key.to_int()
		var hint: String = D.line("parcel") % (i - 2) if i else D.line(key)
		var click: Clickable = scene._click(at, "[%s] %s" % [Controls.prompt(&"interact"), hint], _use.bind(key), D.ID + ":" + key, true)
		if i == 3:
			(click.get_child(0).shape as BoxShape3D).size.y = 3
			click.position.y = 1.5
		if i:
			var pos: Vector3 = at + Vector3.UP * 2.16 if i == 3 else at + Vector3.DOWN * 0.018
			var gift: MeshInstance3D = RoundKit.node(self, "Parcel%d" % i, "deep_parcel", _wrap, pos)
			var tag: Label3D = MaybeYardProps.words(gift, str(i - 2), Vector3.UP * 0.59, P.DARK, 0.005)
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.no_depth_test = true
			tag.outline_size = 18
			tag.outline_modulate = P.CREAM
			_parcels[i] = gift
	for key: String in ["3", "rows", "boiler", "8", "7"]:
		var foot := Node3D.new()
		add_child(foot)
		foot.position = _at(key)
		if key in ["3", "rows"]:
			MaybeYardProps.solid_box(foot, 1.84, 0.72)
		elif key == "7":
			foot.position.z += 0.45
			MaybeYardProps.solid_box(foot, 1.1, 0.35)
		else:
			MaybeYardProps.solid_drum(foot, 0.87)
	_tap.stream = SticksUI.SOUNDS.knock
	_tap.position = _at("7") + Vector3.UP
	add_child(_tap)
	_dust = RoundKit.node(self, "Dust", "deep_puff", _puff)
	_dust.position = _tap.position
	_dust.visible = false
	GameState.side_changed.connect(_refresh)
	_refresh()

func _at(key: String) -> Vector3:
	return _scene.area.cell_to_world(D.CELLS[key])

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[D.QUEST]
	for i: int in _parcels:
		var show_it: bool = row.stage == "told" and not (row.found & (1 << i))
		_parcels[i].visible = show_it
		var click: Clickable = _scene._interactions[D.ID + ":" + str(i)][1]
		click.enabled = show_it
		click.collision_layer = 8 if show_it else 0
	_scene._hint_dirty = true

func _use(key: String) -> void:
	if key == "chart" and not QuestEngine.is_done(GameState, D.QUEST):
		key = "9"
	if not key.is_valid_int():
		_scene._toast(D.line(key + "_note"))
		return
	var result: Variant = await FarmCommands.request(&"side_read", [D.QUEST, key.to_int()])
	if is_inside_tree():
		_scene._toast(WellUI.said_by(result))

func _process(delta: float) -> void:
	var before: int = floori(_beat * 3)
	_beat = fmod(_beat + delta, 8.0)
	if _beat < 1 and floori(_beat * 3) != before:
		_tap.play()
	_dust.visible = _beat < 1 and not GameSettings.reduced_effects()
	_dust.position = _tap.position + Vector3.UP * _beat
	_dust.scale = Vector3.ONE * (1.01 - _beat)

static func _puff(k: RoundKit) -> void:
	for i: int in 7:
		k.ball(Vector3.ONE * 0.07, P.CREAM_SHADE, Vector3(sin(i), cos(i), sin(3 * i)) * 0.22, Vector3.ZERO, 6)

static func _wrap(k: RoundKit) -> void:
	k.box(Vector3(0.58, 0.44, 0.52), P.TERRACOTTA, Vector3.UP * 0.2, Vector3.ZERO, 0.1)
	k.box(Vector3(0.12, 0.47, 0.55), P.MUSTARD, Vector3.UP * 0.2)
	k.box(Vector3(0.61, 0.47, 0.12), P.CREAM, Vector3.UP * 0.2)

func _store(k: RoundKit) -> void:
	for key: String in ["3", "rows"]:
		for i: int in 3:
			var x: float = (i - 1) * 0.62
			var at: Vector3 = _at(key) + Vector3.RIGHT * x
			k.box(Vector3(0.6, 2.2, 0.72), P.LOCKER_TINTS[i], at + Vector3.UP * 1.06, Vector3.ZERO, 0.1, 0.14)
			k.rod(at + Vector3(0, 1.6, 0.37), at + Vector3(0.06, 1.25, 0.4), 0.016, P.WOOD)
			k.box(Vector3(0.18, 0.24, 0.04), P.CREAM, at + Vector3(0.06, 1.2, 0.4), Vector3(0, 0, 12))
			k.ball(Vector3(0.2, 0.12, 0.04), P.STEEL_DARK, at + Vector3(-0.1, 0.4 + i * 0.17, 0.35))
	var door: Vector3 = _at("chart") + Vector3.LEFT * 0.75
	k.box(Vector3(0.22, 2.1, 1.15), P.GREEN, door + Vector3.UP, Vector3.ZERO, 0.09)
	for mark: Vector2 in MARKS:
		k.rod(door + Vector3(0.12, mark.y, -0.43), door + Vector3(0.12, mark.y, -0.08), 0.013, P.CREAM)
	var pot: Vector3 = _at("boiler")
	k.can(0.7, 0.6, 0.5, P.STEEL_DARK, pot + Vector3.DOWN * 0.04)
	k.ball(Vector3(1.8, 1.92, 1.8), P.BLUE, pot + Vector3.UP * 1.1, Vector3.ZERO, 20)
	# The blanket: stripes round its middle, and the two ends in a knot.
	var shawl: Array[Vector2] = []
	for j: int in 7:
		var y: float = 0.35 + j * 0.1
		shawl.append(Vector2(0.9 * sqrt(1 - pow((y - 1.1) / 0.96, 2)) + (0.05 if j % 6 else 0.0), y))
	k.lathe(shawl, [P.TERRACOTTA, P.TERRACOTTA, P.CREAM, P.TERRACOTTA, P.MUSTARD, P.TERRACOTTA], pot, Vector3.ZERO, 24)
	var knot: Vector3 = pot + Vector3(0.6, 0.72, 0.68)
	k.ball(Vector3.ONE * 0.24, P.TERRACOTTA, knot)
	k.box(Vector3(0.17, 0.4, 0.07), P.TERRACOTTA, knot + Vector3(-0.1, -0.2, 0.05), Vector3(0, 41, -16))
	k.box(Vector3(0.17, 0.34, 0.07), P.CREAM, knot + Vector3(0.1, -0.17, -0.05), Vector3(0, 41, 16))
	k.can(0.32, 0.24, 0.4, P.STEEL_DARK, pot + Vector3.UP * 1.96)
	for side: float in [-1, 1]:
		for j: int in range(-2, 3):
			var x: float = side * 0.32 + j * 0.07
			k.ball(Vector3.ONE * 0.083, P.DARK, pot + Vector3(x, 1.2 + j * j * 0.018, sqrt(0.79 - x * x)))
		var post: Vector3 = _scene.area.cell_to_world(D.SHAFT) + Vector3.RIGHT * side * 0.7
		k.rod(post + Vector3.DOWN * 0.04, post + Vector3.UP * 3, 0.09, P.STEEL)
	var lift: Vector3 = _scene.area.cell_to_world(D.SHAFT)
	for j: int in 3:
		k.ring(0.68, 0.05, P.MUSTARD, lift + Vector3.UP * (0.01 + j * 0.21))
	k.can(0.64, 0.64, 0.07, P.WOOD, lift + Vector3.DOWN * 0.02, Vector3.ZERO, 20)
	k.rod(lift + Vector3(-0.86, 3, 0), lift + Vector3(0.86, 3, 0), 0.09, P.WOOD)
	k.rod(lift + Vector3(0, 2.98, 0), lift + Vector3(0, 2.7, 0), 0.03, P.STEEL_DARK)
	k.lathe([Vector2(0.26, 0), Vector2(0.28, 0.05), Vector2(0.19, 0.12), Vector2(0.15, 0.32), Vector2(0, 0.42)], [P.MUSTARD], lift + Vector3.UP * 2.35)
	k.lathe([Vector2(0.81, 0.52), Vector2(0.86, 0.6), Vector2(0.61, 0.78), Vector2(0.5, 1.6), Vector2(0.34, 1.8), Vector2(0, 1.89)], [P.WOOD, P.MUSTARD, P.MUSTARD, P.CREAM, P.MUSTARD], _at("8"), Vector3.ZERO, 24)
	for side: float in [-0.68, 0.68]:
		k.rod(_at("8") + Vector3(side, -0.04, 0), _at("8") + Vector3(side, 2.1, 0), 0.07, P.WOOD)
	k.rod(_at("8") + Vector3(-0.8, 1.88, 0), _at("8") + Vector3(0.8, 1.88, 0), 0.08, P.WOOD)
	var bend: Array[Vector3] = [Vector3(-0.42, -0.04, 0.51), Vector3(-0.42, 1.45, 0.51), Vector3(-0.3, 1.78, 0.51), Vector3(0, 1.92, 0.51),
		Vector3(0.3, 1.78, 0.51), Vector3(0.42, 1.45, 0.51), Vector3(0.42, -0.04, 0.51)]
	for j: int in bend.size():
		bend[j] += _at("7")
	k.tube(bend, 0.13, P.GREEN, 12)
	k.ring(0.2, 0.035, P.TERRACOTTA, _at("7") + Vector3(-0.42, 1.2, 0.34), Vector3(90, 0, 0))
	k.rod(_at("7") + Vector3(-0.42, 1.2, 0.51), _at("7") + Vector3(-0.42, 1.2, 0.33), 0.04, P.STEEL_DARK)
	for side: float in [-0.42, 0.42]:
		k.can(0.18, 0.18, 0.1, P.STEEL_DARK, _at("7") + Vector3(side, 1.36, 0.51))
	k.box(Vector3(1.1, 0.82, 0.12), P.STEEL, _at("7") + Vector3(0, 0.38, 0.28))
	for key: String in ["4", "5", "6"]:
		for j: int in 5:
			k.ball(Vector3(0.17, 0.08, 0.32), P.CREAM_SHADE, _at(key) + Vector3(0.13 * cos(j * PI), -0.01, -0.5 - j * 0.29), Vector3(0, 12, 0), 8)
