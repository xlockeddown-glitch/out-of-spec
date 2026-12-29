class_name ForageView
extends Node3D

signal list_found

const STAR_OFFSET := Vector3.UP * 1.45

var caption: Label
var day: int = -1
var left: Array[Dictionary] = []
var _spots: Array[Dictionary] = []
var _groups: Dictionary[String, MultiMesh] = {}
var _last_at: Vector2 = Vector2.INF
var _nearby: Array[Dictionary] = []
var _target: Dictionary = {}
var _games_off := false
var _dew: int = -1
var _asking: bool = false
var _loads: int = 0
var _waiting: bool = false
var _stop_waiting: Callable = Callable()
var _sound: AudioStreamPlayer
var _hints: Dictionary[String, MeshInstance3D] = {}
var _kinds: Array[String] = []
var _streak_day: int = -1
static var _bag: Dictionary = {}


func _exit_tree() -> void:
	if _stop_waiting.is_valid():
		_stop_waiting.call()


func _ready() -> void:
	_sound = AudioStreamPlayer.new()
	_sound.stream = PlaceSounds.MOONS[&"take"][0]
	_sound.volume_db = PlaceSounds.DB[&"take"]
	add_child(_sound)
	GameClock.time_advanced.connect(_clock)
	GameClock.guest_time_shown.connect(_clock)
	GameClock.day_started.connect(refresh.unbind(1))
	GameState.world_seed_changed.connect(_redraw)
	GameState.farm_loaded.connect(_loaded)
	GameSettings.bus().reduced_effects_changed.connect(_redraw.unbind(1))
	for changed: Signal in [GameState.forage_changed, GameState.structures_changed, GameState.crops_changed,
			GameState.stone_changed, GameState.terrain_changed]:
		changed.connect(refresh)
	_redraw()


func _loaded() -> void:
	_loads += 1
	_kinds.clear()
	_asking = false
	_redraw()


func _redraw() -> void:
	day = -1
	refresh()


static func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain.height(at, GameState.dug), at.y)


## The slope's upward direction for a pickup ring.
static func lean(at: Vector2) -> Vector3:
	return PickupGlint.tilt(at, func(spot: Vector2) -> float: return Terrain.height(spot, GameState.dug))


func _clock(_days: float = 0.0) -> void:
	if _dew != Forage.dew_morning():
		refresh()


func refresh() -> void:
	var morning: int = Forage.dew_morning()
	if day != GameClock.get_day_index() or _dew != morning:
		for hint: MeshInstance3D in _hints.values():
			hint.hide()
			hint.queue_free()
		_hints.clear()
		_dew = morning
		day = GameClock.get_day_index()
		_spots = Forage.current(GameState.world_seed).finds.duplicate(true)
	_last_at = Vector2.INF
	_nearby.clear()
	_target = {}
	left.clear()
	for hint: MeshInstance3D in _hints.values():
		hint.hide()
	for group: MultiMesh in _groups.values():
		group.visible_instance_count = 0
	var night: bool = GameState.forage_night()
	var taken: Array[String] = GameState.forage_taken_today()
	var next: String = Forage.next_track(GameState, _spots, taken)
	for find: Dictionary in _spots:
		if find.kind == "dew" and _dew < 0:
			continue
		if find.id in Forage.TRAIL and find.id != next:
			continue
		var spec: Dictionary = Forage.KINDS[find.kind]
		if find.id in taken or not Forage.available(find.kind, GameState.shopping_lists) or (spec.night and not night) or GameState.forage_covered(find.at):
			continue
		left.append(find)
		if ForageBar.lucky(GameState.world_seed, day, find.id, _dew > day):
			if not _hints.has(find.id):
				_hints[find.id] = _shimmer(find.at)
			else:
				_hints[find.id].position = _ground(find.at) + STAR_OFFSET
			_hints[find.id].show()
		# Both flowers share one drawing. The salty one has pink petals.
		var shape: String = spec.get("shape", find.kind)
		if not _groups.has(shape):
			_groups[shape] = _make_group(shape)
		var group: MultiMesh = _groups[shape]
		var i: int = group.visible_instance_count
		var facing := Basis.IDENTITY
		if find.kind == "print":
			var stride: Vector2 = find.stride
			facing = Basis.looking_at(Vector3(stride.x, 0, stride.y))
		group.set_instance_transform(i, Transform3D(facing, _ground(find.at)))
		group.set_instance_color(i, Color("#ffbde5") if find.kind == "salt" else Color.WHITE)
		group.visible_instance_count += 1


