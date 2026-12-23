extends RefCounted
## The land as it was before the west river was cut (slice 388), for tests of what must
## never change on old farms. The river is put back before the answer is given.


static func check(test: Callable) -> String:
	var was_pucker: bool = Terrain.pucker_cut
	river(false)
	Terrain.pucker_cut = false
	Terrain._natural.clear()
	var had_scatter: bool = not SurfaceScatter._static_clear.is_empty()
	# A test that breaks off gives null: the river must be put back all the same.
	var answer: Variant = test.call()
	river(true)
	Terrain.pucker_cut = was_pucker
	Terrain._natural.clear()
	# Scatter first worked out without the river must not stay for the next test.
	if not had_scatter and not SurfaceScatter._static_clear.is_empty():
		SurfaceScatter.reset()
		EnvScatter.reset()
	return answer if answer is String else "The test broke off before its answer"


static func river(on: bool) -> void:
	Terrain.river_cut = on
	Terrain._natural.clear()
	HillDressing.reset()
	OrePocket.reset()
