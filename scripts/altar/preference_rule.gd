class_name PreferenceRule
extends RefCounted
## "If `when_ref` is (not) equipped in another slot, forbid `forbid_ref`" in
## `in_slot` (any slot when empty). A reference names a tag or a component id.

var when_ref: StringName
var when_present: bool = true
var forbid_ref: StringName
var in_slot: StringName = &""


static func make(p_when_ref: StringName, p_when_present: bool, p_forbid_ref: StringName, p_in_slot: StringName = &"") -> PreferenceRule:
	var rule := PreferenceRule.new()
	rule.when_ref = p_when_ref
	rule.when_present = p_when_present
	rule.forbid_ref = p_forbid_ref
	rule.in_slot = p_in_slot
	return rule


func applies_to_slot(slot_key: StringName) -> bool:
	return in_slot == &"" or in_slot == slot_key


func describe() -> String:
	var condition := "%s equipped" % when_ref if when_present else "no %s equipped" % when_ref
	var scope := " in %s" % in_slot if in_slot != &"" else ""
	return "no %s%s if %s" % [forbid_ref, scope, condition]


func equals(other: PreferenceRule) -> bool:
	return when_ref == other.when_ref and when_present == other.when_present \
		and forbid_ref == other.forbid_ref and in_slot == other.in_slot
