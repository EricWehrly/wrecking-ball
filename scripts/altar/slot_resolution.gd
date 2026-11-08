class_name SlotResolution
extends RefCounted
## Why one slot ended up with what it did.

enum Outcome { PREFERRED, FALLBACK, EMPTY_ACCEPTED, BODY_DEFAULT, UNFILLED }

var slot_index: int
var slot_key: StringName
var picked: StringName = &""
var rank: int = 0
var outcome: Outcome = Outcome.UNFILLED
## Chain entries passed over, in chain order: `{id: StringName, why: String}`.
var skipped: Array[Dictionary] = []


func text() -> String:
	var head := "%s: " % slot_key
	match outcome:
		Outcome.PREFERRED:
			head += "%s (#1 choice)" % picked
		Outcome.FALLBACK:
			head += "%s (fallback #%d)" % [picked, rank]
		Outcome.EMPTY_ACCEPTED:
			head += "empty (chain accepts empty at #%d)" % rank
		Outcome.BODY_DEFAULT:
			head += "%s (body default; chain exhausted)" % picked
		Outcome.UNFILLED:
			head += "empty (chain exhausted, no body default)"
	for entry in skipped:
		head += "\n    skipped %s: %s" % [entry.id, entry.why]
	return head
