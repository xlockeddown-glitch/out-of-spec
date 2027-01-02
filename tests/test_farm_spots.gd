extends "res://tests/coop_farm.gd"

## Every small farm game deals its spots each day. No two games may share ground.

const FarmSpots := preload("res://scripts/world/farm_spots.gd")

func _bare_farm() -> void:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)

func test_no_two_games_share_ground() -> String:
	_bare_farm()
	var games: Array = [KnockStones, LinsDisplay, PollenPuffs, PuffBoat, WashLine, FrostZippers, CoreHalves,
		AsteriskSays, DewTrays, GritSieve, RabbitCrossing, SayAgainChet, TortoiseSpots, MugTrays, EggRuns]
	for world: int in range(40) + [384]:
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
				# Every game here shows every spot on a bare farm, but a wash line may find no level ring.
			# The last grit heap is only there when none of the others is by the river.
				var want: int = 2 if game == WashLine else (0 if game in [KnockStones, LinsDisplay] else (GritSieve.DEALT if game == GritSieve else game.COUNT))
				if placed < want:
					return "Seed %d day %d: %s placed %d." % [world, day, game.resource_path.get_file(), placed]
	return ""

func test_a_moved_puff_keeps_off_the_other_games() -> String:
	_bare_farm()
	for world: int in [0, 1, 13, 21, 39, 384]:
		GameState.world_seed = world
		for day: int in [0, 3]:
			var shared: Array[Vector2] = FarmSpots.before(&"radio", world, day)
			shared.append_array(SayAgainChet.spots(world, day))
			shared.append_array(TortoiseSpots.spots(world, day))
			for slot: int in PollenPuffs.COUNT:
				var home := PollenPuffs.place(GameState, slot, day)
				var cell := Terrain.cell_at(home)
				GameState.dug[cell] = 1
				var moved := PollenPuffs.place(GameState, slot, day)
				GameState.dug.erase(cell)
				if not moved.is_finite() or moved == home:
					return "Seed %d day %d: puff %d did not move." % [world, day, slot]
				if FarmSpots.near(shared, moved, FarmSpots.APART_M):
					return "Seed %d day %d: puff %d moved onto another game at %s." % [world, day, slot, moved]
				if PollenPuffs.place(GameState, slot, day) != home:
					return "Seed %d day %d: puff %d did not come back." % [world, day, slot]
	return ""