# A pair of four-point stars floats above the ordinary pickup ring.
func _shimmer(at: Vector2) -> MeshInstance3D:
	var hint := RoundKit.node(self, "OddFind", "odd_find", func(kit: RoundKit) -> void:
		for side: int in [-1, 1]:
			var center := Vector3(side * 0.34, side * 0.14, 0)
			for angle: int in [0, 90]:
				kit.box(Vector3(0.2, 0.6, 0.2), Color("#ffb840"), center, Vector3(0, 0, angle))
			kit.box(Vector3.ONE * 0.3, Color("#fff4b8"), center, Vector3(0, 0, 45)))
	hint.position = _ground(at) + STAR_OFFSET
	if not GameSettings.reduced_effects():
		var pulse: Tween = hint.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(hint, "scale", Vector3.ONE * 0.64, 1.1)
		pulse.tween_property(hint, "scale", Vector3.ONE, 1.1)
	return hint


func mark_finds(signs: PickupGlint, foot: Vector2, chosen: Dictionary) -> void:
	for find: Dictionary in left:
		var kind: String = find.kind
		if TradeRules.room_problem(GameState, Forage.good(kind), Forage.KINDS[kind].count) == "":
			signs.mark(_ground(find.at), foot, chosen.get("forage") == find, kind == "print", lean(find.at))


func target() -> Dictionary:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if at != _last_at:
		_last_at = at
		_target = {}
		_nearby.clear()
		for find: Dictionary in left:
			if at.distance_squared_to(find.at) <= Forage.REACH_M * Forage.REACH_M:
				_nearby.append(find)
	# A friend can fill or empty a stack while we stand still.
	var chosen: Dictionary = {}
	var full: Dictionary = {}
	var nearest: float = Forage.REACH_M
	for find: Dictionary in _nearby:
		var away: float = at.distance_to(find.at)
		if away > nearest:
			continue
		if TradeRules.room_problem(GameState, Forage.good(find.kind), Forage.KINDS[find.kind].count) == "":
			nearest = away
			chosen = find
		elif chosen.is_empty() and (full.is_empty() or away < at.distance_to(full.at)):
			full = find
	var no_room := chosen.is_empty() and not full.is_empty()
	if no_room:
		chosen = full
	var off := not chosen.is_empty() and MinigameSettings.mode() == MinigameSettings.Mode.OFF
	if chosen == _target.get("forage", {}) and off == _games_off and no_room == _target.has("no_room"):
		return _target
	_games_off = off
	_target = {}
	if not chosen.is_empty():
		_target = {"at": _ground(chosen.at), "action": &"interact", "forage": chosen, "day": day,
			"verb": "%s %s" % [{"print": "Follow", "heap": "Search"}.get(chosen.kind, "Pick up"), Forage.KINDS[chosen.kind].name.to_lower()]}
		if no_room:
			_target.no_room = true
		var id: String = chosen.id
		var level: int = GameState.skill_level("scavenging", GameState.local_player_id)
		var style: String = ForageBar.choose(GameState.world_seed, day, id, level, false, Forage.early_dew())
		if style == "lucky":
			_target.verb = "Pick up the odd find" if off else "Something odd here: quick game"
		elif style != "pick":
			_target.verb = ForageUI.NAMES[style]
		elif not off and ForageBar.choose(GameState.world_seed, day, id, level, true, Forage.early_dew()) != "pick":
			_target.mastered = true
			_target.verb += " (hold to play)"
		_target.style = style
	return _target


# The farm caption draws above the world, across the same strip as the track.
func _panel() -> ForageUI:
	var page := ForageUI.new()
	caption.get_parent().add_child(page)
	if caption.visible:
		caption.hide()
		page.done.connect(caption.show.unbind(1))
	return page


