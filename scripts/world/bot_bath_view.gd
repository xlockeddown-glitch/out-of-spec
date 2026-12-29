class_name BotBathView
extends Node3D

const INK := Color("243752")
const FOAM := Color("f4fffa")
const WATER := Color("67dced")
const HONEY := Color("ffbe49")
const ROSE := Color("fa8977")
const LEAF := Color("83cd50")
const TIN := Color("91abc2")
const MUD := Color("a6452d")
const PAINT := [Color("67d8bf"), Color("ffad56"), Color("b9a2ee")]

# The page looks square on at the very same parts as the walking view.
class Bot extends Node3D:
	var shell: MeshInstance3D
	var eyes: MeshInstance3D
	var patches: Array[MeshInstance3D] = []
	var gift: MeshInstance3D
	var targets: Array[Vector3] = []
	var drops: Array[MeshInstance3D] = []
	var face: float
	var wide: float
	var style: int
	var duck: bool

	func build(row: Dictionary) -> void:
		style = row.style
		duck = row.duck
		wide = 0.74 if style == 0 else 0.62
		face = 0.62 if style == 1 else 0.51
		shell = RoundKit.node(self, "Bot", "bath_%d_%s" % [style, duck], _body)
		eyes = RoundKit.node(shell, "Awake", "bath_smile", _smile, Vector3(0, face, 0.246))
		gift = RoundKit.node(self, "Thanks", "bath_seeds", _packet)
		gift.hide()
		for i: int in BotBath.PATCHES:
			var p := Vector3((i % 3 - 1) * wide * 0.31, lerpf(face + 0.086, 0.225, (i / 3) * 0.5), 0.232)
			var mud := RoundKit.node(shell, "Mud", "bath_mud%d" % (i % 4), _mud.bind(i % 4), p)
			patches.append(mud)
		wash(0)

	func _body(k: RoundKit) -> void:
		var paint: Color = PAINT[style]
		for sign_x: int in [-1, 1]:
			k.box(Vector3(0.16, 0.2, 0.37), INK, Vector3(sign_x * 0.19, 0.1, 0), Vector3.ZERO, 0.07, 0.075)
			k.can(0.071, 0.071, 0.04, TIN, Vector3(sign_x * 0.25, 0.1, 0), Vector3(0, 0, -90 * sign_x))
			k.ball(Vector3(0.15, 0.22, 0.17), paint, Vector3(sign_x * 0.29, 0.26, 0.07))
		k.box(Vector3(0.55, face - 0.08, 0.4), FOAM, Vector3(0, face * 0.5 + 0.09, 0), Vector3.ZERO, 0.15, 0.095)
		k.box(Vector3(0.39, 0.16, 0.05), paint, Vector3(0, 0.23, 0.19))
		for i: int in 3:
			k.ball(Vector3(0.045, 0.045, 0.024), HONEY if i == 1 else FOAM, Vector3((i - 1) * 0.08, 0.23, 0.215))
		k.box(Vector3(wide, 0.44, 0.45), paint, Vector3.UP * face, Vector3.ZERO, 0.19, 0.17)
		k.box(Vector3(0.53, 0.27, 0.1), INK, Vector3(0, face, 0.194), Vector3.ZERO, 0.049)
		for side: int in [-1, 1]:
			k.ball(Vector3(0.074, 0.039, 0.025), ROSE, Vector3(0.181 * side, face - 0.057, 0.24))
			k.box(Vector3(0.079, 0.019, 0.021), FOAM, Vector3(0.118 * side, face, 0.244))
		if style == 2:
			k.can(0.096, 0.13, 0.118, MUD, Vector3.UP * 0.715)
			k.can(0.148, 0.148, 0.045, ROSE, Vector3.UP * 0.81)
			for side: int in [-1, 1]:
				k.ball(Vector3(0.18, 0.075, 0.1), LEAF, Vector3(side * 0.072, 0.885, 0), Vector3(0, 0, side * 28))
		else:
			k.can(0.021, 0.021, 0.093, INK, Vector3.UP * (face + 0.21))
			k.ball(Vector3.ONE * 0.103, ROSE, Vector3.UP * (face + 0.306))
		if duck:
			k.frame = RoundKit.pose(Vector3(wide * 0.41, face + 0.15, 0.096), Vector3(0, -20, -18))
			k.ball(Vector3(0.19, 0.12, 0.15), HONEY)
			k.ball(Vector3.ONE * 0.135, HONEY, Vector3(-0.039, 0.077, 0.014))
			k.ball(Vector3(0.1, 0.042, 0.076), ROSE, Vector3(-0.103, 0.061, 0.055))
			k.ball(Vector3.ONE * 0.026, INK, Vector3(-0.053, 0.092, 0.077))

	func _smile(k: RoundKit) -> void:
		for side: int in [-1, 1]:
			k.ball(Vector3(0.08, 0.128, 0.04), FOAM, Vector3(0.118 * side, 0, 0))
			k.ball(Vector3(0.044, 0.077, 0.02), INK, Vector3(0.118 * side, 0, 0.015))
			k.ball(Vector3.ONE * 0.019, FOAM, Vector3(0.118 * side - 0.009, 0.016, 0.023))
		k.tube([Vector3(-0.04, -0.044, 0), Vector3(0, -0.069, 0), Vector3(0.04, -0.044, 0)], 0.011, FOAM)

	func _mud(k: RoundKit, n: int) -> void:
		var clay := MUD.lightened(n * 0.043)
		k.ball(Vector3(0.324, 0.302, 0.18), clay)
		for i: int in 5:
			var a := Vector2.from_angle(i * TAU / 5 + n)
			k.ball(Vector3(0.105, 0.13, 0.095), clay, Vector3(a.x * 0.105, a.y * 0.108, 0.04))
		k.ball(Vector3(0.082, 0.042, 0.034), clay.lightened(0.21), Vector3(-0.05, 0.053, 0.079), Vector3(0, 0, 28))
		k.ball(Vector3.ONE * 0.032, clay.darkened(0.2), Vector3(0.061, -0.032, 0.08))

	func _packet(k: RoundKit) -> void:
		k.box(Vector3(0.29, 0.26, 0.12), HONEY, Vector3.UP * 0.13)
		k.box(Vector3(0.3, 0.049, 0.13), ROSE, Vector3.UP * 0.24)
		for side: int in [-1, 1]:
			k.ball(Vector3(0.108, 0.053, 0.027), LEAF, Vector3(0.04 * side, 0.126, 0.06), Vector3(0, 0, side * 42))

	func wash(clean: int) -> void:
		eyes.visible = clean == BotBath.CLEAN
		for i: int in patches.size():
			patches[i].visible = not (clean & (1 << i))

	func leave(t: float, page: bool) -> void:
		wash(BotBath.CLEAN)
		var still := GameSettings.reduced_effects()
		var roll := 0.0 if still else smoothstep(1.4, 2.65, t)
		shell.rotation.y = 0.0 if still else sin(t * 33) * 0.53 * smoothstep(0.13, 0.29, t) * (1 - smoothstep(1.04, 1.35, t)) + roll * 1.48
		shell.position.x = 0.0 if still else roll * (1.12 if page else 0.49)
		shell.visible = page if still else roll < 1.0
		gift.visible = still or roll > (0.49 if page else 0.91)
		gift.position = Vector3(-0.32, 0, 0.29) if still and page else Vector3.ZERO
		if not page:
			shell.transparency = smoothstep(0.58, 1, roll)
			eyes.transparency = shell.transparency
		_spray(-1.0 if still else t)

	func _spray(t: float) -> void:
		if t >= 0.24 and t <= 1.55 and drops.is_empty():
			for i: int in 20:
				drops.append(RoundKit.node(self, "Splash", "bath_drop", func(k: RoundKit) -> void:
					k.ball(Vector3(0.058, 0.083, 0.058), WATER)
					k.ball(Vector3.ONE * 0.029, FOAM, Vector3(-0.014, 0.019, 0.012))))
		for i: int in drops.size():
			var u := (t - 0.24 - (i % 6) * 0.105) / 0.75
			drops[i].visible = u > 0 and u < 1
			if drops[i].visible:
				var way := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * 0.86
				var aim := targets[i % targets.size()] if i < targets.size() * 3 else way
				drops[i].position = Vector3.UP.lerp(aim, u) * Vector3(1, 0.54, 1) + Vector3.UP * (1.58 * u * (1 - u))

