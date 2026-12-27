extends Node3D

const G: GDScript = preload("res://scripts/world/glow_gnats.gd")
const BARK := Color("#99535a")
const GOLD := Color("#ffb546")
const CREAM := Color("#fffac0")
const COLOURS: Array[Color] = [Color("#fcff78"), Color("#64ffcc"), Color("#ff98ce")]
const TIPS: Array[Vector3] = [Vector3(-1.18, 2.4, 0), Vector3(1.14, 2.7, 0),
	Vector3(-0.81, 3.5, -0.3), Vector3(0.85, 3.8, -0.2), Vector3(0, 4.45, 0)]
const RELEASE: int = -3
const NO_JAR: int = -4
# The words grow up from this point (2.2 m above it, then a lift). It is 3 m in front of the
# shelf (toward the camera) and a little under ground, so the words fall on the trunk's foot
# and not on the blossoms.
const PROMPT_AT := Vector3(2.12, -1.5, 2.12)
const CLOSED: String = "The night ended. The jar is back."
const LOST: String = "The jar is back at the tree."
const LOST_FULL: String = "The jar is back at the tree. The gnats flew home."
const SIGHT_REACH: float = 6.0
const NO_JAR_LINE: String = "Glow gnat. Jars are at the GLOW GNATS tree."
signal line(text: String)
var walkers: FarmWalkers
var tree := MeshInstance3D.new()
var sign := ZoomLabel.new()
var names := ZoomLabel.new()
var halo := MeshInstance3D.new()
var jars: Dictionary[String, MeshInstance3D] = {}
var flies: Array[MeshInstance3D] = []
var spots: Array[Vector2] = []
var day: int = -1
var pending: int = 0
var asking: bool = false
var clock: float = 0.0
var hum := AudioStreamPlayer.new()
var chime := AudioStreamPlayer.new()
var _held: int = 0
var _paid: int = 0
var _had: int = -1
var _returning: bool = false
var _reduced: bool = false
var _time: Array[float] = [0, 0, 0, 0, 0]
var _from: Array[Vector3] = []
var _kinds: Array[int] = []
var _load_id: int = 0
var _sight_done: bool = false
var _sight_seed: int = -1
var _sight_player: String = ""
var _no_jar_slot: int = -1
## The farm says whether its log is on screen.
var can_show: Callable

func _ready() -> void:
	name = "GlowGnats"
	tree.name = "Tree"
	add_child(tree)
	tree.rotation.y = PI / 4
	var body := StaticBody3D.new()
	body.name = "Shelf"
	tree.add_child(body)
	var solid := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.35, 1.4, 0.74)
	solid.shape = box
	solid.position.y = 0.7
	body.add_child(solid)
	for label: ZoomLabel in [sign, names]:
		label.font_size = 44
		label.pixel_size = 0.012
		ZoomLabel.dress(label, CREAM)
		label.add_to_group(ZoomLabel.GROUP)
		tree.add_child(label)
	# Above the top blossom (tip 4.45 + bloom), never over the boughs.
	sign.position.y = 6.4
	sign.text = "GLOW GNATS"
	names.position = Vector3(2.7, 1.45, 0)
	halo.mesh = RoundKit.made("gnat_halo", func(kit: RoundKit) -> void:
		kit.ball(Vector3.ONE * 1.15, CREAM, Vector3.ZERO, Vector3.ZERO, 8))
	halo.material_override = _clear(0.19)
	for i: int in 5:
		var fly := MeshInstance3D.new()
		add_child(fly)
		fly.rotation_degrees = Vector3(-32, 45, 0)
		fly.add_child(halo if i == 0 else halo.duplicate())
		flies.append(fly)
		_from.append(Vector3.ZERO)
		_kinds.append(0)
	add_child(hum)
	add_child(chime)
	hum.stream = PlaceSounds.AIRS[&"hum"]
	hum.pitch_scale = 1.8
	chime.stream = preload("res://assets/sounds/cave_chime.wav")
	chime.volume_db = -18
	chime.pitch_scale = 1.6
	for changed: Signal in [GameState.gnats_changed, GameState.structures_changed, GameState.crops_changed,
			GameState.terrain_changed, GameState.stone_changed, GameState.world_seed_changed]:
		changed.connect(refresh)
	# Names change with the loadouts, and a twin's "(2)" tag with who is here. These outlive the view.
	GameState.loadouts_changed.connect(refresh)
	CoopSession.player_joined.connect(_on_roster)
	CoopSession.player_left.connect(_on_roster)
	GameState.farm_loaded.connect(_load)
	_load()

