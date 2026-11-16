extends Node

## Renders the investigation ending screen to PNGs so the layout can actually be
## looked at. Layout and density are the things a headless assertion cannot
## check, and this screen is the one that grows worst as a case fills up.
##
##   godot --path . res://tools/capture_ending.tscn
##
## Writes ending_collapsed.png and ending_expanded.png under user://, both with
## a worst-case case file loaded; then ending_reopen.png with the checkpoint
## chooser open over three doors, ending_bribed.png (the same file, Compromised), and menu_case_files.png - the main menu's
## Case Files with two of five endings on record - and menu_credits.png.

const END_SCENE := "res://scenes/investigation/investigation_end.tscn"
const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const CREDITS_SCENE := "res://scenes/main_menu/credits.tscn"
# The ending screen writes the record, so this run writes a scratch one.
const SCRATCH_RECORD := "user://capture_endings.cfg"


func _ready() -> void:
	_run.call_deferred()


func _settle(frames: int = 5) -> void:
	for i in range(frames):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _save(name: String) -> void:
	var path := "user://%s.png" % name
	var image := get_viewport().get_texture().get_image()
	if image.save_png(path) == OK:
		print("PREVIEW: %s" % ProjectSettings.globalize_path(path))
	else:
		printerr("could not save %s" % name)


# Everything a player could be holding at the final ending: the full evidence
# set from every case, plus every milestone. This is the case the screen has to
# survive, not the empty one.
func _seed_worst_case() -> void:
	SessionState.reset_session()
	SessionState.investigation_case_title = "The Elena Cruz Confrontation"
	SessionState.investigation_person_name = "Elena Cruz"
	SessionState.investigation_outcome = "full_takedown"
	SessionState.investigation_outcome_note = "She stopped talking the moment the second testimony was read to her."
	SessionState.investigation_cooperation = 58
	SessionState.detective_credibility = 82

	for i in range(4):
		# Real ids, so the worst-case shot shows the advice a miss is answered with.
		SessionState.record_tactic_read(i < 3, "Tactic %d" % i,
			["manufactured_urgency", "impossible_scan", "advance_fee", "authority_impersonation"][i % 4])

	for path in ["res://resources/cases/interview_case_001.json",
			"res://resources/cases/interview_case_002.json",
			"res://resources/cases/interview_case_003.json",
			"res://resources/cases/interview_case_004.json"]:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var data: Dictionary = parsed
		for item in data.get("evidence", []):
			if item is Dictionary:
				SessionState.add_evidence(item)
		for node in data.get("nodes", {}).values():
			for granted in node.get("grants_evidence", []):
				if granted is Dictionary:
					var earned: Dictionary = granted.duplicate()
					earned["secured"] = true
					earned["script"] = str(data.get("person", {}).get("script", ""))
					SessionState.add_evidence(earned)
			var quiz: Dictionary = node.get("tactic_quiz", {})
			var milestone: Dictionary = quiz.get("milestone", node.get("milestone", {}))
			if not milestone.is_empty():
				SessionState.record_reflection_milestone(
					str(milestone.get("title", "")), str(milestone.get("detail", "")),
					SessionState.MILESTONE_CASE)


func _run() -> void:
	SessionState.ending_record_path = SCRATCH_RECORD
	# A closing screen notes its ending on a waiting Scam Check; keep that off
	# the player's record too.
	SessionState.scam_check_path = "user://capture_endings_scam_check.cfg"
	SessionState.clear_ending_record()
	_seed_worst_case()
	print("seeded %d evidence, %d milestones" % [
		SessionState.investigation_inventory.size(),
		SessionState.reflection_milestones.size()])

	# The doors a full run went through, so the chooser has its longest list.
	var held := SessionState.investigation_inventory.duplicate(true)
	SessionState.investigation_inventory = held.slice(0, 3)
	SessionState.statements_taken = 2
	SessionState.detective_credibility = 68
	SessionState.push_checkpoint("marco_navarro", "Before Marco Navarro")
	SessionState.investigation_inventory = held.slice(0, 6)
	SessionState.statements_taken = 3
	SessionState.detective_credibility = 86
	SessionState.push_checkpoint("dennis_mercado", "Before Dennis Mercado")
	SessionState.investigation_inventory = held
	SessionState.statements_taken = 4
	SessionState.detective_credibility = 82
	SessionState.push_checkpoint("elena_cruz", "Before Elena Cruz")

	var view: Node = load(END_SCENE).instantiate()
	add_child(view)
	view.finish_typing()
	await _settle()
	_save("ending_collapsed")

	for pair in [[view.evidence_header, view.evidence_value],
			[view.records_header, view.records_value],
			[view.milestones_header, view.milestones_value],
			[view.observations_header, view.observations_value]]:
		view._toggle_section(pair[0], pair[1])
	await _settle()
	_save("ending_expanded")

	for pair in [[view.evidence_header, view.evidence_value],
			[view.records_header, view.records_value],
			[view.milestones_header, view.milestones_value],
			[view.observations_header, view.observations_value]]:
		view._toggle_section(pair[0], pair[1])
	view._on_reopen_pressed()
	await _settle()
	_save("ending_reopen")
	remove_child(view)
	view.queue_free()

	# The same file closed the wrong way: the outcome line in red, not gold.
	SessionState.investigation_outcome = "bribed"
	# Elena's end_bribed prompt, as the interview would have left it.
	SessionState.investigation_outcome_note = "You walk out with money in your account and a case that quietly goes nowhere. Marco's statement sits in a drawer, unopened. The forty headsets are back on by Monday, calling a list that now has more names on it, with notes in the margin. Somewhere, the witnesses who trusted you are still waiting for a call that is never coming."
	view = load(END_SCENE).instantiate()
	add_child(view)
	view.finish_typing()
	await _settle()
	_save("ending_bribed")
	remove_child(view)
	view.queue_free()

	# The menu's Case Files, with the takedown above and one more on record.
	SessionState.record_ending("bribed")
	var menu: Node = load(MENU_SCENE).instantiate()
	add_child(menu)
	await _settle()
	_save("menu_main")
	menu._open_case_files()
	await _settle()
	_save("menu_case_files")
	menu._ask_to_clear()
	await _settle()
	_save("menu_case_files_clear")
	remove_child(menu)
	menu.queue_free()

	var credits: Node = load(CREDITS_SCENE).instantiate()
	add_child(credits)
	await _settle()
	_save("menu_credits")

	SessionState.clear_ending_record()
	await AudioManager.settle()
	get_tree().quit()
