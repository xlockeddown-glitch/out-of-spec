extends RefCounted
## What people say comes up on a card with their name, not only in the corner log.

const Ground := preload("res://tests/test_groundfall_ui.gd")


static func _words_on(card: SideCardUI) -> String:
	return (card._scroll.get_child(0).get_child(0) as Label).text


func test_the_card_heads_the_words_with_the_name() -> String:
	var root: Window = Engine.get_main_loop().root
	var home := Node.new()
	root.add_child(home)
	var why := ""
	for case: Array in [
		["Nettie", "Lovely morning for it.", "Lovely morning for it."],
		["Captain Ondine Quill", "ONDINE QUILL: We are at the colony.", "We are at the colony."],
		["Dov and Quade", "DOV: Hello.\nQUADE: Hello.", "DOV: Hello.\nQUADE: Hello."],
		["Roz and Chet", "CHET: It is about eight.", "CHET: It is about eight."],
	]:
		SideCardUI.open_words(home, case[0], case[1])
		var card := home.get_child(-1) as SideCardUI
		if card == null or card._shell.title.text != case[0] or _words_on(card) != case[2]:
			why = "The card for %s did not read as it should." % case[0]
		if card != null:
			card.free()
	SideCardUI.open_words(home, "Nettie", "")
	if why == "" and home.get_child_count() != 0:
		why = "With nothing said there should be no card."
	home.free()
	return why


func test_e_at_nettie_with_nothing_for_you_opens_her_card() -> String:
	return await Ground.new()._on_the_farm(_at_nettie, func() -> void: GameState.side_state = SideCase.clean())


func _at_nettie(world: RefCounted, farm: Node) -> String:
	if TryoutCorner.page_for(GameState) != "":
		return "This farm should have no page at Nettie yet."
	await world._stand(TryoutCorner.NETTIE_AT + Vector2(-0.6, 1.2))
	Engine.get_main_loop().root.push_input(world._press(KEY_E))
	await world._frames(4)
	var card := farm.get_child(-1) as SideCardUI
	if card == null or card._shell.title.text != "Nettie" or _words_on(card) != TryoutCorner.small_talk(GameState):
		return "E at Nettie should put what she says on a card."
	card._close.pressed.emit()
	await world._frames(2)
	return ""
