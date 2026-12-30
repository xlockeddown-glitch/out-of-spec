class_name CaveCoresView
extends CaveJobView
## Displays old crew drill cores placed by CaveCores in the Colony Mine.

const SCALE := 0.65


func _dress(piece: MeshInstance3D, slot: int, finished: bool) -> void:
	piece.scale = Vector3.ONE * SCALE
	piece.position += Vector3.DOWN * CrawlGround.RELIEF_M * 0.5
	piece.rotation.y = PI / 4.0 + slot * 0.6
	piece.mesh = RoundKit.made("split_core_%s" % finished, CoreHalvesView.body.bind(finished))


func _prompt() -> String:
	return "Join the mine drill core"


func _page() -> GatherPanel:
	return CoreHalvesUI.new()


func _site(cell: Vector2i, at: Vector3) -> Dictionary:
	return site(cell, at)


static func site(cell: Vector2i, at: Vector3) -> Dictionary:
	return site_of(CaveJobs.job(CaveCores.ID), cell, at, {
		"title": "Mine Crew Drill Core",
		"checking": "Checking the old drill core...",
		"goal": "Line up the old crew's bands, then slide it left.",
		"off_hint": "Slide the old core pieces together.",
		"lost_finish": "No reply yet. The mine core may be whole.",
		"done_line": "The crew's bands line up!",
	})
