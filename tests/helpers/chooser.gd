extends RefCounted
## Finds the page where a player chooses who they are (ChooseHeroUI), wherever it was opened.


static func page() -> ChooseHeroUI:
	for node: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(QuestsUI.MODAL_GROUP):
		if node is ChooseHeroUI and not node.is_queued_for_deletion():
			return node
	return null


## Takes the page away again. True when there was one and it showed.
static func take() -> bool:
	var open: ChooseHeroUI = page()
	if open == null:
		return false
	var shown: bool = open.is_visible_in_tree()
	open._dismiss()
	open.free()
	return shown
