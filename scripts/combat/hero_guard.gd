class_name HeroGuard
extends StrikeGuard
## The hero's defence:
## - **Whirl:** while the ball spins overhead at `WHIRL_SHARE` of full rate or more, a strike from
##   an attacker the ball is passing in front of (within `WHIRL_ARC_DEGREES` of the attacker, seen
##   from the hand) is knocked aside.
## - **Parry:** `parry()` opens a `PARRY_SECONDS` window (shrunk by an off-arm wound) in which a
##   strike is caught on the taut chain. Then a cooldown, so mashing doesn't work.

const WHIRL_SHARE := 0.6
const WHIRL_ARC_DEGREES := 70.0
const PARRY_SECONDS := 0.22
const PARRY_COOLDOWN := 0.45

var rig: WreckingRig
var wounds: Wounds

var _parry_left := 0.0
var _cooldown := 0.0


func _init(p_rig: WreckingRig, p_wounds: Wounds) -> void:
	rig = p_rig
	wounds = p_wounds


## False while cooling down.
func parry() -> bool:
	if _cooldown > 0.0:
		return false
	_parry_left = PARRY_SECONDS * (wounds.parry_factor() if wounds != null else 1.0)
	_cooldown = _parry_left + PARRY_COOLDOWN
	return true


func is_parrying() -> bool:
	return _parry_left > 0.0


func tick(delta: float) -> void:
	_parry_left = maxf(_parry_left - delta, 0.0)
	_cooldown = maxf(_cooldown - delta, 0.0)


func defend(attacker: RaftWalker) -> Defence:
	if is_parrying():
		return Defence.PARRY
	if whirl_covers(attacker.global_position):
		return Defence.WHIRL
	return Defence.NONE


func whirl_covers(attacker_position: Vector3) -> bool:
	if rig == null or not rig.sim.is_spinning():
		return false
	if absf(rig.sim.spin_rate) < rig.sim.spin_rate_max * WHIRL_SHARE:
		return false
	var hand := rig.hand_position()
	var up := rig.walker.up()
	var toward_ball := RaftFrame.tangent(rig.sim.ball_position - hand, up)
	var toward_attacker := RaftFrame.tangent(attacker_position - hand, up)
	if toward_ball == Vector3.ZERO or toward_attacker == Vector3.ZERO:
		return false
	return toward_ball.angle_to(toward_attacker) <= deg_to_rad(WHIRL_ARC_DEGREES)
