extends RefCounted
## The older mini-games name the cancel key of the device in use (slice 1205), and follow a
## change of device during a round.

const GAMES: Array[String] = ["hold_the_reading", "set_the_zero", "thread_the_spool", "torque_to_spec", "wring_the_blocks"]
const SetupPage: GDScript = preload("res://scripts/ui/tractor_setup_ui.gd")
const Wring: GDScript = preload("res://tests/test_wring_the_blocks.gd")


func _use(pad: bool) -> void:
	Controls.last_device = Controls.Device.PAD if pad else Controls.Device.KEY
	Controls.pad_present_override = pad


## Runs `body` with the device put back after it.
func _safely(body: Callable) -> String:
	var held: Array = [Controls.last_device, Controls.pad_present_override]
	var problem: String = body.call()
	Controls.last_device = held[0]
	Controls.pad_present_override = held[1]
	return problem


## What is wrong with the names on `game` for the device, or "".
func _wrong(game: Control, pad: bool) -> String:
	var wanted: String = "B" if pad else "Esc"
	var hint: String = (game.get_node("%HintLabel") as Label).text
	var skip: Button = game.get_node("%SkipButton")
	if not "%s/Skip " % wanted in hint or ("Esc" in hint) == pad or "%s" in hint:
		return "The hint says '%s'." % hint
	if skip.text != "SKIP  [%s]" % wanted or not skip.tooltip_text.begins_with("Practice round" if game.practice and "Practice" in skip.tooltip_text else wanted + "/Skip ") or ("Esc" in skip.tooltip_text) == pad:
		return "The Skip button says '%s', '%s'." % [skip.text, skip.tooltip_text]
	return ""


func test_every_older_game_names_the_button_in_use() -> String:
	return _safely(func() -> String:
		for id: String in GAMES:
			for practice: bool in [false, true]:
				for pad: bool in [true, false]:
					_use(pad)
					var game: Control = (load("res://ui/minigames/%s.tscn" % id) as PackedScene).instantiate()
					(Engine.get_main_loop() as SceneTree).root.add_child(game)
					game.practice = practice
					var args: Array = [0.0, MinigameSettings.Mode.STANDARD, 5, "The probe"]
					if id == "wring_the_blocks":
						args.insert(3, GaugeStack.target(Wring.HELD, Wring.SEED))
					game.callv(&"play", args)
					var problem: String = _wrong(game, pad)
					if problem == "":
						_use(not pad)  # the player picks up the other device in the round
						game._process(0.0)
						problem = _wrong(game, not pad)
					game.free()
					if problem != "":
						return "%s, practice %s, started on %s: %s" % [id, practice, "a pad" if pad else "keys", problem]
		return "")


func test_the_keys_to_play_are_named_too() -> String:
	return _safely(func() -> String:
		_use(true)
		for pair: Array in [["hold_the_reading", "%HoldButton", "HOLD  [A]"], ["torque_to_spec", "%HoldButton", "HOLD  [A]"],
				["thread_the_spool", "%LeftButton", "LEFT  [D-left / LS left]"], ["thread_the_spool", "%RightButton", "RIGHT  [D-right / LS right]"]]:
			var game: Control = (load("res://ui/minigames/%s.tscn" % pair[0]) as PackedScene).instantiate()
			(Engine.get_main_loop() as SceneTree).root.add_child(game)
			game.play(0.0, MinigameSettings.Mode.STANDARD, 5, "The probe")
			var said: String = (game.get_node(pair[1]) as Button).text
			game.free()
			if said != pair[2]:
				return "%s: '%s' is not '%s'." % [pair[0], said, pair[2]]
		return "")


func test_the_setup_and_urn_lines_are_filled_in() -> String:
	return _safely(func() -> String:
		for pad: bool in [true, false]:
			_use(pad)
			for line: String in [SetupPage.FIRST_SKIP, SetupPage.PAID_SKIP, SticksCase.line("urn_skip"), MinigameScore.PRACTICE_HINT]:
				var said: String = MinigameScore.practice_hint(line, false)
				if not ("B/Skip " if pad else "Esc/Skip ") in said or "%" in said or ("Esc" in said) == pad:
					return "The line says '%s'." % said
		if MinigameScore.practice_hint("Skip to keep your plow.", false) != "Skip to keep your plow.":
			return "A line with no key in it changed."
		return "")
