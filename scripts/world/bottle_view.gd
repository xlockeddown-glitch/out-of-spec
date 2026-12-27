extends Node3D

const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")
const WOOD := Color("#a85738")
const CORK := Color("#efab58")
const GOLD := Color("#ffdb55")
const PAPER := Color("#fff0c0")
const CORAL := Color("#ff525c")
const GLASS := Color("#45dedc96")
const BASE := Vector3(Rules.BANK.x, -0.4, Rules.BANK.y)
var flag: MeshInstance3D
var rack := MeshInstance3D.new()
var names: Label3D
var bottles: Array[MeshInstance3D] = []
var bell := AudioStreamPlayer3D.new()
var checks: int = 0
var day: int = -1
var _wait: float = 0
var _arrived: int = 0
var _reads := PackedInt32Array()
## Set by the chart that owns the key: true when a press would open it.
var usable: Callable


func _ready() -> void:
	name = "BottlePost"
	var body := StaticBody3D.new()
	body.name = "Jetty"
	body.position = BASE
	body.rotation_degrees.y = 45
	body.collision_mask = 0
	add_child(body)
	var hull := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 3.6, 0.5)
	hull.shape = box
	hull.position.y = 1.8
	body.add_child(hull)
	body.add_child(rack)
	body.add_child(TunnelLook.label("BOTTLE POST", Vector3(0.25, 4.45, 0), GOLD))
	names = TunnelLook.label("", Vector3(2.65, 2.5, 0), PAPER)
	body.add_child(names)
	flag = RoundKit.node(body, "Pennant", "mail_flag", _pennant)
	bell.stream = preload("res://assets/sounds/cave_chime.wav")
	bell.volume_db = -12
	bell.position.y = 3.6
	body.add_child(bell)
	for i: int in 3:
		var bottle := RoundKit.node(self, "Mail%d" % i, "river_mail", _bottle.bind(0), Vector3.ZERO, Vector3(0, 45, 24))
		bottle.scale = Vector3.ONE * 1.55
		_glass(bottle)
		bottles.append(bottle)
	RoundKit.node(self, "Reeds", "mail_reeds", _reeds, Vector3(-50.65, -0.6, 27.62))
	GameState.farm_loaded.connect(reset)
	GameState.bottles_changed.connect(reset)
	GameState.loadouts_changed.connect(_board)
	CoopSession.player_joined.connect(_board.unbind(1))
	CoopSession.player_left.connect(_board.unbind(1))
	reset()


static func _glass(item: MeshInstance3D) -> void:
	var material: StandardMaterial3D = item.mesh.surface_get_material(1).duplicate()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	item.set_surface_override_material(1, material)


func reset() -> void:
	var post: Dictionary = GameState.bottle_post
	_reads = Rules.receipts(post, GameState.local_player_id)
	show_rack(post.get("total", 0))
	refresh()


func show_rack(total: int) -> void:
	var levels: int = Rules.shelves(total)
	rack.mesh = RoundKit.made("mail_rack%d" % levels, _rack.bind(levels))
	if levels > 0:
		_glass(rack)
	names.visible = levels == 5
	_board()


# Names change when someone renames, joins or leaves, so this reruns on those.
func _board() -> void:
	if not names.visible:
		return
	var rows: Dictionary = GameState.bottle_post.get("readers", {})
	var ids: Array = rows.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return a.naturalcasecmp_to(b) < 0 if rows[a].size() == rows[b].size() else rows[a].size() > rows[b].size())
	names.text = "TOP READERS"
	for who: String in ids.slice(0, 3):
		names.text += "\n" + CoopUI.player_name(who)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0:
		refresh()
	var bob: float = 0 if GameSettings.reduced_effects() else 0.045 * sin(Time.get_ticks_msec() * 0.003)
	for bottle: MeshInstance3D in bottles:
		if bottle.visible:
			bottle.position.y = bottle.get_meta(&"water") + bob


func refresh() -> void:
	checks += 1
	_wait = 0.25
	var today: int = GameClock.get_day_index()
	var seen: int = 0
	flag.hide()
	for i: int in bottles.size():
		var at: Vector2 = Rules.position_at(today, i, GameClock.elapsed_days)
		seen += int(at.is_finite())
		bottles[i].visible = at.is_finite() and today * 3 + i not in _reads
		if bottles[i].visible:
			flag.show()
			bottles[i].position = Vector3(at.x, WestRiver.level_m(at) - 0.1, at.y)
			bottles[i].set_meta(&"water", bottles[i].position.y)
	if day == today and seen > _arrived and flag.visible:
		bell.play()
	day = today
	_arrived = seen


func mark_bottles(signs: PickupGlint, foot: Vector2) -> void:
	if not Rules.bank(foot) or _reads.size() >= 10000 or day > PuckerCase.MAX_DAY or day != GameClock.get_day_index() or not flag.visible:
		return
	if usable.is_valid() and not usable.call():
		return
	var scoop := target()
	for i: int in bottles.size():
		if bottles[i].visible:
			var spot := Vector2(bottles[i].position.x, bottles[i].position.z)
			signs.mark(Vector3(spot.x, _surface(spot), spot.y), foot, scoop == i, false, PickupGlint.tilt(spot, _surface))


## What the eye sees: the water, or the bank where it rises above it.
static func _surface(at: Vector2) -> float:
	return maxf(WestRiver.level_m(at), Terrain.height(at, GameState.dug))


