class_name TunnelBench
extends Node3D
## A hub stop uses the existing interact prompt and the existing side book.

const KIND := "tunnel_bench"
const JOBS := {
	"flooded_aquifer": "marits_bait_siphon",
	"colony_mine": "ravis_lift_crack",
	"ice_caves": "delphines_tape_trial",
}
const NAMES := {"marits_bait_siphon": "marit", "ravis_lift_crack": "ravi", "delphines_tape_trial": "delphine"}
## Where the person and the props stand, seen from the camera: across, up and nearer.
const PERSON_AT := Vector3(-0.95, 0, -0.35)
const PROP_AT := Vector3(0.62, 0, -0.75)
const INK := Color("#33324a")
const WATER := Color("#36c5c9")
const GLASS := Color("#d5f3ee")
const MINT := Color("#8fdc9a")
const CREAM := Color("#fff0c9")
const HONEY := Color("#ffc145")
const CORAL := Color("#ff765f")
const SHRIMP := Color("#ff9a4f")
const PLUM := Color("#8a5aa8")
const LILAC := Color("#c9a4ef")
const WOOD := Color("#96553a")
const WOOD_LIGHT := Color("#d08a55")
const ROCK := Color("#b06f52")
const ROCK_LIGHT := Color("#d3926b")

var quest: String
var _person: NpcFigure
var _reading: Label3D
var _reading_day: int = 0

static func tune(id: String) -> Dictionary:
	return DataManager.get_value(&"side_quests", "tunnel_benches/" + id)

static func line(id: String, key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + id + "/" + key))

static func stop(id: String) -> Vector3:
	var p: Array = tune(id).stop_m
	return Vector3(p[0], 0, p[1])

static func in_reach(farm: Node, who: String, id: String) -> bool:
	return farm.quest_state.has(id) and SideRules.at_hub_stop(farm, who, str(JOBS.find_key(id)), stop(id), tune(id).reach_m)

static func add_to(parent: Node3D, id: String) -> TunnelBench:
	var bench := TunnelBench.new()
	bench.quest = id
	bench.name = id
	bench.position = stop(id)
	parent.add_child(bench)
	return bench

func _ready() -> void:
	# The person and the props stand side by side on the screen, behind the spot where the player stops.
	var stand := Node3D.new()
	stand.rotation.y = PI / 4.0
	add_child(stand)
	_person = NpcFigure.make(NAMES[quest])
	_person.position = PERSON_AT.rotated(Vector3.UP, stand.rotation.y)
	add_child(_person)
	_person.rotation.y = ChancePerson.REST
	match quest:
		"marits_bait_siphon":
			RoundKit.node(stand, "Tanks", "bench_tanks", _tanks, PROP_AT)
		"ravis_lift_crack":
			RoundKit.node(stand, "CrackGauge", "bench_crack", _cracked_rock, PROP_AT)
			_reading = TunnelLook.label("", PROP_AT + Vector3(0.0, 1.95, 0.0), HONEY)
			stand.add_child(_reading)
			GameClock.day_started.connect(_update_reading.unbind(1))
			GameClock.guest_time_shown.connect(_update_reading)
		_:
			RoundKit.node(stand, "TapePlayer", "bench_tapes", _tape_player, PROP_AT)
	GameState.quests_changed.connect(_refresh)
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var offered: bool = GameState.quest_state.has(quest)
	visible = offered
	_person.visible = offered and not QuestEngine.is_done(GameState, quest)
	_update_reading()

func _update_reading() -> void:
	if _reading:
		_reading.visible = QuestEngine.is_done(GameState, quest)
		var today := GameClock.get_day_index()
		if _reading.visible and _reading_day != today:
			_reading_day = today
			_reading.text = LiftCrackQuest.mm(LiftCrackQuest.daily_reading(today)) + " mm"

