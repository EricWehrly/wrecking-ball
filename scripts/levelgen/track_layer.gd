class_name TrackLayer
extends RefCounted
## A run of segments sharing one cross-section profile and one scale. Layers stack in a TrackSpec; each later layer
## is built larger so a growing ball still fits it (Katamari-style).

const ROAD := &"road"
const CHANNEL := &"channel"
const HALFPIPE := &"halfpipe"
const RAILS := &"rails"

var index: int = 0
## World metres per ball diameter for this layer. Assigned by TrackSpec.add_layer when left at zero.
var scale: float = 0.0
var profile_kind: StringName = ROAD
var profile_params: Dictionary = {}
var segments: Array[TrackSegmentSpec] = []
var origin: Vector3 = Vector3.ZERO
## Heading at the start of the path; 0 faces -Z, positive turns toward +X.
var yaw_deg: float = 0.0


func add_segment(segment: TrackSegmentSpec) -> TrackLayer:
	segments.append(segment)
	return self


func to_dict() -> Dictionary:
	var segment_dicts: Array[Dictionary] = []
	for segment in segments:
		segment_dicts.append(segment.to_dict())
	var rounded_profile := {}
	for key in profile_params:
		rounded_profile[str(key)] = snappedf(float(profile_params[key]), 0.000001)
	return {
		"index": index,
		"scale": snappedf(scale, 0.000001),
		"profile": str(profile_kind),
		"profile_params": rounded_profile,
		"origin": [snappedf(origin.x, 0.0001), snappedf(origin.y, 0.0001), snappedf(origin.z, 0.0001)],
		"yaw_deg": snappedf(yaw_deg, 0.0001),
		"segments": segment_dicts,
	}
