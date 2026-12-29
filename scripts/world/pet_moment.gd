class_name PetMoment
extends RefCounted
## Only the host names a pose. Each screen moves its own animals.

const MAX_MS := 32000
const PHASES: Array[String] = ["", "wait", "meet", "home", "happy", "late", "pat", "play", "rare",
	"lean", "spin", "sneeze", "nap", "dance"]
const SIDE := Vector3(0.707, 0, -0.707)
var who: String
var species: String
var phase: String
var mode: int
var rich: bool
var started: int = Time.get_ticks_msec()
var point := Vector3.INF
var bar: TamingBar


func _init(player: String, id: String, action: String, setting: int, extra: bool, elapsed_ms: int = 0) -> void:
	started -= elapsed_ms
	who = player
	species = id
	phase = action
	mode = setting
	rich = extra


static func reaction(id: String, day: int) -> String:
	return ["lean", "spin", "sneeze", "nap"][posmod(hash(id) + day, 4)]


func courting() -> bool:
	return phase in ["wait", "meet", "happy", "home", "late"]


## The one visit that moves this kind's wild animal: a turn being played, else the newest greeting.
static func lead(poses: Dictionary[String, PetMoment], id: String) -> PetMoment:
	var best: PetMoment = null
	for moment: PetMoment in poses.values():
		if moment.species != id or not moment.courting():
			continue
		if best == null or moment._rank() > best._rank():
			best = moment
	return best


func _rank() -> int:
	return started + (1 << 40 if phase in ["wait", "meet"] else 0)


func age() -> float:
	return (Time.get_ticks_msec() - started) * 0.001


func clock() -> float:
	return bar.elapsed if bar != null else age() * MinigameSettings.speed_factor(mode)


func over() -> bool:
	return Time.get_ticks_msec() - started > (MAX_MS if phase in ["wait", "meet", "rare", "play", "pat"] else 2500)


func pose(model: WalkerModel) -> void:
	var dancing: bool = phase == "dance"
	var t: float = 0 if GameSettings.reduced_effects() else age()
	var beat: float = sin(t * 10) if dancing else 0
	if point.is_finite():
		var local: Vector3 = model.to_local(point)
		model._figure.rotation.y = atan2(-local.x, -local.z)
	var reach: float = 0.18 * sin(6 * t) if phase in ["meet", "rare", "play"] else 0
	model.pose_upper(0.08 * absf(beat) if dancing else -0.21, Vector3(0 if dancing else -0.52, 0, beat * 0.24), Vector3.ONE)
	model.pose_head(Vector3(0.1, 0, -beat * 0.16))
	for i: int in 2:
		var side: float = beat if i == 1 else -beat
		model.pose_leg(i, side * 0.48 if dancing else (0.55 if i == 0 else -0.54), maxf(0, side * 0.12))
		model.pose_arm(i, 1.65 + side if dancing else (0.55 + reach if i == 1 else 0.1), 0.8 if dancing else 0.25, 0.25)


func react(visual: Node3D) -> void:
	var still: bool = GameSettings.reduced_effects()
	var t: float = 0 if still else clock()
	var pulse: float = sin(PI * clampf(t / 2.4, 0, 1))
	visual.rotation = Vector3.ZERO
	visual.position = Vector3.ZERO
	match phase:
		"lean":
			visual.rotation.z = 0.42 * pulse
			visual.position.z = -0.25 * pulse
		"spin":
			visual.rotation.y = TAU * smoothstep(0.1, 1.5, t)
		"sneeze":
			visual.rotation.x = 0.32 * pulse - 0.8 * smoothstep(0, 0.18, 0.18 - absf(t - 1))
		"nap":
			visual.rotation.x = -0.38 * pulse
			visual.position.y = -0.06 * pulse
		"rare":
			visual.rotation.y = -0.6
			visual.rotation.x = -0.32 + (0.24 * sin(t * 14) if t > 3 else 0.0)
		"play":
			visual.position.y = 0.32 * absf(sin(PI * t / 2.5))
		"dance":
			visual.rotation.z = -0.42 * sin(t * 10)
			visual.position.y = absf(sin(t * 10)) * 0.32