## A lidded bait tank on a crate, and a lower open tank that the hose runs down into.
static func _tanks(k: RoundKit) -> void:
	k.box(Vector3(0.94, 0.42, 0.84), WOOD, Vector3(-0.34, 0.21, 0), Vector3.ZERO, 0.08)
	for y: float in [0.12, 0.3]:
		k.box(Vector3(0.98, 0.09, 0.88), WOOD_LIGHT, Vector3(-0.34, y, 0), Vector3.ZERO, 0.09)
	k.can(0.38, 0.41, 0.52, WATER, Vector3(-0.34, 0.42, 0), Vector3.ZERO, 20, 0.05)
	k.can(0.41, 0.42, 0.2, GLASS, Vector3(-0.34, 0.93, 0), Vector3.ZERO, 20, 0.02)
	k.can(0.47, 0.43, 0.13, CORAL, Vector3(-0.34, 1.11, 0), Vector3.ZERO, 20, 0.05)
	k.ball(Vector3(0.17, 0.12, 0.17), HONEY, Vector3(-0.53, 1.27, 0.12))
	# A shrimp looks out through the glass.
	k.frame = RoundKit.pose(Vector3(-0.3, 0.68, 0.41))
	k.tube(RoundKit.curve([Vector3(-0.17, -0.07, -0.02), Vector3(-0.1, 0.08, 0.0), Vector3(0.07, 0.09, 0.0), Vector3(0.14, -0.05, -0.03)]), 0.07, SHRIMP, 8, 0.55)
	k.ball(Vector3(0.17, 0.16, 0.13), SHRIMP, Vector3(-0.16, -0.05, 0.0))
	for x: float in [-0.2, -0.11]:
		k.ball(Vector3.ONE * 0.055, INK, Vector3(x, -0.02, 0.06))
	k.frame = Transform3D.IDENTITY
	k.can(0.33, 0.37, 0.5, HONEY, Vector3(0.58, 0, 0.1), Vector3.ZERO, 20, 0.05)
	k.ring(0.36, 0.05, CREAM, Vector3(0.58, 0.5, 0.1), Vector3.ZERO, 22)
	k.can(0.33, 0.33, 0.03, WATER, Vector3(0.58, 0.48, 0.1), Vector3.ZERO, 20, 0.01)
	for spot: Vector3 in [Vector3(0.48, 0.53, 0.2), Vector3(0.7, 0.53, 0.25), Vector3(0.75, 0.53, 0.02)]:
		k.ball(Vector3(0.09, 0.03, 0.09), CREAM, spot)
	k.ring(0.1, 0.035, INK, Vector3(-0.24, 1.25, 0), Vector3.ZERO, 12)
	k.tube(RoundKit.curve([Vector3(-0.24, 1.15, 0), Vector3(-0.23, 1.46, 0), Vector3(-0.02, 1.66, 0.02),
		Vector3(0.3, 1.5, 0.05), Vector3(0.53, 1.0, 0.08), Vector3(0.58, 0.48, 0.1)]), 0.062, MINT, 10)

## Two halves of one rock with a dark gap, and a brass sliding gauge across it.
static func _cracked_rock(k: RoundKit) -> void:
	k.ball(Vector3(1.0, 1.7, 0.86), INK, Vector3(0, 0.68, -0.12))
	k.ball(Vector3(1.02, 1.74, 1.0), ROCK, Vector3(-0.55, 0.7, -0.1), Vector3(0, 0, -5), 14)
	k.ball(Vector3(0.96, 1.5, 0.98), ROCK, Vector3(0.52, 0.6, -0.1), Vector3(0, 0, 7), 14)
	k.ball(Vector3(0.7, 0.5, 0.6), ROCK_LIGHT, Vector3(-0.78, 0.18, 0.26))
	k.ball(Vector3(0.56, 0.38, 0.5), ROCK_LIGHT, Vector3(0.82, 0.13, 0.28))
	k.ball(Vector3(0.52, 0.18, 0.4), ROCK_LIGHT, Vector3(-0.58, 1.5, 0.0), Vector3(0, 0, 8))
	k.ball(Vector3(0.44, 0.16, 0.36), ROCK_LIGHT, Vector3(0.48, 1.28, 0.02), Vector3(0, 0, -6))
	k.box(Vector3(1.36, 0.27, 0.1), HONEY, Vector3(0.05, 1.02, 0.46), Vector3.ZERO, 0.045)
	k.box(Vector3(0.72, 0.2, 0.1), LILAC, Vector3(0.36, 0.81, 0.48), Vector3.ZERO, 0.045)
	k.box(Vector3(0.14, 0.62, 0.12), HONEY, Vector3(-0.56, 0.8, 0.46), Vector3.ZERO, 0.05)
	k.box(Vector3(0.14, 0.5, 0.12), LILAC, Vector3(0.1, 0.64, 0.48), Vector3.ZERO, 0.05)
	for i: int in 9:
		k.box(Vector3(0.028, 0.13 if i % 2 == 0 else 0.08, 0.02), INK, Vector3(-0.4 + i * 0.125, 0.96, 0.52), Vector3.ZERO, 0.008)
	for i: int in 5:
		k.box(Vector3(0.026, 0.09, 0.02), INK, Vector3(0.16 + i * 0.112, 0.85, 0.54), Vector3.ZERO, 0.008)
	k.ball(Vector3(0.17, 0.17, 0.14), CORAL, Vector3(0.56, 0.76, 0.56))

