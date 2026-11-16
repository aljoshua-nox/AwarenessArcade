extends Control

const TextStyle := preload("res://scripts/systems/text_style.gd")
const MenuStyle := preload("res://scripts/systems/menu_style.gd")
const ScamCheckData := preload("res://scripts/scam_check/scam_check_data.gd")
const TypeOn := preload("res://scripts/systems/type_on.gd")

const SCAM_CHECK_SCENE := "res://scenes/scam_check/scam_check.tscn"

# The one line on a closing screen about the player's own phone rather than the
# case, so it is on the five true endings only - the end of a run. 1326 is the
# government's anti-scam hotline (the CICC's Inter-Agency Response Center),
# checked 2026-09-27 against the BSP's September 2025 complaint guide. Check it
# again against an official source before changing it.
const HOTLINE_LINE := "Got a scam call or text? Report it to 1326, the government's anti-scam hotline."

# The five closing outcomes are `SessionState.ENDINGS`; a final ending's title
# is "Case Closed: " over the record's title. These are the mid-case summaries.
const OUTCOME_LABELS := {
	"success": "Case Lead Confirmed",
	"partial": "Investigation Incomplete",
	"whistleblower": "Whistleblower Secured",
	"turned": "Witness Came Forward",
	"owner_named": "Owner Named",
	"failure": "Lead Lost",
}

const OUTCOME_MESSAGES := {
	"success": "You connected the testimony to hard evidence. This lead is strong enough to push the investigation forward.",
	"partial": "You have a rough picture of what happened, but nothing yet that ties it to the wider operation. The case needs more.",
	"whistleblower": "The suspect agreed to identify the wider operation. The case against the call center no longer rests on one person's word.",
	"turned": "Someone inside the operation has agreed to say what the floor above does. The fourth floor is open to you now.",
	"owner_named": "Someone inside the operation has put a name to the company that owns it. The case reaches above the call floors now - the name is in your evidence.",
	"building_stands": "Both call floors are gone. The company that owns them was never named by anyone inside, and an owner nobody names signs the next lease.",
	"failure": "This lead has gone cold. The person you spoke with wasn't willing to give you anything more.",
	"full_takedown": "Every testimony you gathered held up, and someone inside named the owner. The operation is being dismantled from the top down - the company, not just the people who made the calls for it.",
	"partial_justice": "The callers face consequences, but every statement you gathered came from the same scam. One scam is one team's work, not an operation - and the people running the rest of the floor were never reached.",
	"bribed": "The investigation ends here - not because the evidence ran out, but because it stopped being pursued.",
	"insufficient_evidence": "The file closes with nobody charged. The calls are documented, the people who took them are on record, and the operation that made them is still a phone number nobody can attach a name to.",
}

