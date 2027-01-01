class_name LinBasketUI
extends OfferSheet
## The list on Dr. Lin's big basket: what is wanted, who brought what, and a key to put in what you have.


func can_open() -> bool:
	return GameState.at_basket(GameState.local_player_id)


## A row that got no answer opens again once the basket or the money moves.
func _mark() -> Array:
	return [GameState.credits, GameState.basket_state.hash()]


func refresh() -> void:
	sheet.title.text = "Lin's basket"
	var entries: Array[Dictionary] = []
	var state: Dictionary = GameState.basket_state
	if state.is_empty():
		draw_list(entries, str(LinBasket.data.waiting) % [SP811.integer(int(LinBasket.data.start_after)), SP811.integer(LinBasket.sold_in_spec(GameState))])
		return
	var days: int = LinBasket.days_left(state, GameClock.get_day_index())
	var until: String = "The next list comes tomorrow." if days == 1 else "The next list comes in %s days." % SP811.integer(days)
	for slot: int in state.rows.size():
		entries.append(_entry(state, slot))
	entries.append({"id": "next", "text": "On the next list\n%s" % LinBasket.next_text(state)})
	var greeting: String = "The basket is full. Thank you." if LinBasket.is_full(state) else LinBasket.note_text(state)
	draw_list(entries, "%s %s" % [greeting, until])


func _entry(state: Dictionary, slot: int) -> Dictionary:
	var who: String = GameState.local_player_id
	var row: Dictionary = state.rows[slot]
	var id: String = "%d/%d" % [state.n, slot]
	var text: String = "%s, %s of %s" % [LinBasket.row_name(row), SP811.integer(LinBasket.inside(row)), SP811.integer(int(row.need))]
	if row.by.size() > 1:
		var shares: PackedStringArray = []
		for helper: String in row.by:
			shares.append("%s brought %s" % [CoopUI.player_name(helper), SP811.integer(row.by[helper])])
		text += "\n" + LinBasket.joined(shares) + "."
	if LinBasket.need_left(row) == 0:
		return {"id": id, "text": text + "\nThis line is done."}
	var deal: Dictionary = LinBasket.offer(GameState, who, slot)
	var entry: Dictionary = {"id": id, "key": "PUT IN", "why": deal.why, "action": &"put_in_basket", "args": [int(state.n), slot, deal.seen],
		"reply": "It is in the basket. Lin paid %s CR." % SP811.integer(deal.pay)}
	var each: int = LinBasket.each(GameState, who, row)
	if deal.why != "":
		if each > 0:
			text += "\nLin pays %s CR for each%s." % [SP811.integer(each), " one in spec" if row.kind == "crop" else ""]
	elif deal.name != "":
		text += "\n%s. Lin pays %s CR for it." % [deal.name, SP811.integer(deal.pay)]
	else:
		entry.key = "PUT IN %s" % SP811.integer(deal.count)
		text += "\nLin pays %s CR for %s." % [SP811.integer(deal.pay), "the one you have" if deal.count == 1 else "these %s" % SP811.integer(deal.count)]
		if deal.count > 1:
			entry.reply = "They are in the basket. Lin paid %s CR." % SP811.integer(deal.pay)
	entry.text = text
	return entry


func choose(entry: Dictionary) -> void:
	submit(entry)


func send(entry: Dictionary) -> String:
	return await FarmCommands.request(&"put_in_basket", entry.args)
