extends RefCounted
## The land as it was before the west river was cut (slice 388), for tests of what must
## never change on old farms. The river is put back before the answer is given.


static func check(test: Callable) -> String:
	var was_pucker: bool = Terrain.pucker_cut
	Terrain.pucker_cut = false
	river(false)
	var had_scatter: bool = not SurfaceScatter._static_clear.is_empty()
	# A test that breaks off gives null: the river must be put back all the same.
	var answer: Variant = test.call()
	Terrain.pucker_cut = was_pucker
	river(true)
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


## Only take out the pucker cut. Keep the West River and the full 240 meter rim.
static func before_pucker(test: Callable) -> String:
	var saved: PackedFloat32Array = Terrain._natural
	var was_cut: bool = Terrain.pucker_cut
	Terrain.pucker_cut = false
	Terrain._natural = PackedFloat32Array()
	_forget_layouts()
	var answer: Variant = test.call()
	Terrain.pucker_cut = was_cut
	Terrain._natural = saved
	_forget_layouts()
	return answer if answer is String else "The test broke off before its answer"


## What is worked out from the land, so nothing made with the pucker stays without it, or the other way.
static func _forget_layouts() -> void:
	SurfaceScatter.reset()
	HillDressing.reset()
	OrePocket.reset()
