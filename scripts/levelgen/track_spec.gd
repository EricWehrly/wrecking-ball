class_name TrackSpec
extends RefCounted
## Pure data describing a whole track: ordered layers plus the scale rules. Building meshes from it is
## TrackAssembly's job; generating one from a seed is TrackGenerator's.

const DEFAULT_LAYER_GROWTH := 1.2

var rng_seed: int = 0
## Diameter of the ball the track is built for, relative to the 1 m ball. Layer 0 is built at this scale.
var ball_scale: float = 1.0
var layer_growth: float = DEFAULT_LAYER_GROWTH
var layers: Array[TrackLayer] = []


func scale_for_layer(layer_index: int) -> float:
	return ball_scale * pow(layer_growth, layer_index)


func add_layer(layer: TrackLayer) -> TrackLayer:
	layer.index = layers.size()
	if layer.scale <= 0.0:
		layer.scale = scale_for_layer(layer.index)
	layers.append(layer)
	return layer


func to_dict() -> Dictionary:
	var layer_dicts: Array[Dictionary] = []
	for layer in layers:
		layer_dicts.append(layer.to_dict())
	return {
		"seed": rng_seed,
		"ball_scale": snappedf(ball_scale, 0.000001),
		"layer_growth": snappedf(layer_growth, 0.000001),
		"layers": layer_dicts,
	}


func canonical_json() -> String:
	return JSON.stringify(to_dict(), "", true)


func spec_hash() -> int:
	return canonical_json().hash()
