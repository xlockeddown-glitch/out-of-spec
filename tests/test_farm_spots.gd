extends "res://tests/coop_farm.gd"

## Every small farm game deals its spots each day. No two games may share ground.

func test_no_two_games_share_ground() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var games: Array = [KnockStones, LinsDisplay, PollenPuffs, PuffBoat, WashLine, FrostZippers, CoreHalves,
		AsteriskSays, DewTrays, GritSieve, RabbitCrossing, SayAgainChet]
	for world: int in [0, 1, 13, 21, 39, 384]:
		GameState.world_seed = world
		for day: int in [0, 1, 3, 8]:
			var used: Array[Array] = []
			for game: Variant in games:
				var placed := 0
				for slot: int in game.COUNT:
					var at: Vector2 = game.place(GameState, slot, day)
					if not at.is_finite():
						continue
					placed += 1
					for other: Array in used:
						if other[0] != game and at.distance_to(other[1]) < 3:
							return "Seed %d day %d: %s at %s shares ground with %s at %s." % [world, day,
								game.resource_path.get_file(), at, other[0].resource_path.get_file(), other[1]]
					used.append([game, at])
				# The games dealt from the shared ground always show every spot.
				if game in [FrostZippers, CoreHalves, AsteriskSays, DewTrays, GritSieve, RabbitCrossing, SayAgainChet] \
						and placed < game.COUNT:
					return "Seed %d day %d: %s placed %d." % [world, day, game.resource_path.get_file(), placed]
	return ""
