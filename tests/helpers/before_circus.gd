extends RefCounted
## Runs an older layout check on the farm as it was before the Tollivers' circus tank (slice 1030).
## The tank takes ground that a day's finds could lie on, so those days draw other places. The recorded
## farms still have to match without it: then nothing but the tank changed them. What the tank itself
## changes is checked in test_circus_tank.gd.

const AWAY := Rect2(1000, 1000, 1, 1)


static func run(check: Callable) -> String:
	var foot: Rect2 = CircusFront._foot
	place(AWAY)
	var problem: String = await check.call()
	place(foot)
	return problem


## Stands the tank on `foot` and forgets every layout that was drawn around it.
static func place(foot: Rect2) -> void:
	CircusFront._foot = foot
	Structures.Lots._cells.clear()
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	PathNetwork.reset()
	BigScatter.reset()
	SurfaceScatter.reset()
	MapFillNear.reset()
	FarmBorders.forget_layout()
	FrostDressing.reset()
	OrePocket.reset()
	SurveyNails._spots_key = []
	SurveyNails._bands_key = []
	OldShapes._key = []
	KnockStones._key = []
	MugTrays._day = []
	Forage._sites.clear()
