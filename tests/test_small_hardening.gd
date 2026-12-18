extends RefCounted
## Slice 345: small hardening. Routes between gates, saves with cells the build rules refuse.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func test_route_between_two_gates_is_not_empty() -> String:
	var nodes: Array[String] = PathNetwork.route_nodes("gate_west", "gate_south")
	if nodes.size() < 2:
		return "route_nodes(gate_west, gate_south) is empty: %s" % [nodes]
	if PathNetwork.route("gate_west", "gate_south").is_empty():
		return "route(gate_west, gate_south) has no line, nodes %s." % [nodes]
	if not nodes.has(PathNetwork.FARM):
		return "The gate-to-gate route should cross the farm: %s" % [nodes]
	return ""


func test_route_with_no_road_stays_empty() -> String:
	var nodes: Array[String] = PathNetwork.route_nodes("gate_west", "no_such_node")
	if not nodes.is_empty():
		return "A pair with no road must give no route: %s" % [nodes]
	if not PathNetwork.route("gate_west", "no_such_node").is_empty():
		return "A pair with no road must give no line."
	return ""


## refresh() leaves the light cap due on the next frame (the camera may not be ready at _ready).
func test_structures_refresh_leaves_the_light_cap_due() -> String:
	var view := StructuresView.new()
	view._cap_left = 99.0
	view.refresh()
	var left: float = view._cap_left
	view.free()
	if left > 0.0:
		return "After refresh the next _process should re-cap at once, timer is %s." % left
	return ""


## Loading never asks Structures._cell_problem (the colony ruin's rule is in it), so a
## save with a structure on a cell it now refuses still loads.
func test_load_tolerates_a_structure_on_a_cell_the_build_rules_refuse() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(345345)
	var cell := Vector2i(0, 0)  # the plot, which "stays clear"
	if Structures._cell_problem(cell, {}, {}, {}, 345345, Structures.NO_ORIGIN) == "":
		gs.free()
		return "The test cell should be refused by _cell_problem."
	var data: Dictionary = gs.farm_to_dict()
	data["structures"] = { cell: { "kind": str(Structures.KINDS[0]["id"]), "rot": 0 } }
	var problem: String = gs.farm_from_dict(data)
	if problem != "":
		problem = "A save with a structure on a refused cell must still load: %s" % problem
	gs.free()
	return problem
