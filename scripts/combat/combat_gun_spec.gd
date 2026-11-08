class_name CombatGunSpec
extends GunSpec
## A gun's combat numbers. The guns themselves never read these: the `CombatController` does, once per beat tick.

enum ShotKind { HITSCAN, PROJECTILE }

@export var gun_type: StringName = &"pistol"
@export var damage: float = 4.0
@export var max_range: float = 14.0
@export var cadence: BeatClock.Cadence = BeatClock.Cadence.QUARTER
@export var shot_kind: ShotKind = ShotKind.HITSCAN
## Metres per second; only used by PROJECTILE guns.
@export var projectile_speed: float = 24.0
## How far a target may sit off the socket's outward normal and still be assigned to this gun.
@export_range(5.0, 90.0) var cone_degrees: float = 60.0
## Hit points of this gun's bond to the ball; weakened by enemy hits, the gun breaks away at zero.
@export var bond_strength: float = 30.0
@export var tracer_color: Color = Color(1.0, 0.9, 0.4)


func cone_cos() -> float:
	return cos(deg_to_rad(cone_degrees))