var walk: DomeWalk
var bot: Bot
var click := Clickable.new()
var day := -1
var leaving := -1.0
var age := 0.0

func _ready() -> void:
	walk = get_parent()
	top_level = true
	name = "BotBath"
	RoundKit.node(self, "TinTub", "bath_tub", _tub, Vector3(-0.426, 0, 0))
	click.name = "BathClick"
	click.hint = "Muddy garden bot"
	click.verb = "Give a bath"
	click.collision_layer = 8
	click.collision_mask = 0
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.23, 0.79, 0.55)
	hit.shape = box
	hit.position.y = 0.395
	click.add_child(hit)
	add_child(click)
	CoopWalkers.pick_shown.connect(_pose)
	walk.measured.connect(place)
	GameState.bot_baths_changed.connect(refresh)
	GameState.farm_loaded.connect(reset)
	GameState.world_seed_changed.connect(reset)
	reset()

func _tub(k: RoundKit) -> void:
	k.can(0.185, 0.231, 0.243, TIN)
	k.ring(0.226, 0.02, FOAM, Vector3.UP * 0.24)
	k.can(0.208, 0.208, 0.02, WATER, Vector3.UP * 0.237)
	for i: int in 9:
		var p := Vector2.from_angle(i * 2.4) * 0.151
		k.ball(Vector3.ONE * (0.08 + (i % 3) * 0.028), FOAM, Vector3(p.x, 0.265, p.y))
	k.box(Vector3(0.216, 0.104, 0.136), HONEY, Vector3.UP * 0.289, Vector3(0, 27, 9))