func target() -> int:
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if day != GameClock.get_day_index() or not flag.visible or not Rules.bank(foot) or GameState.place_of(GameState.local_player_id) != ZonePresence.FARM or CoopWalkers.is_in_area(GameState.local_player_id) or CoopWalkers.is_riding(GameState.local_player_id):
		return -1
	var nearest: int = -1
	var distance: float = Rules.REACH
	for i: int in bottles.size():
		var at: Vector3 = bottles[i].position
		var gap: float = foot.distance_to(Vector2(at.x, at.z))
		if bottles[i].visible and gap <= distance:
			distance = gap
			nearest = i
	return nearest


static func _bottle(kit: RoundKit, kind: int) -> void:
	var size: float = [0.21, 0.17, 0.35][kind]
	var tint: Color = [GLASS, Color("#79a6ff88"), Color("#ffac6e77")][kind]
	kit.lathe([Vector2.ZERO, Vector2(size * 0.72, 0), Vector2(size, 0.13), Vector2(size * 0.91, 0.29),
		Vector2(0.085, 0.38), Vector2(0.085, 0.48), Vector2(0.11, 0.5)], [tint], Vector3.ZERO, Vector3.ZERO, 8, RoundKit.GLASS)
	kit.can(0.075, 0.085, 0.09, CORK, Vector3.UP * 0.47, Vector3.ZERO, 7, 0)
	if kind == 2:
		kit.ball(Vector3(0.24, 0.065, 0.1), WOOD, Vector3.UP * 0.11, Vector3.ZERO, 7)
		kit.rod(Vector3.UP * 0.1, Vector3.UP * 0.36, 0.015, CORK, 5)
		kit.leaf(0.18, 0.16, PAPER, Vector3(0.02, 0.25, 0), Vector3(90, 0, 0))
	else:
		kit.can(0.067, 0.067, 0.29, PAPER, Vector3(-0.05, 0.05, 0), Vector3(0, 0, -20), 6, 0)
		kit.can(0.073, 0.073, 0.045, CORAL, Vector3(0, 0.18, 0), Vector3(0, 0, -20), 6, 0)


static func _rack(kit: RoundKit, levels: int) -> void:
	for x: float in [-1.04, 1.04]:
		kit.lathe([Vector2(0.17, 0), Vector2(0.19, 0.6), Vector2(0.12, 0.73), Vector2(0.11, 3.57),
			Vector2(0.18, 3.68), Vector2(0.15, 3.84), Vector2(0, 3.95)], [WOOD, CORK, WOOD, CORK, GOLD, CORAL], Vector3.RIGHT * x, Vector3.ZERO, 9)
	for i: int in 5:
		var y: float = 0.63 + i * 0.62
		kit.rod(Vector3(-1.06, y, -0.11), Vector3(1.06, y, -0.11), 0.095, WOOD, 7)
		kit.rod(Vector3(-1.06, y, 0.09), Vector3(1.06, y, 0.09), 0.095, CORK, 7)
		if levels > i:
			for j: int in 3:
				kit.frame = RoundKit.pose(Vector3((j - 1) * 0.59, y + 0.075, 0))
				_bottle(kit, 2 if i == 4 and j == 1 else (i + j) % 2)
			kit.frame = Transform3D.IDENTITY
	kit.rod(Vector3(-1.1, 0.4, 0.19), Vector3(-1.49, 2.55, 0.19), 0.048, PAPER)
	kit.ring(0.4, 0.05, GOLD, Vector3(-1.55, 2.95, 0.19), Vector3(90, 0, 0), 12)
	for i: int in 8:
		kit.rod(Vector3(-1.55 + 0.4 * cos(i * PI / 4), 2.95 + 0.4 * sin(i * PI / 4), 0.19), Vector3(-1.6, 2.68, -0.18), 0.02, PAPER, 4)
	kit.ring(0.22, 0.02, PAPER, Vector3(-1.57, 2.81, 0), Vector3(90, 0, 0), 8)
	kit.rod(Vector3(1.04, 3.63, 0), Vector3(1.4, 3.56, 0), 0.055, WOOD, 6)
	kit.lathe([Vector2(0.32, 0), Vector2(0.21, 0.13), Vector2(0.17, 0.37), Vector2(0, 0.44)], [CORK, GOLD, GOLD], Vector3(1.4, 3.12, 0), Vector3.ZERO, 10)
	kit.ball(Vector3.ONE * 0.1, CORAL, Vector3(1.4, 3.08, 0), Vector3.ZERO, 6)


static func _pennant(kit: RoundKit) -> void:
	kit.rod(Vector3(-1.04, 3.8, 0), Vector3(-1.04, 4.9, 0), 0.045, WOOD)
	kit.cloth([PackedVector3Array([Vector3(-1.04, 4.84, 0), Vector3(-1.5, 4.71, 0.17), Vector3(-2.2, 4.61, 0)]),
		PackedVector3Array([Vector3(-1.04, 4.18, 0), Vector3(-1.5, 4.24, 0.17), Vector3(-2.2, 4.58, 0)])],
		func(_y: int, x: int) -> Color: return CORAL if x == 0 else GOLD)


static func _reeds(kit: RoundKit) -> void:
	for i: int in 8:
		var at := Vector3(i - 4, 0, 4 - i) * 0.2
		kit.rod(at, at + Vector3(0, 0.7 + 0.1 * (i % 3), -0.15), 0.035, Color("#7eb84c"), 4)
		kit.leaf(0.62, 0.11, Color("#b9cf57"), at, Vector3(0, 0, 65))
