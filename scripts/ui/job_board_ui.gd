class_name JobBoardUI
extends OfferSheet


func can_open() -> bool:
	return GameState.at_job_board(GameState.local_player_id)


func refresh() -> void:
	sheet.title.text = "Job board"
	var entries: Array[Dictionary] = []
	for index: int in GameState.job_board.size():
		var job: Dictionary = GameState.job_board[index]
		var due: int = GameClock.get_day_index() + maxi(0, int(job.get("due_in_days", 2)))
		var text: String = "%s for %s\n%s CR, due day %s" % [job.item, job.customer, SP811.integer(job.pay), SP811.integer(due)]
		entries.append({"id": job.id, "text": text, "key": "ACCEPT", "why": GameState.job_accept_problem(job),
			"action": &"accept_job", "args": [index, str(job.id)], "reply": "Accepted. Due day %s." % SP811.integer(due)})
	if not GameState.active_jobs.is_empty():
		entries.append({"id": "taken", "text": "Accepted jobs"})
		for job: Dictionary in GameState.active_jobs:
			entries.append({"id": job.job_id, "text": GameState.active_job_text(job)})
	var note: String = GameState.job_board_note() if GameState.job_board.is_empty() else GameState.job_board_slot_note()
	if note != "" and hint != "":
		entries.push_front({"id": "note", "text": note})
	draw_list(entries, note if note != "" else "Open jobs")


func choose(entry: Dictionary) -> void:
	submit(entry)
