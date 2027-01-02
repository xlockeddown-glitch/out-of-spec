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
const INK := Color(0.16, 0.23, 0.28)
const TEAL := Color(0.24, 0.59, 0.62)
const CREAM := Color(0.94, 0.80, 0.54)
const PLUM := Color(0.49, 0.33, 0.50)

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
	_person = NpcFigure.make(NAMES[quest])
	_person.position.z = 0.65 if quest == "ravis_lift_crack" else -0.67
	add_child(_person)
	_person.rotation.y = ChancePerson.REST
	var prop := Node3D.new()
	prop.position = Vector3(-0.50, 0.0, 0.38)
	add_child(prop)
	match quest:
		"marits_bait_siphon":
			for x: float in [-0.30, 0.30]:
				var height := 0.64 if x < 0.0 else 0.42
				_piece(prop, TunnelLook.cylinder(0.24, height), Vector3(0, height / 2.0, x), TEAL)
				_piece(prop, TunnelLook.cylinder(0.26, 0.10), Vector3(0, height, x), CREAM)
			var hose: Array[Vector3] = [Vector3(0, 0.62, -0.30), Vector3(0, 0.82, -0.30),
				Vector3(0, 0.87, -0.19), Vector3(0, 0.70, 0.16), Vector3(0, 0.52, 0.30), Vector3(0, 0.41, 0.30)]
			for i: int in hose.size() - 1:
				var a: Vector3 = hose[i]
				var b: Vector3 = hose[i + 1]
				var pipe := _piece(prop, TunnelLook.cylinder(0.04, a.distance_to(b)), (a + b) * 0.5, INK)
				pipe.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
		"ravis_lift_crack":
			_piece(prop, TunnelLook.box(Vector3(0.16, 0.32, 0.92)), Vector3(-0.28, 1.15, 0), CREAM)
			_piece(prop, TunnelLook.box(Vector3(0.18, 0.16, 0.53)), Vector3(-0.25, 1.05, 0.12), PLUM)
			_reading = TunnelLook.label("", Vector3(-0.18, 1.48, 0.0), CREAM)
			prop.add_child(_reading)
			GameClock.day_started.connect(_update_reading.unbind(1))
			GameClock.guest_time_shown.connect(_update_reading)
			for i: int in 8:
				_piece(prop, TunnelLook.box(Vector3(0.02, 0.08, 0.025)), Vector3(-0.19, 1.22, -0.35 + i * 0.1), INK)
		_:
			_piece(prop, TunnelLook.cylinder(0.29, 0.68), Vector3(0, 0.34, 0), PLUM)
			_piece(prop, TunnelLook.box(Vector3(0.48, 0.16, 0.60)), Vector3(0, 0.76, 0), CREAM)
			for z: float in [-0.17, 0.0, 0.17]:
				_piece(prop, TunnelLook.cylinder(0.069, 0.04), Vector3(0, 0.86, z), INK)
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

func _piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var piece := TunnelLook.part(mesh, at, TunnelLook.flat_mat(color))
	parent.add_child(piece)
	return piece

func nearby() -> Dictionary:
	return {"kind": KIND, "id": quest} if visible and in_reach(GameState, GameState.local_player_id, quest) else {}

func verb() -> String:
	return line(quest, "play_again" if QuestEngine.is_done(GameState, quest) else "talk")

func open(parent: Node) -> void:
	if not nearby().is_empty():
		SideCardUI.open_for(parent, quest, SideCase.RULES[quest].card)