func place() -> void:
	var at := BotBath.place(walk)
	visible = at.is_finite()
	if visible:
		global_position = Vector3(at.x, 0, at.y)
	refresh()

func reset() -> void:
	day = -1
	place()

func refresh() -> void:
	if day != GameClock.get_day_index():
		day = GameClock.get_day_index()
		leaving = -1.0
		if bot:
			bot.free()
		bot = Bot.new()
		add_child(bot)
		bot.position.x = 0.218
		bot.build(BotBath.deal(GameState.world_seed, day))
		age = 0
	click.enabled = visible and not BotBath.done(GameState.bot_baths, day, GameState.local_player_id)
	if not click.enabled and leaving < 0:
		bot.leave(3, false)


func _pose(_who: String, room: String, _id: String, phase: String, _mode: int) -> void:
	if room != "bath" or phase != "cheer" or leaving >= 0 or not visible:
		return
	leaving = 0.0
	bot.targets.clear()
	# Aim below the waist. Everyone within reach gets a share of the rinse.
	for actor: WalkerModel in [walk.model] + walk.friends.values():
		var to := bot.to_local(actor.global_position)
		if actor.is_visible_in_tree() and to.length() <= WalkArea.REACH_M:
			bot.targets.append(to + Vector3.UP * 0.86)

func _actor(who: String, actor: WalkerModel) -> void:
	actor.bath_at = bot.global_position if visible and who in CoopWalkers.bath_poses else Vector3.INF

func _process(delta: float) -> void:
	_actor(GameState.local_player_id, walk.model)
	for who: String in walk.friends:
		_actor(who, walk.friends[who])
	if leaving >= 0:
		leaving += delta
		bot.leave(leaving, false)
		if leaving < 2.7:
			return
		leaving = -1
		age = 0
		refresh()
	var mask := 0
	var washing := false
	for play: Dictionary in CoopWalkers.bath_poses.values():
		if play.phase == "rub":
			washing = true
			mask |= int(play.clean)
	if not click.enabled and not washing:
		if bot.shell.visible:
			bot.leave(3, false)
		return
	age += delta
	bot.shell.show()
	bot.shell.rotation.y = 0
	bot.shell.position.x = 0
	bot.shell.transparency = 0
	bot.eyes.transparency = 0
	bot.gift.hide()
	bot.wash(mask)
	bot.position.z = 0.0 if GameSettings.reduced_effects() else -0.46 * (1 - smoothstep(0, 0.84, age))