# Whether the player could name the manipulation does not decide who gets
# arrested - that is what the evidence is for, and gating justice behind a quiz
# score would punish the wrong thing. What it decides is whether they leave able
# to recognize the next one, which is the entire point of the game, so the
# ending has to say it out loud instead of leaving it in a scorecard.
const AWARENESS_VERDICTS := {
	"full_takedown": {
		"sharp": "You did not only close it - you can name every lever they pulled. The office is gone, and so is the part of this that could ever be used on you.",
		"mixed": "Some of what it ran on still went past you unnamed, though, and those same lines are being read off a script somewhere else tonight.",
		"blind": "The office is gone. The scripts are not. You took an operation apart without once naming what it actually did to people - and the next crew will use the same ones, because they work.",
	},
	"building_stands": {
		"sharp": "You named every lever they pulled and took both floors down with it. What you never got was a name for the man above them - and understanding how a fraud works is not the same as knowing who is paid when it does.",
		"mixed": "Two floors gone, some of what they ran on still unnamed, and the owner unnamed with it. The next lease will be signed by the same hand.",
		"blind": "The floors are gone. You never named what they did, and nobody inside ever named who they did it for. The building is already advertising the space.",
	},
	"partial_justice": {
		"sharp": "You could not reach the top of it, but you understood it. That is the part of an unfinished case that still protects somebody.",
		"mixed": "A partial case and a partial reading of it. Both are fixable. Neither is fixed yet.",
		"blind": "The callers face consequences, and nobody involved - including you - ever said out loud what they were actually doing.",
	},
	"insufficient_evidence": {
		"sharp": "You read every tactic correctly and still could not make the case. That is worth separating out: understanding how a fraud works is not the same as being able to prove who ran it, and the second one needs witnesses who are still willing to talk.",
		"mixed": "The case ran out of people willing to carry it. Some of what it ran on you named; the rest went past you, and there is nobody left to ask about it.",
		"blind": "Nothing was proved and nothing was understood. The operation is still working, the scripts are still on the desk, and the only record of any of it is a file that says a number of people received calls.",
	},
	"bribed": {
		"sharp": "You named every tactic correctly. You understood exactly what was done to every person you sat across from. Then you were offered money, and it turned out that understanding was never the thing standing in the way.",
		"mixed": "You saw some of it clearly. It made no difference to what you did with the envelope.",
		"blind": "You never named what they were doing, and then you took their money. The two are not unrelated - it is easier to accept payment for something you have declined to describe.",
	},
}

var title_label: Label
var outcome_label: Label
var outcome_note: RichTextLabel
var scorecard_value: RichTextLabel
var awareness_title: Label
var awareness_bar: ProgressBar
var case_profile: RichTextLabel
var evidence_value: RichTextLabel
var milestones_value: RichTextLabel
var evidence_header: Button
var milestones_header: Button
# The other half of each list: what a victim handed over rather than what the
# interview earned, and what was read off a wall rather than turned up in a room.
var records_value: RichTextLabel
var observations_value: RichTextLabel
var records_header: Button
var observations_header: Button
var continue_button: Button
var reopen_button: Button
# Offered on a closing screen while a Scam Check is waiting for its after half.
var after_check_button: Button
var button_row: HBoxContainer
# The checkpoint chooser: shown in place of the button row while the player
# picks a door to go back to.
var reopen_box: VBoxContainer
var reopen_list: VBoxContainer
var type_tween: Tween


func _ready() -> void:
	# The five true endings get their music and go on the record; a mid-case
	# summary does neither.
	if SessionState.is_final_outcome(SessionState.investigation_outcome):
		AudioManager.stop_ambience()
		AudioManager.play_music("ending", -12.0)
		SessionState.record_ending(SessionState.investigation_outcome)
		ScamCheckData.new().note_ending(SessionState.investigation_outcome)
	_build_ui()
	_refresh_view()
	# Only a closing screen types. A mid-case summary comes up after every
	# interview and part of it is the line just read, so it is shown whole.
	if SessionState.is_final_outcome(SessionState.investigation_outcome):
		type_tween = TypeOn.start(self, [outcome_note])


# On the five endings the verdict types in; the reference under it is there
# from the start. Enter or a click anywhere shows the rest of it at once. The
# click is not consumed, so a button under it still presses.
func _input(event: InputEvent) -> void:
	if not is_typing():
		return
	if event.is_action_pressed("ui_accept"):
		finish_typing()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		finish_typing()


func is_typing() -> bool:
	return TypeOn.is_typing(type_tween)


