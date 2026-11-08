class_name RagdollBudgetConfig
extends Resource
## How many ragdolls may be live at once and what happens to the rest. `max_active` counts rigs whose limbs still
## simulate; a frozen rig no longer counts against it. 0 means unlimited.

enum Overflow { FREEZE_OLDEST, RELEASE_OLDEST }

@export var max_active: int = 40
@export var overflow: Overflow = Overflow.FREEZE_OLDEST
@export var freeze_mode: RagdollConfig.FreezeMode = RagdollConfig.FreezeMode.BAKE
## A rig whose limbs have all slept this long is frozen. 0 disables.
@export var freeze_after_asleep_seconds: float = 0.3
## A rig that has not gone to sleep after this long is frozen anyway (a jittering doll never sleeps). 0 disables.
@export var freeze_after_age_seconds: float = 4.0
## Frozen rigs beyond this many are released oldest first. 0 means unlimited.
@export var max_frozen: int = 120
@export var poll_every_ticks: int = 6