## A tape player with two reels. The worn microphone is on the left and the new one on the right.
static func _tape_player(k: RoundKit) -> void:
	k.box(Vector3(1.66, 0.12, 0.74), WOOD_LIGHT, Vector3(0, 0.6, 0), Vector3.ZERO, 0.1)
	for x: float in [-0.64, 0.64]:
		k.can(0.11, 0.08, 0.56, WOOD, Vector3(x, 0, 0), Vector3.ZERO, 12)
	k.box(Vector3(1.0, 0.78, 0.32), PLUM, Vector3(0, 1.05, -0.08), Vector3.ZERO, 0.1, 0.07)
	k.box(Vector3(0.88, 0.64, 0.06), CREAM, Vector3(0, 1.06, 0.08), Vector3.ZERO, 0.03)
	k.tube(RoundKit.curve([Vector3(-0.3, 1.42, -0.08), Vector3(-0.24, 1.6, -0.08), Vector3(0.24, 1.6, -0.08), Vector3(0.3, 1.42, -0.08)]), 0.042, CORAL, 8)
	for x: float in [-0.21, 0.21]:
		k.can(0.18, 0.18, 0.05, INK, Vector3(x, 1.16, 0.1), Vector3(90, 0, 0), 20, 0.015)
		k.can(0.1, 0.1, 0.05, WATER, Vector3(x, 1.16, 0.13), Vector3(90, 0, 0), 16, 0.015)
		k.ball(Vector3(0.07, 0.07, 0.05), CREAM, Vector3(x, 1.16, 0.18))
	for i: int in 3:
		k.box(Vector3(0.2, 0.12, 0.1), [CORAL, HONEY, MINT][i], Vector3(-0.25 + i * 0.25, 0.84, 0.13), Vector3.ZERO, 0.045)
	for side: int in [-1, 1]:
		var x := side * 0.68
		k.can(0.14, 0.11, 0.06, INK, Vector3(x, 0.66, 0.08), Vector3.ZERO, 14)
		k.rod(Vector3(x, 0.7, 0.08), Vector3(x, 1.04, 0.08), 0.032, INK)
		k.can(0.075, 0.1, 0.2, ROCK if side < 0 else LILAC, Vector3(x, 1.0, 0.08), Vector3(12, 0, 0), 14)
		k.ball(Vector3(0.26, 0.27, 0.26), HONEY if side < 0 else GLASS, Vector3(x, 1.28, 0.13), Vector3.ZERO, 14)
		k.ring(0.12, 0.022, INK, Vector3(x, 1.24, 0.13), Vector3(12, 0, 0), 14)

func nearby() -> Dictionary:
	return {"kind": KIND, "id": quest} if visible and in_reach(GameState, GameState.local_player_id, quest) else {}

func verb() -> String:
	return line(quest, "play_again" if QuestEngine.is_done(GameState, quest) else "talk")

func open(parent: Node) -> void:
	if not nearby().is_empty():
		SideCardUI.open_for(parent, quest, SideCase.RULES[quest].card)
