extends RefCounted
## One walk over the recorded farms for all the games whose stands move about the farm each day.
## Working out a farm day's older finds takes far longer than looking at the stands, so the days are
## worked out once here and every game looks at them, instead of each game doing it all again.
## A game's own rules are in its `stands_problem(world, day, before, nests)`, in the file named below.
## No tests here: test_stands_walk_*.gd each walk a part of the seeds.

const Eggs := preload("res://tests/test_egg_runs.gd")
const BeforeCircus := preload("res://tests/helpers/before_circus.gd")
const DAYS := 20
# Frost is last. On one day it forgets the daily layouts, so the older finds are worked out cold after it.
const GAMES: Array[String] = ["test_wash_line", "test_lins_display", "test_pollen_puffs", "dew_trays",
	"grit_sieve", "rabbit_crossing", "say_again_chet", "frost_zippers"]


func _walk(worlds: Array) -> String:
	return await BeforeCircus.run(_walk_before_circus.bind(worlds))


func _walk_before_circus(worlds: Array) -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	# Use the original farm seed for the fixed scene cells.
	GameState.world_seed = 0
	LayoutSweep.fixed_cells()
	var old := Eggs.new()
	var games: Array = GAMES.map(func(file: String) -> RefCounted: return load("res://tests/%s.gd" % file).new())
	for world: int in worlds:
		# First with what the last farm left behind, as when a player loads another farm. Then cold.
		GameState.world_seed = world
		var warm := hash([old._layout(world, 0), old._scatter(world)])
		_forget()
		old._layout(world, 0)
		var scatter: Array = old._scatter(world)
		var marks: Array = []
		for day: int in DAYS:
			var before: Array = old._layout(world, day)
			if day == 0 and warm != hash([before, scatter]):
				return "Seed %d is different right after another farm." % world
			marks.append(hash(before))
			var nests := _nests(day)
			for i: int in games.size():
				var here := "%s on seed %d, day %d" % [GAMES[i], world, day]
				var kept := _kept()
				var problem: String = games[i].stands_problem(world, day, before, nests)
				if problem != "":
					return "%s: %s" % [here, problem]
				if GAMES[i] != "frost_zippers" and kept != _kept():
					return "%s changed the warm morning." % here
				if old._stops(world, day) != before.slice(2):
					return "%s moved an older find." % here
				if nests != _nests(day):
					return "%s moved a nest." % here
			if before != old._layout(world, day):
				return "An older find moved on seed %d, day %d." % [world, day]
		marks.append(hash(old._scatter(world)))
		if scatter != old._scatter(world) or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "The scatter or an older find changed on seed %d." % world
		print("Stands through seed ", world)
	for game: RefCounted in games:
		if game.has_method(&"after_walk") and game.after_walk() != "":
			return game.after_walk()
	return ""


func _forget() -> void:
	PathNetwork.reset()
	BigScatter.reset()
	MapFillNear.reset()
	FarmBorders.forget_layout()
	SurveyNails._spots_key = []
	SurveyNails._bands_key = []
	OldShapes._key = []
	KnockStones._key = []
	MugTrays._day = []
	RabbitCrossing._key = []
	Forage._sites.clear()


## Which mornings the dew is laid for. A game may look at another day, but has to put this back.
func _kept() -> Array:
	return [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]


func _nests(day: int) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	for slot: int in EggRuns.COUNT:
		sites.append(EggRuns.place(GameState, slot, day))
	return sites
