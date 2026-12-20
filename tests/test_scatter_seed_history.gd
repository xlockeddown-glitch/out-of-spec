extends RefCounted
## A world seed's layout is the same whatever seed the process used before. Big clutter has
## colliders, so a guest or a second save with another history must not get other rocks.

const SEED: int = 357
## The seeds the process ran first. 0 is the authored rock layout.
const EARLIER: Array[int] = [0, 1, 2, 222]
## Seeds whose first ore pockets moved when they were drawn with seed 0 active.
const POCKET_SEEDS: Array[int] = [27, 29, 31]


func test_layout_ignores_the_seed_used_before() -> String:
	var saved: int = GameState.world_seed
	var problem: String = _compare(true)
	_start_on(saved)
	return problem


## Asking for a seed that is not the active one gives that seed's layout too.
func test_layout_ignores_the_active_seed() -> String:
	var saved: int = GameState.world_seed
	var problem: String = _compare(false)
	_start_on(saved)
	return problem


## Whoever asks for a farm's pockets before its seed is active gets that farm's.
func test_ore_pockets_ignore_the_active_seed() -> String:
	var saved: int = GameState.world_seed
	var problem: String = ""
	for world_seed: int in POCKET_SEEDS:
		_start_on(world_seed)
		var expected: Array[Vector2i] = OrePocket.cells(world_seed).duplicate()
		var regrown: Array[Vector2i] = _replacements(world_seed, expected)
		_start_on(0)
		if OrePocket.cells(world_seed) != expected:
			problem = "Seed %d's ore pockets moved with seed 0 active" % world_seed
			break
		if _replacements(world_seed, expected) != regrown:
			problem = "Seed %d's replacement pockets moved with seed 0 active" % world_seed
			break
	_start_on(saved)
	return problem


## An older farm whose first pockets were drawn round another seed's rocks could grow a
## new one on a cell that is a first pocket now. It must still load, and pay once there.
func test_older_farm_with_a_grown_pocket_on_a_first_one_loads() -> String:
	var saved: Dictionary = GameState.farm_to_dict().duplicate(true)
	var older: Dictionary = saved.duplicate(true)
	var first: Array[Vector2i] = OrePocket.cells(POCKET_SEEDS[0]).duplicate()
	var grown: Array[Vector2i] = [first[1]]
	older["world_seed"] = POCKET_SEEDS[0]
	older["dug"] = {}
	older["found_pockets"] = {first[0]: true}
	older["new_pockets"] = grown
	older["pocket_pending"] = {}
	var problem: String = GameState.farm_from_dict(older)
	if problem == "" and not GameState.is_live_pocket(first[1]):
		problem = "The pocket on both lists is not live"
	if problem == "":
		GameState.found_pockets[first[1]] = true
		if GameState.is_live_pocket(first[1]):
			problem = "The pocket on both lists can be dug twice"
		else:
			problem = GameState.farm_dict_problem(GameState.farm_to_dict())
	var restored: String = GameState.farm_from_dict(saved)
	PathNetwork.reset()
	return problem if problem != "" else restored


## The seed stamp still matches after a reset, so the cells themselves must go.
func test_reset_drops_the_layout_cells() -> String:
	SurfaceScatter.shared_keep_clear(GameState.world_seed, false)
	if SurfaceScatter._layout_clear.is_empty():
		return "The layout cells were never built"
	SurfaceScatter.reset()
	return "" if SurfaceScatter._layout_clear.is_empty() else "reset() kept the layout cells"


## A second save in one run, or a guest who had a farm of their own open before joining
## (FarmSync.join loads the host's farm the same way).
func test_second_farm_in_one_run_gets_its_own_layout() -> String:
	var saved: Dictionary = GameState.farm_to_dict().duplicate(true)
	var second: Dictionary = saved.duplicate(true)
	second["world_seed"] = SEED
	_start_on(SEED)
	var expected: Dictionary[String, PackedByteArray] = _layout()
	_start_on(222)
	BigScatter.props(222)
	var problem: String = GameState.farm_from_dict(second)
	if problem == "":
		var got: Dictionary[String, PackedByteArray] = _layout()
		for part: String in expected:
			if got[part] != expected[part]:
				problem = "The second farm's %s came from the first farm's seed" % part
				break
	var restored: String = GameState.farm_from_dict(saved)
	PathNetwork.reset()
	return problem if problem != "" else restored


func _replacements(world_seed: int, pockets: Array[Vector2i]) -> Array[Vector2i]:
	var grown: Array[Vector2i] = []
	for from: Vector2i in pockets:
		grown.append(OrePocket.replacement(world_seed, from, {}, {}, []))
	return grown


func _compare(switch_seed: bool) -> String:
	_start_on(SEED)
	var expected: Dictionary[String, PackedByteArray] = _layout()
	var count: int = BigScatter.props(SEED).size()
	if count == 0:
		return "Seed %d has no big clutter to compare" % SEED
	var problems: PackedStringArray = []
	for earlier: int in EARLIER:
		_start_on(earlier)
		# What a farm on the earlier seed works out.
		BigScatter.props(earlier)
		BasaltDressing.spots()
		OrePocket.cells(earlier)
		if switch_seed:
			GameState.world_seed = SEED
		var got: Dictionary[String, PackedByteArray] = _layout()
		for part: String in expected:
			if got[part] != expected[part]:
				problems.append("%s after seed %d (%d big props, not %d)" % [part, earlier, BigScatter.props(SEED).size(), count])
	return "" if problems.is_empty() else "Seed %d changed: %s" % [SEED, ", ".join(problems)]


## A process that has only ever had this seed.
func _start_on(world_seed: int) -> void:
	GameState.world_seed = world_seed
	PathNetwork.reset()


func _layout() -> Dictionary[String, PackedByteArray]:
	return {
		"big clutter": var_to_bytes(BigScatter.props(SEED)),
		"small clutter": var_to_bytes(SurfaceScatter.props(SEED)),
		"ore pockets": var_to_bytes(OrePocket.cells(SEED)),
		"vents": var_to_bytes(BasaltDressing.spots(SEED)),
		"clear cells": var_to_bytes(SurfaceScatter.shared_keep_clear(SEED, false)),
		"drive clear cells": var_to_bytes(SurfaceScatter.shared_keep_clear(SEED, true)),
	}
