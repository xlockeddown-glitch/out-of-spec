class_name ForageView
extends Node3D

var day: int = -1
var left: Array[Dictionary] = []
var _spots: Array[Dictionary] = []
var _groups: Dictionary[String, MultiMesh] = {}
var _last_at: Vector2 = Vector2.INF
var _target: Dictionary = {}
var _asking: bool = false
var _sound := AudioStreamPlayer.new()


func _ready() -> void:
	_sound.stream = PlaceSounds.MOONS[&"take"][0]
	_sound.volume_db = PlaceSounds.DB[&"take"]
	add_child(_sound)
	GameClock.day_started.connect(refresh.unbind(1))
	GameState.world_seed_changed.connect(_redraw)
	for changed: Signal in [GameState.forage_changed, GameState.structures_changed, GameState.crops_changed,
			GameState.stone_changed, GameState.terrain_changed]:
		changed.connect(refresh)
	_redraw()


func _redraw() -> void:
	day = -1
	refresh()


static func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, GameState.dug), at.y)


func refresh() -> void:
	if day != GameClock.get_day_index():
		day = GameClock.get_day_index()
		_spots = Forage.for_day(GameState.world_seed, day)
	_last_at = Vector2.INF
	_target = {}
	left.clear()
	for group: MultiMesh in _groups.values():
		group.visible_instance_count = 0
	var night: bool = GameState.forage_night()
	var taken: Array[String] = GameState.forage_taken_today()
	for find: Dictionary in _spots:
		var spec: Dictionary = Forage.KINDS[find.kind]
		if find.id in taken or (spec.night and not night) or GameState.forage_covered(find.at):
			continue
		left.append(find)
		# Both flowers share one drawing. The salty one has pink petals.
		var shape: String = "frost" if spec.night else find.kind
		if not _groups.has(shape):
			_groups[shape] = _make_group(shape)
		var group: MultiMesh = _groups[shape]
		var i: int = group.visible_instance_count
		group.set_instance_transform(i, Transform3D(Basis.IDENTITY, _ground(find.at)))
		group.set_instance_color(i, Color("#ffbde5") if find.kind == "salt" else Color.WHITE)
		group.visible_instance_count += 1


func target() -> Dictionary:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if at == _last_at:
		return _target
	_last_at = at
	_target = {}
	var nearest: float = Forage.REACH_M
	for find: Dictionary in left:
		var away: float = at.distance_to(find.at)
		if away <= nearest:
			nearest = away
			_target = {"at": _ground(find.at), "action": &"interact", "forage": find, "day": day,
				"verb": "%s  Pick up" % Forage.KINDS[find.kind].name}
	return _target


func pick_up(use: Dictionary) -> String:
	if _asking:
		return ""
	_asking = true
	var find: Dictionary = use.forage
	var answer: String = await FarmCommands.request(&"take_forage", [find.id, use.day])
	_asking = false
	if answer != "" or not is_inside_tree():
		return answer
	_sound.play()
	return "Picked up %s." % TradeRules.good_name(Forage.good(find.kind))


func _make_group(shape: String) -> MultiMesh:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.mesh = RoundKit.made("forage_" + shape, _draw_piece.bind(shape))
	group.instance_count = 5 if shape == "frost" else Forage.KINDS[shape].spots
	group.visible_instance_count = 0
	var drawing := MultiMeshInstance3D.new()
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawing.multimesh = group
	add_child(drawing)
	return group


static func _draw_piece(kit: RoundKit, shape: String) -> void:
	var cream := Color("#fff6ba")
	match shape:
		"stone", "pebble":
			var tint := Color("#52dfcd") if shape == "stone" else Color("#ffb43d")
			kit.lathe([Vector2.ZERO, Vector2(0.4, 0.02), Vector2(0.49, 0.16), Vector2(0.45, 0.29),
				Vector2(0.39, 0.36), Vector2(0.24, 0.43), Vector2(0, 0.46)],
				[Color("#323152"), Color("#323152"), tint, cream, tint, tint], Vector3.ZERO, Vector3.ZERO, 10)
			kit.ball(Vector3(0.21, 0.06, 0.12), cream, Vector3(0.14, 0.44, 0.1), Vector3.ZERO, 6)
		"packet":
			kit.box(Vector3(0.71, 0.2, 0.88), cream, Vector3(0, 0.1, 0))
			kit.box(Vector3(0.73, 0.22, 0.21), Color("#fc5462"), Vector3(0, 0.11, -0.32))
			kit.leaf(0.34, 0.25, Color("#288c63"), Vector3(0, 0.21, 0.2), Vector3(0, 50, 0))
			kit.leaf(0.31, 0.22, Color("#62bb45"), Vector3(0, 0.21, 0.2), Vector3(0, 132, 0))
		"ore":
			for i: int in range(-1, 2):
				kit.lathe([Vector2.ZERO, Vector2(0.18, 0), Vector2(0.16, 0.45), Vector2(0.06, 0.63), Vector2(0, 0.65)],
					[Color("#44316d"), Color("#9960fc"), Color("#e1bcff"), cream], Vector3(i * 0.19, 0, 0), Vector3(0, 0, -i * 24), 6)
		"frost":
			kit.can(0.08, 0.04, 0.3, Color("#91cadf"), Vector3.ZERO, Vector3.ZERO, 6)
			for i: int in 7:
				kit.leaf(0.55, 0.32, Color("#e2ffff"), Vector3.UP * 0.28, Vector3(0, i * 360.0 / 7, 18))
			kit.ball(Vector3(0.33, 0.29, 0.33), cream, Vector3.UP * 0.39, Vector3.ZERO, 8)