func pick_up(use: Dictionary) -> String:
	if _asking:
		return ""
	_asking = true
	var find: Dictionary = use.forage
	var before: int = GameState.shopping_lists.size()
	var first: bool = not GameState.action_counts.get(GameState.local_player_id, {}).has("forage_" + find.kind)
	var farm := _loads
	var answer: String
	var message: String = ""
	if use.get("style", "pick") != "pick" or use.get("mastered", false):
		var page: ForageUI = _panel()
		page.start(find, use.day, use.get("mastered", false))
		answer = await page.done
		if farm != _loads:
			return ""
		_asking = false
		if not page.paid:
			return answer
		message = page.words
	else:
		answer = await FarmCommands.request(&"take_forage", [find.id, use.day])
		if answer == GameState.SHARP_EYES:
			message = ForageUI.sharp_pickup(find.kind)
			answer = ""
	if farm != _loads:
		return ""
	_asking = false
	if answer != "" or not is_inside_tree():
		return answer
	_sound.play()
	if _streak_day != use.day:
		_streak_day = use.day
		_kinds.clear()
	var streak: bool = _kinds.size() == 4 and not _kinds.has(find.kind)
	if not _kinds.has(find.kind):
		_kinds.append(find.kind)
	if find.kind == "print":
		message = "The trail goes on."
	elif find.kind == "list":
		if GameState.shopping_lists.size() > before:
			list_found.emit()
		else:
			_wait_for_list(before)
	elif message == "":
		message = "Picked up %s." % TradeRules.good_name(Forage.good(find.kind))
	if first:
		message += " Your first %s!" % Forage.KINDS[find.kind].name.to_lower()
	if streak:
		message += " Five kinds in one day!"
		var stars: MeshInstance3D = _shimmer(ClaimCase.foot_of(GameState, GameState.local_player_id))
		stars.position.y += 1.2
		get_tree().create_timer(1.2).timeout.connect(stars.queue_free)
	if randi_range(1, 12) == 1:
		message += " " + MiningBar.surprise(_bag, ForageBar.SURPRISES)
	return message.strip_edges()


# A guest's farm copy may still be waiting for a full resync. Show the card once it holds the new list.
func _wait_for_list(before: int) -> void:
	if _waiting:
		return
	_waiting = true
	var check := func() -> void:
		if GameState.shopping_lists.size() <= before or not _waiting:
			return
		_stop_waiting.call()
		list_found.emit()
	_stop_waiting = func() -> void:
		_waiting = false
		if GameState.forage_changed.is_connected(check):
			GameState.forage_changed.disconnect(check)
		if GameState.farm_loaded.is_connected(check):
			GameState.farm_loaded.disconnect(check)
	GameState.forage_changed.connect(check)
	GameState.farm_loaded.connect(check)


func _make_group(shape: String) -> MultiMesh:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.mesh = RoundKit.made("forage_" + shape, _draw_piece.bind(shape))
	var capacity: int = 0
	for kind: String in Forage.KINDS:
		var spec: Dictionary = Forage.KINDS[kind]
		if spec.get("shape", kind) == shape:
			capacity += spec.spots
	group.instance_count = capacity
	group.visible_instance_count = 0
	var drawing := MultiMeshInstance3D.new()
	drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drawing.multimesh = group
	add_child(drawing)
	return group


