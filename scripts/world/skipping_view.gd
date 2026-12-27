extends Node3D
## The first snapshot already happened. Only newly spent slots make a splash.

const Rules: GDScript = preload("res://scripts/world/skipping_stones.gd")
const HONEY := Color("#ffb251")
const PEACH := Color("#e36a53")
const CREAM := Color("#fff1bd")

var sites: Array[Vector2] = []
var day: int = -1
var loose := MultiMesh.new()
var cairn := MeshInstance3D.new()
var _seen: Dictionary = {}
## Set by the round that owns the key: true when a press would take a stone.
var usable: Callable
var _flights := Node3D.new()
var _plip := AudioStreamWAV.new()


func _ready() -> void:
	loose.transform_format = MultiMesh.TRANSFORM_3D
	loose.mesh = RoundKit.made("flat_stone", _draw.bind(1))
	loose.instance_count = Rules.COUNT
	var group := MultiMeshInstance3D.new()
	group.multimesh = loose
	add_child(group)
	add_child(cairn)
	add_child(_flights)
	# A small rising bubble, with a soft attack and a quick tail.
	var samples := PackedByteArray()
	samples.resize(3200)
	for i: int in 1600:
		var t: float = i / 16000.0
		samples.encode_s16(i * 2, int(22000 * sin(TAU * t * (480 + 4000 * t)) * minf(t * 300, 1) * exp(-60 * t)))
	_plip.format = AudioStreamWAV.FORMAT_16_BITS
	_plip.mix_rate = 16000
	_plip.data = samples
	GameState.farm_loaded.connect(reset)
	GameState.world_seed_changed.connect(reset)
	GameState.pucker_changed.connect(reset)
	GameState.skipping_changed.connect(refresh)
	reset()


static func _draw(kit: RoundKit, count: int) -> void:
	for i: int in count:
		var width := 1.0 - 0.055 * i
		kit.frame = RoundKit.pose(Vector3(sin(i * 1.9) * 0.065, i * 0.153, 0), Vector3(0, 43 * i, sin(i * 3.8) * 6))
		kit.frame.basis = kit.frame.basis.scaled_local(Vector3(width, 1, width * 0.8))
		var tint := PEACH if i % 2 == 0 else HONEY
		kit.lathe([Vector2.ZERO, Vector2(0.29, 0.012), Vector2(0.37, 0.074), Vector2(0.35, 0.11),
			Vector2(0.25, 0.16), Vector2(0, 0.175)], [PEACH, tint, CREAM, HONEY, CREAM], Vector3.ZERO, Vector3.ZERO, 10)


func reset() -> void:
	day = -1
	refresh()


func refresh() -> void:
	var taken: Dictionary = Rules.slots(GameState)
	var fresh: bool = day != GameClock.get_day_index()
	if fresh:
		for old: Node in _flights.get_children():
			old.free()
		day = GameClock.get_day_index()
		sites.clear()
		if Rules.open(GameState):
			sites = Rules.for_day(GameState.world_seed, day)
		_seen.clear()
	var left: int = 0
	for i: int in sites.size():
		if not taken.has(i):
			var at := PuckerLook.on_ground(sites[i]) + Vector3.UP * 0.035
			loose.set_instance_transform(left, Transform3D(Basis(Vector3.UP, i * 1.7), at))
			left += 1
		elif taken[i].size() == 4 and not _seen.has(i):
			_seen[i] = true
			if not fresh:
				_launch(taken[i])
	loose.visible_instance_count = left
	var count: int = GameState.skip_records.get("hops", 0)
	cairn.visible = count > 0 and not sites.is_empty()
	if cairn.visible:
		cairn.position = PuckerLook.on_ground(Rules.CAIRN)
		cairn.mesh = RoundKit.made("cairn_%d" % count, _draw.bind(count))


func mark_stones(signs: PickupGlint, foot: Vector2) -> void:
	if sites.is_empty() or day != GameClock.get_day_index():
		return
	var use := target()
	# A held stone means the key throws, and a busy round or panel takes nothing.
	if use.has("throw") or (usable.is_valid() and not usable.call()):
		return
	var taken: Dictionary = Rules.slots(GameState)
	for i: int in sites.size():
		if not taken.has(i):
			signs.mark(PuckerLook.on_ground(sites[i]), foot, use.get("slot") == i, false, _lean(sites[i]))


