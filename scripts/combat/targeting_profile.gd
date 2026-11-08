class_name TargetingProfile
extends Resource
## How the controller ranks enemies. Pure weights; the controller supplies the three normalised inputs.

@export var nearest_weight: float = 1.0
@export var threat_weight: float = 0.6
## Preference for enemies ahead of the ball's travel direction.
@export var facing_weight: float = 0.3
## How many targets one pass keeps. This also bounds the line-of-sight queries per tick.
@export_range(1, 16) var max_targets: int = 4


## `closeness` is 1 at the ball and 0 at the edge of gun range; `facing` is 0 to 1.
func score(closeness: float, threat: float, facing: float) -> float:
	return nearest_weight * closeness + threat_weight * threat + facing_weight * facing