func _on_roster(_player_id: String) -> void:
	refresh()

func _exit_tree() -> void:
	for roster: Signal in [CoopSession.player_joined, CoopSession.player_left]:
		if roster.is_connected(_on_roster):
			roster.disconnect(_on_roster)

func _load() -> void:
	_load_id += 1
	asking = false
	pending = 0
	day = -1
	_had = -1
	_returning = false
	_sight_done = false
	_sight_seed = -1
	_sight_player = ""
	_no_jar_slot = -1
	# Warm the routes while the farm loads: the fixed cells take about 0.4 s to build, the walk 15 ms.
	G.reachable(GameState, FarmBorders.open_ground(GameState.world_seed))
	refresh()

func refresh() -> void:
	var who: String = GameState.local_player_id
	var today: int = GameClock.get_day_index() if GameState.forage_night() else -1
	var here: Vector2 = G.shelf(GameState)
	tree.position = Vector3(here.x, 0, here.y)
	var jar: Dictionary = GameState.gnat_jars.get(who, {})
	if day >= 0 and day != today and not asking and (pending or jars.has(who)):
		line.emit(reply(day, pending, ZonePresence.NO_ANSWER) if pending else CLOSED)
	if pending and not asking and (jar.is_empty() or (pending & G.done(GameState, who, day)) == pending):
		pending = 0
	var held: int = jar.mask if jar.get("day") == today else 0
	# A jar that vanishes in the same night, not by putting it back, was lost to the rover or the ground.
	var jar_now: int = held if jar.get("day") == today else -1
	if _had >= 0 and jar_now < 0 and today == day and not asking and not _returning:
		line.emit(LOST_FULL if _had > 0 else LOST)
	if jar_now < 0:
		_returning = false
	_had = jar_now
	var paid: int = G.done(GameState, who, today)
	spots.clear()
	if today >= 0:
		spots = G.spots(GameState, today)
	_reduced = GameSettings.reduced_effects()
	for i: int in flies.size():
		var bit: int = 1 << i
		var caught: bool = held & bit and not (_held & bit)
		var home: bool = paid & bit and not (_paid & bit)
		if today != day or _reduced:
			_time[i] = 0
		elif caught or home:
			_from[i] = jars[who].position if home and jars.has(who) else flies[i].position
			_time[i] = 0.45
		if caught and today == day:
			chime.play()
			line.emit(G.KINDS[_kinds[i]])
		if i < spots.size() and not ((paid | held) & bit):
			_kinds[i] = G.next_kind(GameState, who, i)
		flies[i].mesh = fly_mesh(_kinds[i], _reduced and not (paid & bit))
		flies[i].visible = i < spots.size() and not (held & bit)
	day = today
	_held = held
	_paid = paid
	var stage: int = G.stage(GameState.gnat_total)
	tree.mesh = _glass(RoundKit.made("gnat_tree%d" % stage, _tree.bind(stage)))
	names.visible = stage == 5
	if names.visible:
		var leaders: Array = GameState.gnat_books.keys()
		# Ties go by id, so host and guests show the same names in the same order.
		leaders.sort_custom(func(a: String, b: String) -> bool:
			var x: int = GameState.gnat_books[a].total
			var y: int = GameState.gnat_books[b].total
			return a.naturalcasecmp_to(b) < 0 if x == y else x > y)
		var board: PackedStringArray = []
		for id: String in leaders.slice(0, 3):
			board.append(Loadout.clean_name(CoopUI.player_name(id)))
		names.text = "\n".join(board)