static func _draw_piece(kit: RoundKit, shape: String) -> void:
	var cream := Color("#fff6ba")
	match shape:
		"dew":
			kit.leaf(1.19, 0.87, Color("#49ce68"), Vector3(-0.59, 0.02, 0))
			var sky := Color("#65dfff")
			kit.ball(Vector3.ONE * 0.57, sky, Vector3(-0.09, 0.45, 0), Vector3.ZERO, 10, RoundKit.GLASS)
			kit.ball(Vector3.ONE * 0.3, sky, Vector3(0.3, 0.31, 0.12), Vector3.ZERO, 8, RoundKit.GLASS)
			kit.ball(Vector3.ONE * 0.15, Color.WHITE, Vector3(-0.11, 0.66, 0.16), Vector3.ZERO, 6, RoundKit.GLASS)
		"print":
			# The toes lead along local -Z. Rounded sides stand proud of the soil.
			var honey := Color("#ffb34e")
			for side: int in [-1, 1]:
				var pad := Vector3(side * 0.22, 0, 0.12 - side * 0.22)
				kit.lathe([Vector2.ZERO, Vector2(0.16, 0), Vector2(0.19, 0.08), Vector2(0.14, 0.16), Vector2(0, 0.2)],
					[honey, honey, cream, cream], pad, Vector3.ZERO, 8)
				for toe: int in [-1, 0, 1]:
					kit.lathe([Vector2.ZERO, Vector2(0.1, 0.04), Vector2(0.1, 0.13), Vector2(0, 0.19)],
						[honey, honey, cream], pad + Vector3(toe * 0.18, 0, -0.32 + abs(toe) * 0.08), Vector3.ZERO, 6)
		"heap":
			var soil := Color("#934954")
			var sand := Color("#dc8356")
			kit.lathe([Vector2.ZERO, Vector2(0.61, 0), Vector2(0.57, 0.18), Vector2(0.46, 0.38),
				Vector2(0.29, 0.47), Vector2(0, 0.52)], [soil, soil, sand, sand, Color("#ffc477")], Vector3.ZERO, Vector3.ZERO, 12)
			for side: int in [-1, 1]:
				var ear := Vector3(side * 0.18, 0.65, -side * 0.09)
				var tilt := Vector3(0, 26, -side * 17)
				kit.ball(Vector3(0.29, 0.67, 0.22), cream, ear, tilt, 7)
				kit.ball(Vector3(0.16, 0.45, 0.1), Color("#ff8791"), ear + Vector3(0.04, 0, 0.08), tilt, 5)
		"stone", "pebble":
			var tint := Color("#52dfcd") if shape == "stone" else Color("#ffb43f")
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
					[Color("#44316f"), Color("#9960fc"), Color("#e1bcff"), cream], Vector3(i * 0.19, 0, 0), Vector3(0, 0, -i * 24), 6)
		"frost":
			kit.can(0.08, 0.04, 0.3, Color("#91cadf"), Vector3.ZERO, Vector3.ZERO, 6)
			for i: int in 7:
				kit.leaf(0.55, 0.32, Color("#e2ffff"), Vector3.UP * 0.28, Vector3(0, i * 360.0 / 7, 18))
			kit.ball(Vector3(0.33, 0.29, 0.33), cream, Vector3.UP * 0.39, Vector3.ZERO, 8)
		"tin":
			var steel := Color("#b2ebfd")
			var red := Color("#ff5950")
			kit.lathe([Vector2.ZERO, Vector2(0.43, 0), Vector2(0.46, 0.09), Vector2(0.41, 0.15),
				Vector2(0.39, 0.38), Vector2(0.45, 0.44), Vector2(0.42, 0.49), Vector2(0.36, 0.49), Vector2(0, 0.39)],
				[steel, steel, red, cream, red, steel, steel, Color("#413964")], Vector3.ZERO, Vector3.ZERO, 12)
			kit.ball(Vector3(0.84, 0.12, 0.82), steel, Vector3(0.09, 0.75, -0.04), Vector3(-42, -68, 0), 10)
		"list":
			kit.box(Vector3(0.76, 0.14, 0.84), cream, Vector3(0, 0.1, 0.04), Vector3.ZERO, 0.09)
			kit.can(0.13, 0.13, 0.76, cream, Vector3(-0.38, 0.19, -0.33), Vector3(0, 0, -90), 8)
			for i: int in 3:
				kit.ball(Vector3(0.49 - 0.06 * i, 0.06, 0.09), Color("#59406e"), Vector3(-0.03 * i, 0.18, i * 0.16 - 0.08), Vector3.ZERO, 6)
			kit.ball(Vector3(0.33, 0.25, 0.31), Color("#50c3bb"), Vector3(0.23, 0.26, 0.29), Vector3.ZERO, 8)
		"star":
			# Plump tips and a pale rim in one unlit surface, even in deep shade.
			var rows: Array[PackedVector3Array] = []
			for step: Vector2 in [Vector2(0, -0.12), Vector2(1, 0.03), Vector2(0.94, 0.13), Vector2(0.76, 0.23), Vector2(0, 0.31)]:
				var row := PackedVector3Array()
				for tip: int in 5:
					# A rounded point, then the hollow before the next one.
					for edge: Vector2 in [Vector2(-10, 0.46), Vector2(0, 0.53), Vector2(10, 0.46), Vector2(36, 0.24)]:
						var angle: float = deg_to_rad(tip * 72 - 45 + edge.x)
						var r: float = step.x * edge.y
						row.append(Vector3(sin(angle) * r, step.y, -cos(angle) * r))
				rows.append(row)
			kit.skin(rows, [Color("#f18929"), Color("#f99718"), Color("#ffc32a"), Color("#ffda52")], true, RoundKit.GLOW)
			kit.ring(0.605, 0.032, Color("#e5d3ac"), Vector3.UP * 0.045, Vector3.ZERO, 16, RoundKit.GLOW)
