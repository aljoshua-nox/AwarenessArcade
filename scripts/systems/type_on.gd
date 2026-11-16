extends RefCounted

## Types text in instead of showing it as a block, for the screens that are
## read once: a sign or a station, the shift summary, an ending. The transcript,
## the interview and the talk box have typewriters of their own, at this speed.
##
## The text is laid out whole before any of it shows (prepare()), so a box sized
## from its text does not grow or jump while it types. Skipping is the caller's
## job and always means "show the rest" - finish() - never "close".
##
## Preloaded, not a class_name - see text_style.gd.

const CHARS_PER_SECOND := 55.0


## Call once on each label that will type.
static func prepare(label: RichTextLabel) -> void:
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING


## Types the labels in one after another, in order. Returns the tween, or null
## when there is nothing to type. `then` runs when the last one has finished.
static func start(owner: Node, labels: Array, then: Callable = Callable()) -> Tween:
	var tween: Tween = null
	for item in labels:
		var label: RichTextLabel = item
		var count := label.get_total_character_count()
		if count <= 0:
			label.visible_ratio = 1.0
			continue
		label.visible_ratio = 0.0
		if tween == null:
			tween = owner.create_tween()
		tween.tween_property(label, "visible_ratio", 1.0, float(count) / CHARS_PER_SECOND)
	if tween != null and then.is_valid():
		tween.tween_callback(then)
	return tween


static func is_typing(tween: Tween) -> bool:
	return tween != null and tween.is_valid() and tween.is_running()


## Shows everything at once. `then` is not run - the caller does what it needs.
static func finish(tween: Tween, labels: Array) -> void:
	if tween != null and tween.is_valid():
		tween.kill()
	for item in labels:
		(item as RichTextLabel).visible_ratio = 1.0