func mark_flies(signs: PickupGlint, foot: Vector2, chosen: Dictionary) -> void:
	if day < 0 or pending or GameState.gnat_jars.get(GameState.local_player_id, {}).get("day") != day:
		return
	for i: int in spots.size():
		if not ((_held | _paid) & (1 << i)):
			signs.mark(ForageView._ground(spots[i]), foot, chosen.get("gnat") == i, false, ForageView.lean(spots[i]))


# Early: only what is worth E before the rover and the ping map, so not the daytime line.
func target(early: bool = false) -> Dictionary:
	var who: String = GameState.local_player_id
	if RoverController.input_blocked or PlaytestNotes.is_typing() or not G.outside(GameState, who):
		return {}
	var at: Vector2 = ClaimCase.foot_of(GameState, who)
	var has_jar: bool = GameState.gnat_jars.get(who, {}).get("day") == day
	if at.distance_to(Vector2(tree.position.x, tree.position.z)) <= G.SHELF:
		if early and day < 0:
			return {}
		var slot: int = RELEASE if pending or _held else (G.RETURN if has_jar else G.TAKE)
		var verb: String = {RELEASE: "Let them go", G.TAKE: "Take a jar", G.RETURN: "Put the jar back"}[slot]
		return {"gnat": slot, "verb": verb if day >= 0 else "They come out after dark.", "at": tree.position + PROMPT_AT, "action": &"interact"}
	if has_jar and not pending:
		for i: int in spots.size():
			if not ((_held | _paid) & (1 << i)) and at.distance_to(spots[i]) <= G.REACH:
				return {"gnat": i, "verb": "Catch the gnat", "at": flies[i].position, "action": &"interact"}
	return {}


## Only words, so the farm asks for it when nothing else wants the press.
func no_jar_target() -> Dictionary:
	var who: String = GameState.local_player_id
	if day < 0 or pending or RoverController.input_blocked or PlaytestNotes.is_typing() or not G.outside(GameState, who) \
			or GameState.gnat_jars.get(who, {}).get("day") == day:
		return {}
	var at: Vector2 = ClaimCase.foot_of(GameState, who)
	for i: int in spots.size():
		if not ((_held | _paid) & (1 << i)) and at.distance_to(spots[i]) <= G.REACH:
			_no_jar_slot = i
			return {"gnat": NO_JAR, "verb": NO_JAR_LINE, "at": flies[i].position, "action": &"interact"}
	return {}

func use(slot: int) -> void:
	if slot == NO_JAR:
		if not no_jar_target().is_empty():
			line.emit(NO_JAR_LINE)
		return
	if asking or day < 0 or target().get("gnat") != slot:
		return
	asking = true
	var book: int = _load_id
	var sent: int = day
	var mask: int = pending if pending else _held
	var result: String
	if slot == RELEASE:
		pending = mask
		result = await FarmCommands.request(&"let_gnats_go", [sent, mask])
	else:
		_returning = slot == G.RETURN
		result = await FarmCommands.request(&"gnat_jar", [sent, slot])
	if book != _load_id:
		return
	asking = false
	if result != "":
		_returning = false
	if slot == RELEASE:
		result = reply(sent, mask, result)
	if result != "":
		line.emit(result)

func reply(sent: int, mask: int, result: String) -> String:
	pending = 0
	var closed: bool = sent != GameClock.get_day_index() or not GameState.forage_night()
	if result in ["", G.ALREADY] or (G.done(GameState, GameState.local_player_id, sent) & mask) == mask:
		return "Saved before the night ended." if closed else "Safe in the tree."
	if result in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		if closed:
			return "The night ended without an answer. Check your notebook."
		pending = mask
		return "No answer yet. Try again."
	return "The night ended. That release wasn't saved." if closed else G.REFUSED

