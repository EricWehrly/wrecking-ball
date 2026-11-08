class_name AltarRuleToggleRequested
extends RefCounted
## UI intent: switch one of the preset conditional rules on or off for the selected body.

var rule_key: StringName


func _init(p_rule_key: StringName) -> void:
	rule_key = p_rule_key