func finish_typing() -> void:
	TypeOn.finish(type_tween, [outcome_note])
	type_tween = null


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var background := TextureRect.new()
	background.texture = load("res://assets/art/backgrounds/jose-losada-DyFjxmHt3Es-unsplash.jpg")
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(background)

	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, TextStyle.BACKDROP_DIM)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		root_margin.add_theme_constant_override(side, 16)
	add_child(root_margin)

	# A fixed-width column centered by spacers, filling the available height, so
	# the reading measure stays comfortable and the panel has a real bottom to
	# pin the buttons to.
	var centring_row := HBoxContainer.new()
	centring_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centring_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_margin.add_child(centring_row)

	var left_spacer := Control.new()
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centring_row.add_child(left_spacer)

	# The menus' window (MenuStyle). Only the button row wears the pixel font;
	# the section headers and the reopen list are read, so they keep the body font.
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.size_flags_vertical = Control.SIZE_FILL
	panel.theme = MenuStyle.theme(false)
	centring_row.add_child(panel)
	MenuStyle.dress_window(panel)

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centring_row.add_child(right_spacer)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	title_label = Label.new()
	MenuStyle.style_title(title_label, 32)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title_label)

	# In the button font, colored by how the case went (_outcome_tone).
	outcome_label = Label.new()
	outcome_label.add_theme_font_override("font", MenuStyle.BUTTON_FONT)
	outcome_label.add_theme_font_size_override("font_size", 24)
	outcome_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(outcome_label)

	var body_scroll := ScrollContainer.new()
	body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(body_scroll)

	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 14)
	body_scroll.add_child(gutter)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	gutter.add_child(body)

	# The verdict is the ending. It gets the room, and the reference material
	# below it does not compete with it for attention.
	outcome_note = RichTextLabel.new()
	# Text with no box of its own - the panel around it is the box.
	outcome_note.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	outcome_note.bbcode_enabled = true
	outcome_note.fit_content = true
	outcome_note.custom_minimum_size = Vector2(0, 60)
	TextStyle.use_reading_size(outcome_note)
	TypeOn.prepare(outcome_note)
	body.add_child(outcome_note)

	body.add_child(_rule())

	awareness_title = Label.new()
	awareness_title.text = "Awareness"
	body.add_child(awareness_title)

	awareness_bar = ProgressBar.new()
	awareness_bar.custom_minimum_size = Vector2(0, 14)
	awareness_bar.min_value = 0.0
	awareness_bar.max_value = 100.0
	awareness_bar.show_percentage = false
	body.add_child(awareness_bar)

	scorecard_value = RichTextLabel.new()
	# Text with no box of its own - the panel around it is the box.
	scorecard_value.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	scorecard_value.bbcode_enabled = true
	scorecard_value.fit_content = true
	body.add_child(scorecard_value)

	body.add_child(_rule())

	# What the case actually holds, in one line, before any of the lists: the
	# player should not have to count rows to learn it.
	case_profile = RichTextLabel.new()
	# Text with no box of its own - the panel around it is the box.
	case_profile.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	case_profile.bbcode_enabled = true
	case_profile.fit_content = true
	body.add_child(case_profile)

	# Evidence and milestones are reference, not reading. Collapsed by default
	# so a full case file does not bury the ending under forty lines of list;
	# nothing is removed, it is one click away. Split in two because the halves
	# are not the same thing: a victim's whole pool is seeded when the interview
	# opens, so most of the old flat list was handed over rather than earned,
	# and the same list also carried what the player read off a poster.
	var evidence_section := _add_collapsible(body, "Statements secured")
	evidence_header = evidence_section["header"]
	evidence_value = evidence_section["body"]

	var records_section := _add_collapsible(body, "Records on file")
	records_header = records_section["header"]
	records_value = records_section["body"]

	var milestones_section := _add_collapsible(body, "What the interviews turned up")
	milestones_header = milestones_section["header"]
	milestones_value = milestones_section["body"]

	var observations_section := _add_collapsible(body, "What you noticed along the way")
	observations_header = observations_section["header"]
	observations_value = observations_section["body"]

	# Reopening the case: the doors the run committed itself at, as buttons.
	# Takes the button row's place while open, the way the pause menu's
	# confirm step does.
	reopen_box = VBoxContainer.new()
	reopen_box.add_theme_constant_override("separation", 8)
	reopen_box.visible = false
	column.add_child(reopen_box)

	var reopen_title := Label.new()
	reopen_title.text = "Reopen the case from before..."
	reopen_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reopen_box.add_child(reopen_title)

	reopen_list = VBoxContainer.new()
	reopen_list.add_theme_constant_override("separation", 8)
	reopen_box.add_child(reopen_list)

	var reopen_back := Button.new()
	reopen_back.text = "Back"
	reopen_back.custom_minimum_size = Vector2(160, 40)
	reopen_back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reopen_back.pressed.connect(_show_button_row)
	reopen_box.add_child(reopen_back)
	_pixel_button(reopen_back)

	button_row = HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 12)
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(button_row)

	continue_button = Button.new()
	continue_button.text = "Return to the Street"
	continue_button.custom_minimum_size = Vector2(200, 44)
	continue_button.pressed.connect(_on_continue_pressed)
	button_row.add_child(continue_button)

	reopen_button = Button.new()
	reopen_button.text = "Reopen the Case"
	reopen_button.custom_minimum_size = Vector2(200, 44)
	reopen_button.tooltip_text = "Go back to a suspect's door with the case as it was, and take it somewhere else."
	reopen_button.pressed.connect(_on_reopen_pressed)
	button_row.add_child(reopen_button)

	after_check_button = Button.new()
	after_check_button.text = "Take the After Check"
	after_check_button.custom_minimum_size = Vector2(220, 44)
	after_check_button.tooltip_text = "The second half of Spot the Scam, which you took before playing."
	after_check_button.pressed.connect(_on_after_check_pressed)
	button_row.add_child(after_check_button)

	var main_menu_button := Button.new()
	main_menu_button.text = "Main Menu"
	main_menu_button.custom_minimum_size = Vector2(160, 44)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	button_row.add_child(main_menu_button)

	for button in button_row.get_children():
		_pixel_button(button as Button)


