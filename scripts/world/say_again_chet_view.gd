class_name SayAgainChetView
extends Node3D

var day: int
var left: Dictionary[int, Vector2] = {}
var gone: ClearedSpots
var _sets: Array[MeshInstance3D] = []

func _ready() -> void:
	for slot: int in SayAgainChet.COUNT:
		var radio := MeshInstance3D.new()
		add_child(radio)
		_sets.append(radio)
	for changed: Signal in [GameState.say_again_chet_changed, GameState.world_seed_changed, GameState.farm_loaded,
			GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed, GameState.crops_changed,
			GameState.nails_changed, GameState.well_changed, GameState.gem_pouch_changed]:
		changed.connect(refresh)
	gone = ClearedSpots.of(self, SayAgainChet.COUNT, func() -> Dictionary: return KnockStones.today(GameState.say_again_chet, day),
		func(slot: int) -> Node3D: return _sets[slot])
	refresh()

func _process(_delta: float) -> void:
	if day != GameClock.get_day_index():
		refresh()

func refresh() -> void:
	day = GameClock.get_day_index()
	left.clear()
	var done: Array = KnockStones.today(GameState.say_again_chet, day).get("done", {}).get(GameState.local_player_id, [])
	for slot: int in _sets.size():
		var at := SayAgainChet.place(GameState, slot, day)
		var radio := _sets[slot]
		radio.visible = at.is_finite()
		if not radio.visible:
			continue
		radio.position = ForageView._ground(at)
		radio.quaternion = Quaternion(Vector3.UP, ForageView.lean(at)) * Quaternion(Vector3.UP, PI / 4)
		radio.mesh = RoundKit.made("path_radio_%s" % (slot in done), _body.bind(slot in done))
		if slot not in done:
			left[slot] = at
	gone.tidy()

func target() -> Dictionary:
	for slot: int in left:
		if OldShapes.near(GameState, GameState.local_player_id, left[slot]):
			return {"radio": slot, "at": _sets[slot].position, "action": &"interact", "verb": "Emergency radio. Tune in."}
	return {}

# A pocket radio on a short bollard. Fold the antenna when the call is over.
static func _body(k: RoundKit, done: bool) -> void:
	var cream := EggRunsView.CREAM
	var red := EggRunsView.RED
	var ink := EggRunsView.INK
	var mint := EggRunsView.ENAMEL
	var face := Vector3(90, 0, 0)
	k.can(0.53, 0.44, 0.18, ink, Vector3.UP * 0.06)
	k.can(0.25, 0.22, 0.5, cream, Vector3.UP * 0.31)
	k.can(0.25, 0.25, 0.1, red, Vector3.UP * 0.31)
	k.box(Vector3(1.19, 0.85, 0.58), red, Vector3.UP * 0.91, Vector3.ZERO, 0.18, 0.12)
	k.box(Vector3(1.1, 0.7, 0.3), cream, Vector3(0, 0.91, 0.18), Vector3.ZERO, 0.12)
	var speaker := Vector3(-0.23, 0.9, 0.34)
	k.can(0.24, 0.24, 0.06, ink, speaker, face)
	for i: int in range(-2, 3):
		k.ball(Vector3(0.4 - 0.03 * i * i, 0.04, 0.04), mint, speaker + Vector3(0, i * 0.075, 0.035))
	var knob := Vector3(0.26, 0.82, 0.37)
	k.can(0.17, 0.17, 0.11, ink, knob, face)
	k.can(0.13, 0.13, 0.12, EggRunsView.HONEY, knob + Vector3.BACK * 0.03, face)
	k.ball(Vector3(0.038, 0.11, 0.03), ink, knob + Vector3(0, 0.05, 0.09))
	k.ball(Vector3(0.28, 0.1, 0.1), ink if done else ScopeTheme.TEAL, Vector3(0.26, 1.1, 0.34))
	for side: int in [-1, 1]:
		k.rod(Vector3(side * 0.25, 1.3, 0), Vector3(side * 0.25, 1.5, 0), 0.055, ink)
	k.rod(Vector3(-0.27, 1.5, 0), Vector3(0.27, 1.5, 0), 0.075, ink)
	var tip := Vector3(-0.48, 1.39, 0) if done else Vector3(-0.65, 1.92, 0)
	k.rod(Vector3(-0.42, 1.25, 0), tip, 0.032, cream)
	k.ball(Vector3.ONE * 0.17, red, tip)