func _process(delta: float) -> void:
	clock += delta
	if day != (GameClock.get_day_index() if GameState.forage_night() else -1) or _reduced != GameSettings.reduced_effects():
		refresh()
	for who: String in jars.keys():
		if GameState.gnat_jars.get(who, {}).get("day") != day or not G.outside(GameState, who):
			jars[who].queue_free()
			jars.erase(who)
	if day < 0:
		hum.stop()
		return
	for who: String in GameState.gnat_jars:
		if GameState.gnat_jars[who].day != day or not G.outside(GameState, who):
			continue
		var person: Node3D = walkers.pet_target(who)
		var model: WalkerModel = person.model if person is Walker else person as WalkerModel
		if model == null:
			continue
		if not jars.has(who):
			jars[who] = MeshInstance3D.new()
			add_child(jars[who])
			jars[who].rotation.y = PI / 4
		jars[who].mesh = jar_mesh(G.count(GameState.gnat_jars[who].mask))
		jars[who].position = model._hands[1].global_position + Vector3(0.14, -0.33, 0.14)
	var ear: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	var distance: float = 6
	var near: bool = false
	for i: int in spots.size():
		var p: Vector2 = spots[i]
		var fly: MeshInstance3D = flies[i]
		var bit: int = 1 << i
		_time[i] = maxf(0, _time[i] - delta)
		fly.visible = not (_held & bit) or _time[i] > 0
		if not fly.visible:
			continue
		var phase: float = clock + i * 1.7
		var end := Vector3(p.x, Terrain.height(p, GameState.dug) + 1.15, p.y)
		var scale_m: float = 1
		if _paid & bit:
			end = tree.to_global(TIPS[i] + Vector3(0, -0.3, 0.35))
			scale_m = 0.64
		elif _held & bit:
			end = jars[GameState.local_player_id].position + Vector3.UP * 0.22 if jars.has(GameState.local_player_id) else _from[i]
			scale_m = _time[i] * 2
		else:
			var gap: float = ear.distance_to(p)
			distance = minf(distance, gap)
			if gap <= SIGHT_REACH:
				near = true
			if not _reduced:
				end += Vector3(cos(phase), sin(phase * 1.3), 0) * 0.32
				var beat: float = fmod(phase, 3.6)
				if beat < (1 + _kinds[i] % 4) * 0.5:
					scale_m += 0.42 * sin(beat * TAU * 2)
		var t: float = _time[i] / 0.45
		fly.position = end.lerp(_from[i], t) + Vector3.UP * sin(t * PI) * 0.65
		fly.scale = Vector3.ONE * scale_m
	if near:
		_tell_first_sight()
	hum.volume_linear = (6 - distance) * 0.009
	if distance < 6 and not hum.playing:
		hum.play()
	elif distance >= 6:
		hum.stop()

func _tell_first_sight() -> void:
	var who: String = GameState.local_player_id
	if who == "" or (_sight_done and _sight_seed == GameState.world_seed and _sight_player == who):
		return
	if not G.outside(GameState, who) or CoopWalkers.rolling.has(who):
		return
	# tell() spends the tip for good, so wait until the words can be read.
	if SceneSwitcher.swap_pending() or (can_show.is_valid() and not can_show.call()):
		return
	if GameState.gnat_jars.get(who, {}).get("day") == day or int(GameState.gnat_books.get(who, {}).get("total", 0)) > 0:
		return
	if RoverController.input_blocked or PlaytestNotes.is_typing() or (is_inside_tree() and QuestsUI.other_panel_open(get_tree())):
		return
	var tip: String = HazardHints.tell(&"glow_gnats", who)
	_sight_done = true
	_sight_seed = GameState.world_seed
	_sight_player = who
	if tip != "":
		line.emit(tip)

static func _clear(alpha: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = RoundKit._material(RoundKit.GLOW).duplicate()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, alpha)
	return mat

static func _glass(mesh: ArrayMesh) -> ArrayMesh:
	if mesh.surface_get_material(1) == RoundKit._material(RoundKit.GLASS):
		mesh.surface_set_material(1, _clear(0.36))
	return mesh