func _pixel_button(button: Button) -> void:
	button.theme_type_variation = MenuStyle.PIXEL_BUTTON
	MenuStyle.hover_selects(button)


# How the case went, as the outcome line's color. Never gold across the board:
# a trophy color on Compromised or The Owner Walks would celebrate the harm.
static func _outcome_tone(outcome: String) -> String:
	match outcome:
		"full_takedown", "success", "whistleblower", "turned", "owner_named":
			return TextStyle.COLOR_CORRECT
		"building_stands", "partial_justice", "partial":
			return TextStyle.COLOR_TACTIC
		"bribed", "insufficient_evidence", "failure":
			return TextStyle.COLOR_WRONG
	return TextStyle.COLOR_SPEECH


# The themed fill is red, which reads as failure at any value. Color it by
# tier instead so a strong reading looks like one.
func _tint_awareness_bar() -> void:
	var fill := StyleBoxFlat.new()
	match SessionState.get_awareness_tier():
		SessionState.AWARENESS_SHARP:
			fill.bg_color = Color(TextStyle.COLOR_CORRECT)
		SessionState.AWARENESS_BLIND:
			fill.bg_color = Color(TextStyle.COLOR_WRONG)
		_:
			fill.bg_color = Color(TextStyle.COLOR_TACTIC)
	fill.corner_radius_top_left = 2
	fill.corner_radius_top_right = 2
	fill.corner_radius_bottom_left = 2
	fill.corner_radius_bottom_right = 2
	awareness_bar.add_theme_stylebox_override("fill", fill)


func _rule() -> Control:
	var rule := ColorRect.new()
	rule.color = Color(MenuStyle.GOLD_DIM, 0.45)
	rule.custom_minimum_size = Vector2(0, 1)
	return rule


# A header button that shows or hides its own body. Deliberately plain - the
# arrow and the count carry the affordance.
func _add_collapsible(parent: VBoxContainer, title: String) -> Dictionary:
	var header := Button.new()
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.flat = true
	header.set_meta("title", title)
	parent.add_child(header)

	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.visible = false
	parent.add_child(card)

	var body := RichTextLabel.new()
	# Text with no box of its own - the panel around it is the box.
	body.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	body.bbcode_enabled = true
	# fit_content inside the screen's ScrollContainer: a fixed height would
	# silently clip the list as it grows, which is a bug this project has hit
	# three times already.
	body.fit_content = true
	body.visible = false
	card.add_child(body)

	header.pressed.connect(_toggle_section.bind(header, body))
	return {"header": header, "body": body}


