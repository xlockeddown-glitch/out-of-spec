class_name CaveFrostView
extends CaveJobView
## Displays the frost strips placed by CaveFrost in the Ice Caves.

const SCALE := 0.95


func _dress(piece: MeshInstance3D, slot: int, finished: bool) -> void:
	piece.scale = Vector3.ONE * SCALE
	var out := -CaveFrost.wall(cells[slot])
	piece.rotation.y = atan2(out.x, out.z)
	var tier := "" if finished else FrostPeel.rarity(GameState.world_seed, day, slot, CaveFrost.DEAL)
	piece.mesh = RoundKit.made("cave_frost_" + tier, _body.bind(tier))


## A tall slab of old wall ice with a pale face. Until someone peels it, it wears the farm's frost and curl.
static func _body(k: RoundKit, tier: String) -> void:
	k.ball(Vector3(1.7, 1.6, 0.6), FrostZippersView.EDGE, Vector3(0, 0.55, -0.12))
	k.ball(Vector3(1.4, 1.3, 0.36), FrostZippersView.ICE.lerp(FrostZippersView.EDGE, 0.3), Vector3(0, 0.62, 0.1))
	for side: int in [-1, 1]:
		k.ball(Vector3(0.62, 0.74, 0.55), FrostZippersView.EDGE.lightened(0.14), Vector3(side * 0.72, 0.16, 0))
	if tier != "":
		FrostZippersView.frost(k, tier)


func _prompt() -> String:
	return "Peel the cave frost"


func _page() -> GatherPanel:
	return FrostZippersUI.new()


func _site(cell: Vector2i, at: Vector3) -> Dictionary:
	return site(cell, at)


static func site(cell: Vector2i, at: Vector3) -> Dictionary:
	return site_of(CaveJobs.job(CaveFrost.ID), cell, at, {
		"title": "Ice Cave Zippers",
		"checking": "Checking the cave frost...",
		"goal": "Pull along the crack with no gaps. Cave ice squeaks!",
		"lost_finish": "No reply yet. The cave frost may be off.",
		"done_line": "Peeled! The wall feels lighter.",
		"later": "You can try the cave frost again later.",
	})