static func _jar(kit: RoundKit, n: int) -> void:
	kit.lathe([Vector2.ZERO, Vector2(0.19, 0), Vector2(0.23, 0.06), Vector2(0.23, 0.4),
		Vector2(0.15, 0.47)], [Color("#8eefff")], Vector3.ZERO, Vector3.ZERO, 8, RoundKit.GLASS)
	kit.can(0.19, 0.19, 0.06, CREAM, Vector3.UP * 0.46, Vector3.ZERO, 8, 0)
	kit.can(0.13, 0.16, 0.1, GOLD, Vector3.UP * 0.52, Vector3.ZERO, 8, 0)
	for i: int in n:
		kit.ball(Vector3.ONE * 0.102, CREAM, Vector3((i % 3 - 1) * 0.13, 0.14 + (i / 3) * 0.17, 0.09), Vector3.ZERO, 4, RoundKit.GLOW)

static func jar_mesh(n: int) -> ArrayMesh:
	return _glass(RoundKit.made("gnat_jar%d" % n, _jar.bind(n)))

static func _tree(kit: RoundKit, stage: int) -> void:
	kit.tube([Vector3.ZERO, Vector3(-0.14, 1, 0), Vector3(0.22, 1.65, 0), Vector3(-0.13, 2.6, 0),
		Vector3(0.16, 3.3, 0), TIPS[4]], 0.32, BARK, 9, 0.25)
	for i: int in 5:
		var tip: Vector3 = TIPS[i]
		var foot := Vector3(0, tip.y - 0.8, 0)
		kit.tube([foot, tip + Vector3.DOWN * 0.4, tip], 0.16, BARK, 6, 0.52)
		kit.ball(Vector3.ONE * 0.19, BARK, tip, Vector3.ZERO, 6)
		if i < stage:
			for j: int in [-1, 0, 1]:
				kit.ball(Vector3.ONE * (0.53 if j == 0 else 0.37), COLOURS[i % 3],
					tip + Vector3(j * 0.35, 0.18 - abs(j) * 0.2, 0.05), Vector3.ZERO, 7, RoundKit.GLOW)
	kit.ball(Vector3(1.53, 0.23, 0.84), BARK, Vector3(0, 0.79, 0.14), Vector3.ZERO, 10)
	for side: int in [-1, 1]:
		kit.frame = RoundKit.pose(Vector3(side * 0.35, 0.88, 0.24))
		_jar(kit, 0)

static func fly_mesh(id: int, still: bool) -> ArrayMesh:
	return RoundKit.made("glow_%d_%s" % [id, still], func(kit: RoundKit) -> void:
		kit.ball(Vector3.ONE * 0.44, COLOURS[id / 4], Vector3.ZERO, Vector3.ZERO, 8, RoundKit.GLOW)
		for side: int in [-1, 1]:
			kit.ball(Vector3(0.17, 0.39, 0.11), CREAM, Vector3(side * 0.19, 0.2, 0), Vector3(0, 0, -38 * side), 6, RoundKit.GLOW)
		if still:
			for j: int in 1 + id % 4:
				kit.ball(Vector3.ONE * 0.14, CREAM, Vector3(0.2 * (j - (id % 4) * 0.5), 0.59, 0), Vector3.ZERO, 5, RoundKit.GLOW))

# Use the camera ray so neither the dome nor another prop can be clicked through.
func clicked(camera: Camera3D, pixel: Vector2, slot: int) -> bool:
	var on_fly: bool = slot >= 0 or slot == NO_JAR
	if slot == NO_JAR and (_no_jar_slot < 0 or _no_jar_slot >= flies.size()):
		return false
	var at: Vector3 = flies[_no_jar_slot if slot == NO_JAR else slot].position if on_fly else tree.position + Vector3.UP
	var origin: Vector3 = camera.project_ray_origin(pixel)
	var ray: Vector3 = camera.project_ray_normal(pixel)
	var end: Vector3 = origin + ray * ray.dot(at - origin)
	if end.distance_to(at) > (0.72 if on_fly else 0.95):
		return false
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end))
	return hit.is_empty() or hit.collider == tree.get_node("Shelf")