func _toggle_section(header: Button, body: RichTextLabel) -> void:
	body.visible = not body.visible
	(body.get_parent() as Control).visible = body.visible
	_refresh_section_header(header, body)


func _refresh_section_header(header: Button, body: RichTextLabel) -> void:
	var arrow := "v" if body.visible else ">"
	header.text = "%s  %s   (%d)" % [arrow, str(header.get_meta("title", "")), int(header.get_meta("count", 0))]


func _refresh_view() -> void:
	var case_title := SessionState.investigation_case_title
	var person_name := SessionState.investigation_person_name
	if person_name.is_empty() or case_title.contains(person_name):
		title_label.text = case_title
	else:
		title_label.text = "%s - %s" % [case_title, person_name]
	var outcome := SessionState.investigation_outcome
	var is_final := SessionState.is_final_outcome(outcome)
	if is_final:
		outcome_label.text = "Case Closed: %s" % SessionState.ending_title(outcome)
	else:
		outcome_label.text = OUTCOME_LABELS.get(outcome, "Interview Concluded")
	outcome_label.add_theme_color_override("font_color", Color.html(_outcome_tone(outcome)))
	continue_button.visible = not is_final
	# A closing screen can send the player back to a suspect's door; a mid-case
	# summary has the street for that.
	reopen_button.visible = is_final and not SessionState.checkpoints.is_empty()
	after_check_button.visible = is_final and ScamCheckData.new().has_open_check()
	_show_button_row()
	var note_lines: Array[String] = []
	note_lines.append(OUTCOME_MESSAGES.get(outcome, ""))
	note_lines.append(SessionState.investigation_outcome_note)
	var verdict := _awareness_verdict(outcome)
	if not verdict.is_empty():
		note_lines.append(verdict)
	# Two running numbers do not need a paragraph each.
	var numbers := "Cooperation %d / 100     Credibility %d / 100     Statements %d / %d" % [
		SessionState.investigation_cooperation,
		SessionState.detective_credibility,
		SessionState.statements_taken,
		SessionState.STATEMENT_BUDGET]
	if is_final:
		# The record is the reason to come back: it says how many are left.
		numbers += "\nEndings on record: %d of %d" % [
			SessionState.endings_reached().size(), SessionState.ENDINGS.size()]
	note_lines.append("[color=#%s]%s[/color]" % [TextStyle.COLOR_NARRATION, numbers])
	if is_final:
		note_lines.append("[color=#%s]%s[/color]" % [TextStyle.COLOR_HINT, HOTLINE_LINE])
	outcome_note.text = "\n\n".join(note_lines)

	scorecard_value.text = _build_scorecard_text()
	var total := SessionState.tactic_reads_total
	awareness_bar.visible = total > 0
	if total > 0:
		awareness_bar.value = (float(SessionState.tactic_reads_correct) / float(total)) * 100.0
		awareness_title.text = "Awareness - %d of %d tactics named" % [
			SessionState.tactic_reads_correct, total]
	else:
		awareness_bar.value = 0.0
		awareness_title.text = "Awareness"
	_tint_awareness_bar()

	case_profile.text = _build_case_profile_text()

	var secured := _evidence_where(true)
	var records := _evidence_where(false)
	_fill_section(evidence_header, evidence_value, _build_evidence_text(secured),
		secured.size())
	_fill_section(records_header, records_value, _build_evidence_text(records),
		records.size())

	var from_case := _milestones_from(SessionState.MILESTONE_CASE)
	var from_field := _milestones_from(SessionState.MILESTONE_FIELD)
	_fill_section(milestones_header, milestones_value, _build_milestones_text(from_case),
		from_case.size())
	_fill_section(observations_header, observations_value, _build_milestones_text(from_field),
		from_field.size())


