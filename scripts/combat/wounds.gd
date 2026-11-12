class_name Wounds
extends RefCounted
## Where a fighter has been hurt, instead of health. A hit lands on a zone at a tier (light,
## medium, heavy, from how hard it landed). Each zone carries a load from 0 to 1: a fresh part that
## wears off and a lasting part that stays until `heal_all` (the start-fresh gate). Effects ease in
## with the load: light hits barely register, heavy ones really hurt.
##
## Effects (read by the walker, the rig and the guard): legs slow walking and spoil balance; the
## torso slows everything and slows recovery; the chain arm slows and shortens the hand and the
## spin; the off arm shrinks the parry window; the head is a long flinch.

enum Zone { HEAD, TORSO, CHAIN_ARM, OFF_ARM, LEFT_LEG, RIGHT_LEG }
enum Tier { LIGHT, MEDIUM, HEAVY }

## Blow size (velocity change after the fighter's mass, m/s) at which a hit is medium, then heavy.
const MEDIUM_FROM := 4.0
const HEAVY_FROM := 8.0
## Per tier: load added, the share of it that lasts, and seconds for the rest to wear off.
const TIER_LOAD: Array[float] = [0.05, 0.2, 0.45]
const TIER_LASTING: Array[float] = [0.0, 0.15, 0.6]
const TIER_WEAR_SECONDS: Array[float] = [3.0, 8.0, 12.0]
## Body heights (fraction of body height) that split head, torso and legs.
const HEAD_FROM := 0.86
const LEGS_BELOW := 0.5
## Sideways offset (fraction of body radius) past which a torso-height hit is an arm.
const ARM_SIDE := 0.6

var _fresh: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _lasting: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _wear_rate: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


static func tier_for(blow: float) -> Tier:
	if blow >= HEAVY_FROM:
		return Tier.HEAVY
	if blow >= MEDIUM_FROM:
		return Tier.MEDIUM
	return Tier.LIGHT


## `height` is the hit's height over the feet as a share of body height; `side` is its sideways
## offset as a share of body radius (positive = the fighter's right, the chain arm's side).
static func zone_for(height: float, side: float) -> Zone:
	if height >= HEAD_FROM:
		return Zone.HEAD
	if height < LEGS_BELOW:
		return Zone.RIGHT_LEG if side >= 0.0 else Zone.LEFT_LEG
	if absf(side) >= ARM_SIDE:
		return Zone.CHAIN_ARM if side > 0.0 else Zone.OFF_ARM
	return Zone.TORSO


func add(zone: Zone, tier: Tier) -> void:
	var amount := TIER_LOAD[tier]
	var lasting := amount * TIER_LASTING[tier]
	_lasting[zone] = minf(_lasting[zone] + lasting, 1.0)
	_fresh[zone] = minf(_fresh[zone] + amount - lasting, 1.0 - _lasting[zone])
	_wear_rate[zone] = maxf(_wear_rate[zone], _fresh[zone] / TIER_WEAR_SECONDS[tier])


func tick(delta: float) -> void:
	for zone in _fresh.size():
		_fresh[zone] = maxf(_fresh[zone] - _wear_rate[zone] * delta, 0.0)
		if _fresh[zone] == 0.0:
			_wear_rate[zone] = 0.0


func load_of(zone: Zone) -> float:
	return minf(_fresh[zone] + _lasting[zone], 1.0)


func lasting(zone: Zone) -> float:
	return _lasting[zone]


func heal_all() -> void:
	for zone in _fresh.size():
		_fresh[zone] = 0.0
		_lasting[zone] = 0.0
		_wear_rate[zone] = 0.0


func is_unhurt() -> bool:
	for zone in _fresh.size():
		if load_of(zone) > 0.0:
			return false
	return true


func _legs() -> float:
	return maxf(load_of(Zone.LEFT_LEG), load_of(Zone.RIGHT_LEG))


## Walking speed multiplier.
func walk_factor() -> float:
	return clampf((1.0 - load_of(Zone.TORSO) * 0.5) * (1.0 - _legs() * 0.7), 0.2, 1.0)


## Multiplier on every shove taken: bad legs and a hurt core lose balance.
func balance_factor() -> float:
	return 1.0 + _legs() * 0.8 + load_of(Zone.TORSO) * 0.3


## Multiplier on how fast a stagger settles.
func recovery_factor() -> float:
	return clampf(1.0 - load_of(Zone.TORSO) * 0.5, 0.3, 1.0)


func heels_hold() -> bool:
	return _legs() < 0.4


## Chain hand speed and reach multiplier, and spin spool-up multiplier.
func chain_arm_factor() -> float:
	return clampf(1.0 - load_of(Zone.CHAIN_ARM) * 0.6, 0.3, 1.0)


## Degrees the launch aim can wander.
func aim_wander_degrees() -> float:
	return load_of(Zone.CHAIN_ARM) * 25.0


func parry_factor() -> float:
	return clampf(1.0 - load_of(Zone.OFF_ARM) * 0.7, 0.2, 1.0)
