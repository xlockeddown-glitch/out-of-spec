extends RefCounted
## The land as it was before the west river was cut (slice 388), for tests of what must
## never change on old farms. The river is put back before the answer is given.


static func check(test: Callable) -> String:
	river(false)
	var had_scatter: bool = not SurfaceScatter._static_clear.is_empty()
	var problem: String = test.call()
	river(true)
	# Scatter first worked out without the river must not stay for the next test.
	if not had_scatter and not SurfaceScatter._static_clear.is_empty():
		SurfaceScatter.reset()
		EnvScatter.reset()
	return problem


static func river(on: bool) -> void:
	Terrain.river_cut = on
	Terrain._natural.clear()
	HillDressing.reset()
	OrePocket.reset()