func _fill_section(header: Button, value: RichTextLabel, text: String, count: int) -> void:
	value.text = text
	header.set_meta("count", count)
	_refresh_section_header(header, value)


# Only the five true endings carry a verdict. The per-interview outcomes are
# mid-case summaries, where a closing statement on the player's awareness would
# be premature.
func _awareness_verdict(outcome: String) -> String:
	if not SessionState.is_final_outcome(outcome):
		return ""
	var tier := SessionState.get_awareness_tier()
	if tier == SessionState.AWARENESS_UNTESTED:
		return ""
	return str(AWARENESS_VERDICTS.get(outcome, {}).get(tier, ""))


func _build_scorecard_text() -> String:
	var lines: Array[String] = []
	if SessionState.tactic_reads_total <= 0:
		lines.append("[i]No manipulation tactics have been identified yet this session.[/i]")
	else:
		if SessionState.tactic_reads_correct == SessionState.tactic_reads_total:
			lines.append("You named the manipulation every time it was put in front of you.")
		elif SessionState.tactic_reads_correct == 0:
			lines.append("The tactics went unnamed. These scams work precisely because the pressure looks like ordinary procedure.")
		else:
			lines.append("Some of the manipulation went unnamed. Reviewing the tactics on file is worth the time.")
		# Naming the specific misses is the difference between a score and a
		# thing the player can go and look up - and the ending is the last
		# screen of the run, so nobody goes and looks it up. Each miss is
		# answered here with the catalogue's own defense, which is the one
		# sentence worth leaving with.
		lines.append_array(_build_missed_tactics_lines())

	var misses := SessionState.investigation_evidence_misses
	if misses > 0:
		lines.append("[b]Evidence misread:[/b] %d time(s) in this interview. Presenting something that doesn't prove what you claim costs you the room." % misses)

	return "\n\n".join(lines)


# A player who misread everything would otherwise get a wall of advice on the
# screen the lists were just trimmed off. Three is enough to teach and short
# enough to read; the rest keep their entry in the Tactics tab.
const MISSED_ANSWERED := 3


func _build_missed_tactics_lines() -> Array[String]:
	var lines: Array[String] = []
	var missed := SessionState.get_missed_tactic_entries()
	if missed.is_empty():
		return lines
	lines.append("[b]Went unnamed[/b]")
	for i in range(mini(missed.size(), MISSED_ANSWERED)):
		var entry: Dictionary = missed[i]
		var name := str(entry.get("tactic", ""))
		var advice := TacticNotebook.spot_it(str(entry.get("tactic_id", "")))
		if advice.is_empty():
			lines.append("[b]%s[/b]" % name)
		else:
			lines.append("[b]%s[/b]  [color=#%s]%s[/color]" % [name, TextStyle.COLOR_HINT, advice])
	var rest := missed.size() - MISSED_ANSWERED
	if rest > 0:
		lines.append("[color=#%s]...and %d more, on the journal's Tactics tab.[/color]" % [
			TextStyle.COLOR_NARRATION, rest])
	return lines


# The three facts the five endings are decided by, in one line: how many
# statements are on record, how many different scams they prove, and whether
# anybody named the company above the floors. Everything below this line is
# reference; this line is the case.
func _build_case_profile_text() -> String:
	var scams := {}
	for item in SessionState.investigation_inventory:
		if not bool(item.get("secured", false)):
			continue
		var scam := str(item.get("script", ""))
		if not scam.is_empty():
			scams[scam] = true
	var taken := SessionState.statements_taken
	var parts: Array[String] = []
	parts.append("%d statement%s taken" % [taken, "" if taken == 1 else "s"])
	parts.append("%d scam%s proved" % [scams.size(), "" if scams.size() == 1 else "s"])
	parts.append("owner named" if SessionState.owner_named() else "owner not named")
	return TextStyle.system("THE CASE FILE", " - ".join(parts), TextStyle.COLOR_HINT)


