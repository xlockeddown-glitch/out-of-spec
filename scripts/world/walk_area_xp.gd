class_name WalkAreaXp
extends RefCounted


static func award(skill_id: String, points: int, player_id: String = "", farm: Node = GameState) -> void:
	if farm.skill_ids().has(skill_id):
		farm.give_skill_xp(skill_id, points, farm.local_player_id if player_id == "" else player_id)
