extends RefCounted
## Finite event facts and data-defined chapters. No event history grows with play time.

const PATH := "res://assets/data/coastal_story.json"
const EVENT_KINDS := ["talk", "arrive", "forage", "trade", "place", "cat", "choice"]
var data: Dictionary
var tracked: Dictionary = {}
var facts: Dictionary = {}
var chapter := 0
var intro := "pending"
var ending_seen := false
var change_title := ""
var ending_fallback := ""

func setup() -> void:
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not is_valid_definition(source):
		push_error("Invalid coastal story definition")
		return
	data = source
	for key in data.trackedEvents:
		tracked[key] = true

func apply_town_story_text(overlay: Dictionary) -> bool:
	var updated := data.duplicate(true)
	updated.introduction.merge(overlay.introduction, true)
	updated.ending.merge(overlay.ending, true)
	if overlay.chapterTitles.size() != updated.chapters.size() or not overlay.get("endingFallback") is String or overlay.endingFallback.is_empty():
		return false
	for i in updated.chapters.size():
		updated.chapters[i].title = overlay.chapterTitles[i]
	if not is_valid_definition(updated):
		return false
	data = updated
	ending_fallback = overlay.endingFallback
	return true

func ending_card() -> Dictionary:
	if ending_fallback == "":
		return data.ending
	for resident in ["cafe_keeper", "grocery_keeper", "bay_fisher"]:
		if not facts.has("talk:" + resident):
			var card: Dictionary = data.ending.duplicate()
			card.text = ending_fallback
			return card
	return data.ending

static func event_key_is_valid(key: Variant) -> bool:
	if not key is String:
		return false
	var bits: PackedStringArray = key.split(":", true)
	return bits.size() == 2 and bits[0] in EVENT_KINDS and (bits[1].is_valid_identifier() or bits[1] == "*" or _semantic_id(bits[1]))

static func _semantic_id(key: String) -> bool:
	var parts := key.split(".")
	return parts.size() > 1 and Array(parts).all(func(part): return part.is_valid_identifier())

static func is_valid_definition(source: Variant) -> bool:
	if not source is Dictionary or source.get("version") != 1 or not source.get("chapters") is Array or source.chapters.is_empty() or not source.get("trackedEvents") is Array:
		return false
	if not source.get("introduction") is Dictionary or not source.get("ending") is Dictionary or not source.get("locations") is Array:
		return false
	for key in ["id", "title", "text", "read", "skip"]:
		if not source.introduction.get(key) is String or source.introduction[key].is_empty():
			return false
	for key in ["title", "text", "close"]:
		if not source.ending.get(key) is String or source.ending[key].is_empty():
			return false
	var keys := {}
	for key in source.trackedEvents:
		if not event_key_is_valid(key) or keys.has(key):
			return false
		keys[key] = true
	var ids := {}
	for act in source.chapters:
		if not act is Dictionary or not act.get("id") is String or ids.has(act.id) or not act.get("title") is String or not act.get("when") is Dictionary or act.when.size() != 1:
			return false
		ids[act.id] = true
		var operation: String = act.when.keys()[0]
		if operation not in ["all", "any"] or not act.when[operation] is Array or act.when[operation].is_empty() or not act.when[operation].all(func(key): return keys.has(key)):
			return false
	return true

func reset(legacy := false) -> void:
	facts.clear()
	chapter = 0
	intro = "legacy" if legacy else "pending"
	ending_seen = false
	change_title = ""

func record(kind: String, id: String) -> void:
	if data.is_empty() or not event_key_is_valid(kind + ":" + id) or id == "*":
		return
	for key in [kind + ":" + id, kind + ":*"]:
		if tracked.has(key):
			facts[key] = true
	if chapter >= data.chapters.size():
		return
	var requirement: Dictionary = data.chapters[chapter].when
	var met := false
	if requirement.has("all"):
		met = requirement.all.all(func(key): return facts.has(key))
	else:
		# The closing act needs a new act of returning, resting, or furnishing.
		met = kind + ":" + id in requirement.any or kind + ":*" in requirement.any
	if met:
		chapter += 1
		if chapter < data.chapters.size():
			change_title = data.chapters[chapter].title

func serialize() -> Dictionary:
	return {"version":1,"intro":intro,"chapter":chapter,"facts":facts.duplicate(),"endingSeen":ending_seen}

func validate(saved: Variant) -> bool:
	if not saved is Dictionary or saved.get("version") != 1 or saved.get("intro") not in ["pending", "read", "skipped", "legacy"] or not saved.get("facts") is Dictionary or not saved.get("endingSeen") is bool:
		return false
	var index = saved.get("chapter")
	if typeof(index) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(index)) or index != int(index) or index < 0 or index > data.get("chapters", []).size():
		return false
	if saved.endingSeen and index != data.chapters.size():
		return false
	return saved.facts.keys().all(func(key): return tracked.has(key) and saved.facts[key] == true)

func restore(saved: Dictionary) -> void:
	reset(saved.is_empty())
	if not saved.is_empty():
		facts = saved.facts.duplicate()
		intro = saved.intro
		chapter = int(saved.chapter)
		ending_seen = saved.endingSeen
