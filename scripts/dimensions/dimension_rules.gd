class_name DimensionRules
extends Resource
## Tunables for DimensionState. Defaults are greybox guesses; every number here is a design TBD.

enum LossPolicy {
	MOST_RECENT,
	RANDOM,
}

@export var loss_policy: LossPolicy = LossPolicy.MOST_RECENT
## Distance-seconds of exposure that would fully erode a dimension if there were no acceleration.
## One second spent one plane below a dimension counts as one distance-second.
@export var erosion_full_seconds: float = 120.0
## 0 = linear in exposure. Higher values make long stays (and large gaps) erode disproportionately faster.
@export var erosion_acceleration: float = 0.5
## Distance-seconds of exposure shed per second spent at or above the dimension.
@export var erosion_recovery_rate: float = 2.0
@export_range(0.0, 1.0) var warning_threshold: float = 0.6
## Erosion must fall this far below the threshold before the warning can fire again.
@export_range(0.0, 1.0) var warning_rearm_margin: float = 0.1
@export var cycle_requires_condition: bool = false
