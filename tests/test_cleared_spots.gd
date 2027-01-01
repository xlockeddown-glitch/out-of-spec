extends "res://tests/coop_farm.gd"
## Slice 1237: a small game that everybody has played today leaves the ground.

const ME := GameState.HOST_PLAYER_ID
var games: Dictionary = {"dew_trays": DewTraysView, "knock_stones": KnockStonesView, "frost_zippers": FrostZippersView,
	"core_halves": CoreHalvesView, "grit_sieve": GritSieveView, "lins_display": LinsDisplayView, "say_again_chet": SayAgainChetView,
	"old_shapes": OldShapesView, "pollen_puffs": PollenPuffsView, "wash_lines": WashLineView, "rabbit_crossings": RabbitCrossingView,
	"mug_trays": MugTraysView, "egg_runs": EggRunsView, "puff_boats": PuffBoatView}


func _book(game: String, day: int, done: Dictionary) -> void:
	var book := {"day": day, "done": done}
	if game == "old_shapes":
		book["found"] = []
	GameState.set(game, book)


## The slots whose things are to be seen.
func _standing(view: Node3D) -> Array:
	var out: Array = []
	for slot: int in view.gone._count:
		var prop: Node3D = view.gone._prop.call(slot)
		if prop != null and prop.visible:
			out.append(slot)
	return out


func _check(game: String, view: Node3D, again: Node3D) -> String:
	var day := GameClock.get_day_index()
	_book(game, day, {})
	view.refresh()
	var all := _standing(view)
	if all.is_empty() or view.left.is_empty():
		return "nothing is out to play"
	var slots: Array = range(view.gone._count)
	_book(game, day, {ME: slots})
	view.refresh()
	if _standing(view) != all or not view.left.is_empty():
		return "no goodbye, or it can still be played"
	view.gone._look(ClearedSpots.STAY_S + 0.3)
	view.refresh()
	if _standing(view) != all:
		return "a refresh cut the goodbye short"
	view.gone._look(1.0)
	if not _standing(view).is_empty():
		return "still standing when done: %s" % [_standing(view)]
	view.refresh()
	if not _standing(view).is_empty():
		return "came back when something else changed"
	(Engine.get_main_loop() as SceneTree).root.add_child(again)
	if not _standing(again).is_empty():
		return "a farm that opens later shows it"
	# A friend who has not played yet still needs it, and so both see it.
	CoopSession.players.assign([ME, "guest-1"])
	view.gone._look(0.3)
	if _standing(view) != all or not view.left.is_empty():
		return "a friend's game is gone, or mine is back"
	var prop: Node3D = view.gone._prop.call(all[0])
	var thing: Node3D = prop.get_child(0) if prop is PuffBoatView.Run else prop
	if thing.scale.x < 0.5:
		return "it came back small"
	_book(game, day, {ME: slots, "guest-1": slots})
	view.gone._look(0.3)
	view.gone._look(2.0)
	if not _standing(view).is_empty():
		return "still standing when both are done"
	CoopSession.players.assign([ME])
	GameClock.elapsed_days += 1.0
	view.refresh()
	if _standing(view).is_empty() or view.left.is_empty():
		return "nothing new the next day"
	return ""


func test_a_finished_game_leaves_the_ground() -> String:
	var players: Array[String] = CoopSession.players.duplicate()
	GameState.set_world_seed(823)
	var answer := ""
	for game: String in games:
		CoopSession.players.assign([ME])
		GameClock.elapsed_days = 9.4
		var view: Node3D = games[game].new()
		var again: Node3D = games[game].new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		var problem := _check(game, view, again)
		view.free()
		again.free()
		GameState.set(game, {})
		if problem != "":
			answer += "%s: %s. " % [game, problem]
	CoopSession.players.assign(players)
	return answer


func test_found_nails_leave_when_the_set_is_done() -> String:
	GameState.set_world_seed(823)
	GameClock.elapsed_days = 9.4
	var view := SurveyNailsView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.ids = "01"
	for nail: Node3D in view.nails:
		nail.show()
	view.gone._look(0.1)
	var two := _standing(view).size()
	view.ids = "012"
	view.gone._look(0.1)
	view.gone._look(2.0)
	var three := _standing(view).size()
	view.free()
	return "" if two == SurveyNails.COUNT and three == 0 else "%d nails stood with two found, %d with all." % [two, three]

