class_name RagdollPool
extends RefCounted
## Parked rigs ready for the next death. With `enabled = false` it builds a rig for every acquire and frees it on
## release, which is what the spike compares pooling against.

var spec: RagdollSpec
var config: RagdollConfig
var enabled: bool = true
var max_parked: int = 256
var builds: int = 0
var reuses: int = 0

var _parked: Array[RagdollRig] = []


func _init(p_spec: RagdollSpec, p_config: RagdollConfig) -> void:
	spec = p_spec
	config = p_config


func parked_count() -> int:
	return _parked.size()


func prewarm(count: int) -> void:
	while _parked.size() < count:
		_parked.append(_build())


func acquire() -> RagdollRig:
	if enabled and not _parked.is_empty():
		reuses += 1
		return _parked.pop_back()
	return _build()


func release(rig: RagdollRig) -> void:
	rig.release()
	if enabled and _parked.size() < max_parked:
		_parked.append(rig)
	else:
		rig.free()


func clear() -> void:
	for rig in _parked:
		rig.free()
	_parked.clear()


func _build() -> RagdollRig:
	builds += 1
	return RagdollRig.create(spec, config)
