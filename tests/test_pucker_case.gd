extends RefCounted
## Slice 481: PuckerCase mark order, stages, meet command, and strict save checks.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")

const EXPECTED_ORDER: Array[String] = [
	"none", "met", "fished", "set", "q1",
	"flows", "sours", "culprit", "q2",
	"basket", "why", "drum", "q3",
	"line", "drops", "volume", "q4",
	"titrated", "dosed", "refuge", "q5",
	"log", "drains", "door", "q6",
	"jars", "poured", "clear", "stocked", "q7",
]


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(481)
	gs.local_player_id = GameStateScript.HOST_PLAYER_ID
	return gs


func test_mark_order_and_stages() -> String:
	if PuckerCase.ORDER != EXPECTED_ORDER:
		return "PuckerCase.ORDER does not match the required mark order."
	var expected_stage: int = 0
	for mark: String in PuckerCase.ORDER:
		if mark in PuckerCase.QUEST_MARKS:
			expected_stage += 1
		var got: int = PuckerCase.stage({"mark": mark, "day": 1})
		if got != expected_stage:
			return "Mark '%s' gave stage %d, expected %d." % [mark, got, expected_stage]
	return ""


func test_meet_works_once_and_refuses_others() -> String:
	var gs: GameStateScript = _farm()
	var walkers: Node = WalkersScript.new()
	walkers.farm = gs
	gs.walkers_node = walkers
	walkers.stand(gs.local_player_id, Vector3(PuckerCase.ODILE_AT.x, 0.0, PuckerCase.ODILE_AT.y))
	var problem: String = ""
	if gs.pucker_stage != "none":
		problem = "Farm should start at mark 'none', got '%s'." % gs.pucker_stage
	elif gs.pucker_do("bad_job", "", gs.local_player_id) == "":
		problem = "Unknown job should be refused."
	elif gs.pucker_do("meet", "extra", gs.local_player_id) == "":
		problem = "meet with a value should be refused."
	elif gs.pucker_do("meet", "", gs.local_player_id) != "":
		problem = "First meet near Odile should succeed."
	elif gs.pucker_stage != "met":
		problem = "pucker_stage should be 'met', got '%s'." % gs.pucker_stage
	elif gs.pucker_state["day"] != GameClock.get_day_index():
		problem = "The day they met was not kept."
	elif gs.pucker_do("meet", "", gs.local_player_id) == "":
		problem = "Second meet should be refused."
	walkers.free()
	gs.free()
	return problem


func test_bad_saves_refused_and_round_trip() -> String:
	var gs: GameStateScript = _farm()
	var good: Dictionary = gs.farm_to_dict()
	var bads: Array = [
		"not_a_dict",
		{},
		{"mark": "none"},
		{"mark": "none", "day": 0, "extra": 1},
		{"mark": "unknown_mark", "day": 0},
		{"mark": 42, "day": 0},
		{"mark": "none", "day": -1},
		{"mark": "none", "day": 1.5},
		{"mark": "none", "day": 1.0},
		{"mark": "none", "day": "1"},
		{"mark": "none", "day": true},
		{"mark": "none", "days": 1},
		[],
		null,
		{"mark": "none", "day": PuckerCase.MAX_DAY + 1},
	]
	for i: int in bads.size():
		var copy: Dictionary = good.duplicate(true)
		copy["pucker_state"] = bads[i]
		if gs.farm_from_dict(copy) == "":
			gs.free()
			return "Bad pucker_state %d was accepted." % i
	# Old save without pucker_state loads as none.
	var old_save: Dictionary = good.duplicate(true)
	old_save.erase("pucker_state")
	var old_err: String = gs.farm_from_dict(old_save)
	if old_err != "" or gs.pucker_state != {"mark": "none", "day": 0}:
		gs.free()
		return "Old save without pucker_state failed: %s (%s)" % [old_err, gs.pucker_state]
	# Round trip.
	gs.pucker_state = {"mark": "q4", "day": 12}
	var saved: Dictionary = gs.farm_to_dict()
	var other: GameStateScript = _farm()
	var err: String = other.farm_from_dict(saved)
	var ok: bool = err == "" and other.pucker_state == {"mark": "q4", "day": 12} and other.pucker_stage == "q4"
	gs.free()
	other.free()
	return "" if ok else "Round trip failed: %s" % err