static func _lean(at: Vector2) -> Vector3:
	return PickupGlint.tilt(at, func(spot: Vector2) -> float: return PuckerLook.on_ground(spot).y)


func target() -> Dictionary:
	var who: String = GameState.local_player_id
	var foot := ClaimCase.foot_of(GameState, who)
	if sites.is_empty() or foot.distance_to(PuckerLake.CENTER) > 17.0 or GameState._walkers().is_in_area(who):
		return {}
	var taken: Dictionary = Rules.slots(GameState)
	if Rules.at_edge(GameState, who):
		for i: int in taken:
			if taken[i] == [who] and not Rules.flight(GameState, who, 9).is_empty():
				return {"verb": "Skip a stone", "slot": i, "throw": true}
	var hint: bool = false
	if Rules.at_edge(GameState, who):
		hint = taken.values().has([who])
	var nearest: float = Forage.REACH_M
	var use: Dictionary = {}
	for i: int in sites.size():
		var gap := foot.distance_to(sites[i])
		if gap <= nearest and not taken.has(i):
			nearest = gap
			use = {"verb": "Pick up flat stone", "slot": i}
	if cairn.visible and foot.distance_to(Rules.CAIRN) <= nearest:
		return {"verb": "Look at cairn"}
	# Last: a stone in the pocket and no way to throw it from here.
	if use.is_empty() and hint:
		return {"verb": "Try the north shore" if foot.y > Rules.NORTH_LINE_Y else "Try a clearer stretch", "hint": true}
	return use


static func _ripple(kit: RoundKit) -> void:
	kit.lathe([Vector2(0.43, 0), Vector2(0.48, 0.012), Vector2(0.53, 0)], [Color("#fffad9")], Vector3.ZERO, Vector3.ZERO, 14)


func _launch(row: Array) -> void:
	var flight := Node3D.new()
	_flights.add_child(flight)
	var stone := RoundKit.node(flight, "Skipping", "flat_stone", _draw.bind(1))
	stone.scale = Vector3.ONE * 0.6
	var sound := AudioStreamPlayer3D.new()
	sound.stream = _plip
	sound.max_distance = PuckerLook.NEAR_M
	sound.volume_db = -9
	flight.add_child(sound)
	var start: Vector2 = row[2]
	var finish: Vector2 = row[3]
	var count: int = row[1]
	var motion := flight.create_tween()
	var last := PuckerLook.on_water(start, 0.85)
	stone.position = last
	for i: int in count:
		var share := (1.0 - pow(0.84, i + 1)) / (1.0 - pow(0.84, count))
		var next := PuckerLook.on_water(start.lerp(finish, share), 0.045)
		motion.tween_method(_hop.bind(stone, last, next, 0.4 * pow(0.82, i)), 0.0, 1.0, 0.34 - i * 0.018)
		motion.tween_callback(_splash.bind(flight, sound, next, i))
		last = next
	motion.tween_callback(stone.hide)
	if row[0] == GameState.local_player_id:
		var result: String = "1 hop!" if count == 1 else "%d hops!" % count
		motion.tween_callback(func() -> void: GameState.phone_message.emit(result))
	motion.tween_interval(0.4)
	motion.tween_callback(flight.queue_free)


func _hop(t: float, stone: Node3D, start: Vector3, end: Vector3, height: float) -> void:
	stone.position = start.lerp(end, t) + Vector3.UP * 4 * height * t * (1.0 - t)


func _splash(flight: Node3D, sound: AudioStreamPlayer3D, at: Vector3, i: int) -> void:
	sound.position = at
	sound.pitch_scale = 1.0 + 0.045 * i
	sound.play()
	for ring: int in (1 if GameSettings.reduced_effects() else 2):
		var ripple := RoundKit.node(flight, "Ripple", "skip_ring", _ripple, at)
		ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ripple.scale = Vector3.ONE * 0.1
		var spread := ripple.create_tween()
		spread.tween_property(ripple, "scale", Vector3.ONE * (1.0 - ring * 0.38), 0.35)
		spread.parallel().tween_property(ripple, "transparency", 1.0, 0.25).set_delay(0.1)
		spread.tween_callback(ripple.queue_free)
