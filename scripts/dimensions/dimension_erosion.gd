class_name DimensionErosion
extends RefCounted
## Per-dimension connection decay. State is one number per dimension (exposure, in
## distance-seconds), so the result depends only on total exposure and not on tick size.

var exposure: Dictionary = {}
var warned: Dictionary = {}

var _rules: DimensionRules


func _init(p_rules: DimensionRules) -> void:
	_rules = p_rules


## 0 = fully connected, 1 = lost.
static func curve(exposure_value: float, rules: DimensionRules) -> float:
	var normalized := exposure_value / rules.erosion_full_seconds
	return clampf(normalized * (1.0 + rules.erosion_acceleration * normalized), 0.0, 1.0)


func erosion_of(dimension_id: StringName) -> float:
	return curve(float(exposure.get(dimension_id, 0.0)), _rules)


func forget(dimension_id: StringName) -> void:
	exposure.erase(dimension_id)
	warned.erase(dimension_id)


func rename(old_id: StringName, new_id: StringName) -> void:
	if exposure.has(old_id):
		exposure[new_id] = exposure[old_id]
	if warned.has(old_id):
		warned[new_id] = true
	forget(old_id)


## Returns {"warnings": Array[StringName], "lost": Array[StringName]} in stack order.
func advance(delta: float, stack: Array[StringName], active_index: int) -> Dictionary:
	var warnings: Array[StringName] = []
	var lost: Array[StringName] = []
	for index in range(1, stack.size()):
		var dimension_id := stack[index]
		var current := float(exposure.get(dimension_id, 0.0))
		if index > active_index:
			current += float(index - active_index) * delta
		else:
			current = maxf(current - _rules.erosion_recovery_rate * delta, 0.0)
		exposure[dimension_id] = current
		var erosion := curve(current, _rules)
		if erosion >= 1.0:
			lost.append(dimension_id)
		elif erosion >= _rules.warning_threshold and not warned.has(dimension_id):
			warned[dimension_id] = true
			warnings.append(dimension_id)
		elif erosion < _rules.warning_threshold - _rules.warning_rearm_margin:
			warned.erase(dimension_id)
	return {"warnings": warnings, "lost": lost}


func to_dict() -> Dictionary:
	var exposure_data := {}
	for dimension_id: StringName in exposure:
		exposure_data[String(dimension_id)] = exposure[dimension_id]
	var warned_data: Array = []
	for dimension_id: StringName in warned:
		warned_data.append(String(dimension_id))
	warned_data.sort()
	return {"exposure": exposure_data, "warned": warned_data}


func load_dict(data: Dictionary) -> void:
	exposure.clear()
	warned.clear()
	var exposure_data: Dictionary = data.get("exposure", {})
	for dimension_name: String in exposure_data:
		exposure[StringName(dimension_name)] = float(exposure_data[dimension_name])
	for dimension_name: String in data.get("warned", []):
		warned[StringName(dimension_name)] = true
