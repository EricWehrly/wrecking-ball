class_name EnemyDef
extends Resource
## One greybox enemy type. CHASER walks up and hits the ball; SHOOTER keeps its distance and lobs arcing shots.

enum Kind { CHASER, SHOOTER }

@export var display_name: String = "Chaser"
@export var kind: Kind = Kind.CHASER
@export var max_health: float = 20.0
@export var move_speed: float = 3.5
@export var hit_radius: float = 0.45
@export var color: Color = Color(0.85, 0.25, 0.2)
## Capsule body as multiples of `hit_radius`: its radius and its full height. Its feet rest on the lowest point of the hit
## sphere; the hit sphere itself is what combat tests.
@export var body_radius_scale: float = 0.85
@export var body_height_scale: float = 2.2
## Ranking input for the controller's target choice; higher is shot first.
@export var threat: float = 1.0
## CHASER: reach beyond the ball's surface. SHOOTER: farthest distance it will fire from.
@export var attack_range: float = 0.6
@export var attack_interval: float = 1.0
@export var attack_damage: float = 8.0
## SHOOTER only: where it tries to stand, and the speed and arc of its shots.
@export var preferred_range: float = 11.0
@export var projectile_speed: float = 12.0
@export var arc_gravity: float = 9.8
@export var drop_rule: DropRule