static func heart(parent: Node3D, height: float) -> MeshInstance3D:
	return RoundKit.node(parent, "Heart", "pet_heart", func(kit: RoundKit) -> void:
		for sign_x: int in [-1, 1]:
			kit.box(Vector3(0.31, 0.52, 0.2), ScopeTheme.RED, Vector3(sign_x * 0.09, 0, 0), Vector3(0, 0, -sign_x * 45)),
		Vector3.UP * height)


func approach(entry: Dictionary, delta: float) -> void:
	var actor: Variant = GameState.standing_at(who)
	if not actor is Vector3:
		return
	var visual: Node3D = entry.visual
	var node: Node3D = entry.node
	var still: bool = GameSettings.reduced_effects()
	var t: float = clock()
	var done: bool = phase not in ["wait", "meet"]
	var i: int = 0
	if TamingBar.TURNS.has(species):
		for turn: float in TamingBar.TURNS[species]:
			i += int(t >= turn)
	var yielding: bool = i % 2 == 1
	var away: float = 1.25 + (0.7 if species == "goat" else 0.0)
	if not done:
		away += 1.9 * (1 - clampf(t / 12.0, 0, 1))
		if species == "rabbit" and bar != null and bar.back > 0:
			away += 0.7
		if species == "goat" and yielding:
			away += 0.4
	elif phase == "late":
		away += 1.3 * (1 - smoothstep(0.8, 2.0, t))
	# The plateau wall is just behind the goat's bowl. Approach on the open side.
	var side: Vector3 = SIDE
	if species == "goat":
		side = Vector3(-0.25, 0, 0.97)
	elif species == "hen":
		side = Vector3(0.97, 0, 0.25)
	var target: Vector3 = actor + side * away
	if phase == "meet" and species == "hen" and (yielding or (bar != null and bar.marker < 0.5)):
		target = node.position
	var old: Vector3 = node.position
	var at: Vector3 = actor + side * 1.6 if still else old.move_toward(target, delta * 4)
	at.y = Terrain.height(Vector2(at.x, at.z), GameState.dug)
	node.position = at
	point = at
	node.rotation.y = atan2(at.x - actor.x, at.z - actor.z)
	visual.show()
	if still:
		entry.visual.reset()
	else:
		entry.visual.advance(delta, old.distance_to(at), 0, true)
		if done:
			entry.visual.body.position.y -= smoothstep(0, 0.6, t)
			visual.position.y = 0.36 * absf(sin(t * 7)) if phase == "happy" else 0.0
		elif species == "hen":
			entry.visual.head.rotation.x = 0.48 if yielding else -0.6 + 0.26 * sin(11 * t)
		elif species == "goat":
			entry.visual.head.rotation.x = (-0.9 if rich and i == 5 else -0.35) if yielding else 0.42
		elif species == "rabbit":
			var hop: float = bar.back if bar != null else 0.0
			visual.position.y = 0.32 * sin(PI * hop / 0.52) if hop > 0 else 0.0
			if rich and t > 6 and t < 7.5:
				visual.position.y = 0.15 * absf(sin(t * 10))
	entry.visual.ground(at)
	if done and not node.has_node("Heart"):
		heart(node, 1.95 if species == "goat" else 1.35)
	if node.has_node("Heart"):
		var badge: Node3D = node.get_node("Heart")
		badge.visible = done
		badge.rotation.y = PI / 4 - node.rotation.y
	if rich and species == "hen" and not node.has_node("Chick"):
		var chick: Node3D = PetFollower.model("hen")
		chick.name = "Chick"
		chick.scale *= 0.5
		chick.position = Vector3(-0.6, 0, 0.45)
		node.add_child(chick)
	if node.has_node("Chick"):
		var little: Node3D = node.get_node("Chick")
		little.visible = rich and i == 3
		little.rotation.x = 0 if still else 0.3 * sin(t * 7)
