class_name TrackSegmentSpec
extends RefCounted
## One composable piece of a track centerline. All lengths in `params` are in ball diameters
## (multiplied by the layer scale when the path is built); angles are degrees.
##
## line/ramp: length, descent_deg
## arc:       radius, angle_deg (+ turns right), descent_deg, bank_deg
## helix:     radius, radius_end, turns (+ turns right), descent_deg, bank_deg
## sine:      length, amplitude, periods, descent_deg, bank_deg
## hill:      length, height (negative digs a dip), descent_deg
## stairs:    steps, tread, riser
## bowl:      radius, depth, lip   (terminal: the path ends at the bowl's lip)

const LINE := &"line"
const RAMP := &"ramp"
const ARC := &"arc"
const HELIX := &"helix"
const SINE := &"sine"
const HILL := &"hill"
const STAIRS := &"stairs"
const BOWL := &"bowl"

var kind: StringName = LINE
var params: Dictionary = {}


static func make(segment_kind: StringName, segment_params: Dictionary) -> TrackSegmentSpec:
	var segment := TrackSegmentSpec.new()
	segment.kind = segment_kind
	segment.params = segment_params
	return segment


static func line(length: float, descent_deg: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.LINE, {"length": length, "descent_deg": descent_deg})


static func arc(radius: float, angle_deg: float, descent_deg: float, bank_deg: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.ARC, {
		"radius": radius, "angle_deg": angle_deg, "descent_deg": descent_deg, "bank_deg": bank_deg})


static func helix(radius: float, radius_end: float, turns: float, descent_deg: float, bank_deg: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.HELIX, {
		"radius": radius, "radius_end": radius_end, "turns": turns, "descent_deg": descent_deg, "bank_deg": bank_deg})


static func sine(length: float, amplitude: float, periods: float, descent_deg: float, bank_deg: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.SINE, {
		"length": length, "amplitude": amplitude, "periods": periods, "descent_deg": descent_deg, "bank_deg": bank_deg})


static func hill(length: float, height: float, descent_deg: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.HILL, {"length": length, "height": height, "descent_deg": descent_deg})


static func stairs(steps: int, tread: float, riser: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.STAIRS, {"steps": steps, "tread": tread, "riser": riser})


static func bowl(radius: float, depth: float, lip: float) -> TrackSegmentSpec:
	return TrackSegmentSpec.make(TrackSegmentSpec.BOWL, {"radius": radius, "depth": depth, "lip": lip})


func get_float(key: StringName, default_value: float = 0.0) -> float:
	return float(params.get(key, default_value))


func to_dict() -> Dictionary:
	var rounded := {}
	for key in params:
		rounded[str(key)] = snappedf(float(params[key]), 0.000001)
	return {"kind": str(kind), "params": rounded}
