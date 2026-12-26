class_name DeepLockersRoom
extends Node3D

const D := preload("res://scripts/world/deep_lockers.gd")
const P := preload("res://scripts/world/b_shift_props.gd")
const Forms := preload("res://scripts/world/deep_locker_forms.gd")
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
	var child: String = D.line("chart_note").get_slice(".", 0)
	MaybeYardProps.words(self, child, _at("chart") + Vector3(-0.61, 1.87, 0), P.CREAM, 0.0023, Vector3(0, 90, 0))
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
			Forms.locker(k, at, i, i == (2 if key == "3" else 0))
	Forms.chart(k, _at("chart"), MARKS)
	Forms.boiler(k, _at("boiler"))
	Forms.bell(k, _scene.area.cell_to_world(D.SHAFT), true)
	Forms.bell(k, _at("8"), false)
	Forms.pipe(k, _at("7"))
	for key: String in ["4", "5", "6"]:
		for j: int in 5:
			k.ball(Vector3(0.17, 0.08, 0.32), P.CREAM_SHADE, _at(key) + Vector3(0.13 * cos(j * PI), -0.01, -0.5 - j * 0.29), Vector3(0, 12, 0), 8)