## Items the interview earned (`secured`) or ones the victim had on the table
## when it opened. The pool is seeded on entry, so the second list is most of it.
func _evidence_where(secured: bool) -> Array:
	var out: Array = []
	for item in SessionState.investigation_inventory:
		if bool(item.get("secured", false)) == secured:
			out.append(item)
	return out


func _milestones_from(source: String) -> Array:
	var out: Array = []
	for milestone in SessionState.reflection_milestones:
		# Anything recorded before the source was stamped reads as field work.
		if str(milestone.get("source", SessionState.MILESTONE_FIELD)) == source:
			out.append(milestone)
	return out


func _build_evidence_text(items: Array) -> String:
	if items.is_empty():
		return "[i]Nothing here yet.[/i]"
	# The description was already read in play, when the item was presented.
	# What is worth carrying out of the case is the item and the tactic it
	# proves, so each row is a name and a lesson rather than a paragraph.
	var lines: Array[String] = []
	for item in items:
		var label := str(item.get("label", "Evidence"))
		var tactic := str(item.get("tactic", ""))
		if tactic.is_empty():
			lines.append("[b]%s[/b]" % label)
		else:
			lines.append("[b]%s[/b]\n    [color=#%s]%s[/color]" % [label, TextStyle.COLOR_NARRATION, tactic])
	return "\n\n".join(lines)


func _build_milestones_text(items: Array) -> String:
	if items.is_empty():
		return "[i]Nothing here yet.[/i]"
	var lines: Array[String] = []
	for milestone in items:
		var title := str(milestone.get("title", ""))
		var detail := str(milestone.get("detail", ""))
		if detail.is_empty():
			lines.append("[b]%s[/b]" % title)
		else:
			lines.append("[b]%s[/b]\n    [color=#%s]%s[/color]" % [title, TextStyle.COLOR_NARRATION, detail])
	return "\n\n".join(lines)


func _on_continue_pressed() -> void:
	# Back to whichever street the player came in from - Sampaguita Street unless a
	# district set otherwise when its door was used.
	SessionState.go_to_scene(SessionState.urban_return_scene)


func _on_main_menu_pressed() -> void:
	SessionState.go_to_menu()


# The Scam Check comes back here when it is done, with the case as it was, so
# Reopen the Case is still on offer afterwards.
func _on_after_check_pressed() -> void:
	SessionState.scam_check_entry = SessionState.SCAM_CHECK_FROM_ENDING
	SessionState.go_to_scene(SCAM_CHECK_SCENE)


# One button per door, oldest first, each saying what the case held when the
# player went in so they can pick the one that leaves the ending they want
# open.
func _on_reopen_pressed() -> void:
	for child in reopen_list.get_children():
		reopen_list.remove_child(child)
		child.queue_free()
	for index in range(SessionState.checkpoints.size()):
		var checkpoint: Dictionary = SessionState.checkpoints[index]
		var button := Button.new()
		button.text = "%s\n%s" % [str(checkpoint.get("label", "")), _checkpoint_summary(checkpoint.get("state", {}))]
		button.custom_minimum_size = Vector2(0, 56)
		button.pressed.connect(SessionState.reopen_case.bind(index))
		reopen_list.add_child(button)
	button_row.visible = false
	reopen_box.visible = true


func _show_button_row() -> void:
	reopen_box.visible = false
	button_row.visible = true


func _checkpoint_summary(state: Dictionary) -> String:
	var inventory: Array = state.get("investigation_inventory", [])
	return "Statements %d of %d  -  Credibility %d  -  %d on file" % [
		int(state.get("statements_taken", 0)), SessionState.STATEMENT_BUDGET,
		int(state.get("detective_credibility", 0)), inventory.size()]
