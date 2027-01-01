class_name CaveSieveView
extends CaveJobView


func _dress(piece: MeshInstance3D, _slot: int, finished: bool) -> void:
	piece.scale = Vector3.ONE * 0.55
	piece.mesh = RoundKit.made("cave_sieve_%s" % finished, GritSieveView._heap.bind(true, finished, 8))


func _prompt() -> String:
	return "Sift the wet grit"


func _page() -> GatherPanel:
	return GritSieveUI.new()


func _site(cell: Vector2i, at: Vector3) -> Dictionary:
	return site(cell, at)


static func site(cell: Vector2i, at: Vector3) -> Dictionary:
	return site_of(CaveJobs.job(CaveSieve.ID), cell, at, {
		"title": "Aquifer sieve",
		"checking": "Checking the wet grit...",
		"goal": "Scoop the bank grit. Rock with each arrow, then pick the star.",
		"lost_finish": "No reply yet. The host may have your find.",
		"done_line": "The host counted your Aquifer find.",
		"later": "You can sift the wet grit later.",
	})
