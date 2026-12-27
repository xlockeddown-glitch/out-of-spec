extends RefCounted
## Mines a deposit the way the game does: a start, a full round and a finish.

const TAKEN: String = "A friend got there first. This spot will fill up again."


## Stands `who` at the deposit for one poor round. "" or why not.
static func mine(farm: Node, area_id: String, node_id: String, who: String = GameState.HOST_PLAYER_ID) -> String:
	var area: WalkArea = WalkArea.get_area(area_id)
	var spots: Dictionary = farm._walkers().in_area
	var held: Variant = spots.get(who)
	var at: Vector3 = area.cell_to_world(area.node_in(node_id).cell)
	spots[who] = {"area": area_id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
	var answer: Dictionary = farm.mine_start(area_id, node_id, MinigameSettings.Mode.STANDARD, who)
	if answer.ok:
		wait(farm, who)
		answer = farm.mine_finish(0, who)
	if held == null:
		spots.erase(who)
	else:
		spots[who] = held
	return "" if answer.ok else answer.reason


## Lets the time of a started round pass.
static func wait(farm: Node, who: String) -> void:
	if farm._mining[who].style != "plain":
		farm._mining[who].started -= 5300
