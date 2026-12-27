extends RefCounted


static func win(farm: Node, species: String, score: int = 700) -> String:
	var answer: Dictionary = farm.tame_start(species, "tame", 0)
	if answer.ok:
		var why: String = farm.tame_step()
		if why != "":
			return why
		farm._taming[farm.local_player_id].started -= TamingBar.duration_ms(species, 0)
		answer = farm.tame_finish(score)
	return "" if answer.ok else answer.reason
