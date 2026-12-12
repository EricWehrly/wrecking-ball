class_name EnemyArchetype
extends Resource
## What makes one kind of enemy fight differently: body, weapon, timing, reach and appetite for
## pressing in. The five are built in `EnemyArchetypes`. Enemies fight from their own raft.

enum Weapon { SWORD_AND_SHIELD, SPEAR, HAND_AXES, NET_AND_TRIDENT, GREAT_AXE, SCISSOR, LASSO, BASH_SHIELD, JAVELINS, POLE_HOOK, CAESTUS }

@export var id: StringName
@export var display_name := ""
@export var model_path := ""
@export var weapon := Weapon.SWORD_AND_SHIELD
## Kilograms over the hero's (1 = as heavy as her); divides every shove it takes.
@export var mass := 1.0
@export var walk_speed := 3.0
## Distance from the body at which a strike lands (m).
@export var reach := 1.4
@export var windup_seconds := 0.5
@export var recover_seconds := 0.7
## Velocity change a landed strike gives the target before the target's mass (m/s).
@export var shove := 5.0
## Share of a strike's shove that goes outward (lifts the target).
@export var shove_lift := 0.2
## Weapon mass for raft damage (kg-ish; `WeaponHitRaft.impulse` is strike speed times this).
@export var weapon_mass := 3.0
## How it works its raft: the shell-to-shell gap it closes to (m), and how fast its footwork rolls the raft (m/s).
@export var engage_gap := 0.4
@export var raft_speed := 1.6
## Rolling aptitude (0 to 1): its balance on a turning ball and the drive of its footwork.
@export var aptitude := 0.7
## How low on its raft it stands to fight (the vertical part of the radial up there): closers stand
## low, near the gap, so short weapons reach; keepers stand high. It climbs back below this minus 0.2.
@export var hold_up := 0.6
## A blow smaller than this (velocity change after mass, m/s) doesn't break its wind-up.
@export var poise := 2.0
## Frontal arc a shield covers (degrees, 0 = no shield) and the share of a blocked hit that still shoves.
@export var block_arc_degrees := 0.0
@export var block_share := 0.3
## Chance (0 to 1) it sees the wrecking ball coming and dodges it. Low for basic fighters: technique beats them.
@export var defence_skill := 0.15
## Chance (0 to 1) a strike that's in reach actually lands; the rest whiff.
@export var accuracy := 0.85
## Boards an opponent's ball when out-reached and he's open, from within `leap_range` (m) of it.
@export var boards := false
@export var leap_range := 2.5
## A thrusting weapon: clumsy inside its guard (close in, it lands only a fraction of its force).
@export var weak_inside_guard := false
## A thrown net: range (0 = none), seconds of tangle, walk factor while tangled, seconds between casts.
@export var net_range := 0.0
@export var net_seconds := 2.0
@export var net_slow := 0.4
@export var net_cooldown := 5.0
@export var raft_density := 0.6
## Catches the hero's chain in its off-hand blade (the scissor): chance per frontal hit (0 = never),
## the arc it covers, and how long it holds the chain.
@export var catch_skill := 0.0
@export var catch_arc_degrees := 120.0
@export var catch_seconds := 1.6
## A thrown lasso: range (0 = none), seconds it holds, seconds between throws, and each haul's pull (m/s).
@export var lasso_range := 0.0
@export var lasso_seconds := 3.0
@export var lasso_cooldown := 6.0
@export var lasso_haul := 2.2
## False: its blows only shove (the shield-basher), they never wound.
@export var wounds := true
## Speed (m/s) it lunges at its opponent as a blow lands (0 = none).
@export var bash_lunge := 0.0
## Braced, the share of a shove from in front that it takes (1 = all of it).
@export var frontal_brace := 1.0
## Thrown javelins: range (0 = none) and seconds between throws.
@export var javelin_range := 0.0
@export var javelin_cooldown := 2.5
## A pole-hook: how far past its ball's edge it can set the hook (0 = none), seconds it holds, and
## seconds between hooks.
@export var hook_reach := 0.0
@export var hook_seconds := 3.0
@export var hook_cooldown := 5.0
## Grabs and throws (the boxer): range to grab someone on the same ball (0 = never), seconds between.
@export var grab_range := 0.0
@export var grab_cooldown := 4.0

## Pacing (`EnemyTactics`): seconds it waits in reach for an opening before pressing anyway, the
## chance a blow pressed without an opening starts as a feint, seconds it backs off and squares up
## after an exchange, and the share of its raft speed it circles at.
@export var patience := 1.2
@export var feint_chance := 0.25
@export var reset_seconds := 0.9
@export var circling := 0.45

## A raft's radius is 0.85 of its rider's reach: room to circle and to take a blow without going
## straight in, yet small enough that a boarder can still shove a long-reach rider off his ball.
const RAFT_RADIUS_OF_REACH := 0.85

## Reach comes in three bands, with a range inside each: SHORT 1.5-1.9 m (hand axes), MEDIUM
## 2.1-2.7 m (sword, great axe, trident), LONG 3.0 m and up (the spear; only the hero's ball and
## chain and a thrown net go further). A fighter one band short of his opponent gets punished but
## can still win.
enum ReachBand { SHORT, MEDIUM, LONG }
const MEDIUM_FROM := 2.0
const LONG_FROM := 2.9


func raft_radius() -> float:
	return reach * RAFT_RADIUS_OF_REACH


func reach_band() -> ReachBand:
	if reach >= LONG_FROM:
		return ReachBand.LONG
	if reach >= MEDIUM_FROM:
		return ReachBand.MEDIUM
	return ReachBand.SHORT
## Capsule the ball tests against: radius and height above the feet (m).
@export var body_radius := 0.35
@export var body_height := 1.75
## Body scale over the model's own (the larger practice fighters).
@export var size := 1.0

## Larger variants grow by this much (`enlarged`).
const LARGE_SIZE := 1.3


## A bigger copy: body and reach (so its ball) scale with `factor`, mass with its square, the blow
## with it; it walks and rolls a little slower.
func enlarged(factor: float = LARGE_SIZE) -> EnemyArchetype:
	var big := duplicate() as EnemyArchetype
	big.id = StringName("%s_large" % id)
	big.display_name = "Large %s" % display_name.to_lower()
	big.size = size * factor
	big.body_radius = body_radius * factor
	big.body_height = body_height * factor
	big.reach = reach * factor
	big.mass = mass * factor * factor
	big.shove = shove * factor
	big.weapon_mass = weapon_mass * factor
	big.walk_speed = walk_speed / sqrt(factor)
	big.raft_speed = raft_speed / sqrt(factor)
	return big
