class_name DuelLog
extends RefCounted
## What happened in a duel, from the EventBus and a per-tick sample: blows landed (and from how far),
## blocks, wounds, nets, who went in the water and whether they'd just been hit, the gap between
## the rafts, how often each fighter faced the other, and how low each stood on its raft.

const STRUCK_BEFORE_OUT_SECONDS := 3.0

var fighters: Array[RaftEnemy] = []
## Kept after the fighters are gone (`stop`): archetype ids and strikes thrown.
var ids: Array[StringName] = [&"", &""]
var thrown: Array[int] = [0, 0]
## Times each fighter boarded the other's ball.
var boardings: Array[int] = [0, 0]
## Ticks each fighter spent rolling its own ball under a boarder, and strikes it threw while boarded.
var repel_ticks: Array[int] = [0, 0]
var strikes_while_boarded: Array[int] = [0, 0]
var landed: Array[int] = [0, 0]
var blocked: Array[int] = [0, 0]
var wounds: Array[int] = [0, 0]
var nets: Array[int] = [0, 0]
var first_blow: Array[float] = [-1.0, -1.0]
## Distance from attacker to target for every blow that landed.
var blow_distances: Array[float] = []
var out_at: Array[float] = [-1.0, -1.0]
var hit_before_out: Array[bool] = [false, false]
var gaps: Array[float] = []
var facing_ticks: Array[int] = [0, 0]
var standing_ticks: Array[int] = [0, 0]
var lowest_up: Array[float] = [INF, INF]
## Reach of the attacker for each entry in `blow_distances`.
var blow_reaches: Array[float] = []
## Ticks its feet were free to jog with the gap wider than it wants, and how many of those it
## rolled in; ticks crowded (under 80% of what it wants), and how many of those it rolled away.
var far_ticks: Array[int] = [0, 0]
var closing_ticks: Array[int] = [0, 0]
var crowded_ticks: Array[int] = [0, 0]
var backing_ticks: Array[int] = [0, 0]
## Pacing: how far each raft travelled, and how much of that was sideways round the other (both
## home); wind-ups aimed at the other fighter (feints aside), and how many went into an opening
## (`EnemyTactics.opening`); rider-shoving bumps between rafts; shakes felt on either raft.
var travel: Array[float] = [0.0, 0.0]
var circling_travel: Array[float] = [0.0, 0.0]
var windups_at_fighter: Array[int] = [0, 0]
var windups_into_opening: Array[int] = [0, 0]
var bumps := 0
## Wind-ups at the other fighter by the opening they went into (`EnemyTactics.Opening` keys).
var opening_kinds := {}
var shakes := 0

var _now := 0.0
var _last_struck: Array[float] = [-INF, -INF]
## Whether each fighter has touched down since it was last hit (a blow that sends it flying still
## counts when it comes down in the water much later).
var _down_since_struck: Array[bool] = [true, true]
var _last_centers: Array[Vector3] = []
var _was_winding_up: Array[bool] = [false, false]
var _rafts: Array[RaftFrame] = []


func _init(p_fighters: Array[RaftEnemy]) -> void:
	fighters = p_fighters
	EventBus.subscribe(FighterStruck, _on_struck)
	EventBus.subscribe(StrikeDeflected, _on_deflected)
	EventBus.subscribe(WoundTaken, _on_wound)
	EventBus.subscribe(NetTangled, _on_net)
	EventBus.subscribe(EnemyOut, _on_out)
	EventBus.subscribe(RaftShaken, _on_shaken)
	EventBus.subscribe(RaftLanded, _on_landed)
	EventBus.subscribe(RaftBumped, _on_bumped)


## Unsubscribes and keeps what's needed once the fighters are freed.
func stop() -> void:
	for side in 2:
		if is_instance_valid(fighters[side]):
			ids[side] = fighters[side].archetype.id
			thrown[side] = fighters[side].strikes_thrown
	EventBus.unsubscribe(FighterStruck, _on_struck)
	EventBus.unsubscribe(StrikeDeflected, _on_deflected)
	EventBus.unsubscribe(WoundTaken, _on_wound)
	EventBus.unsubscribe(NetTangled, _on_net)
	EventBus.unsubscribe(EnemyOut, _on_out)
	EventBus.unsubscribe(RaftShaken, _on_shaken)
	EventBus.unsubscribe(RaftLanded, _on_landed)
	EventBus.unsubscribe(RaftBumped, _on_bumped)


func any_out() -> bool:
	return out_at[0] >= 0.0 or out_at[1] >= 0.0


## Seconds the fighter was in the bout (until it went in, or the whole duel).
func time_in(side: int) -> float:
	return out_at[side] if out_at[side] >= 0.0 else _now


func facing_share(side: int) -> float:
	return float(facing_ticks[side]) / maxf(float(standing_ticks[side]), 1.0)


func closing_share(side: int) -> float:
	return float(closing_ticks[side]) / maxf(float(far_ticks[side]), 1.0)


func backing_share(side: int) -> float:
	return float(backing_ticks[side]) / maxf(float(crowded_ticks[side]), 1.0)


## Share of the rafts' travel that went sideways round each other rather than toward or away.
func circling_share() -> float:
	return (circling_travel[0] + circling_travel[1]) / maxf(travel[0] + travel[1], 1e-3)


## Seconds in the bout per strike thrown, both fighters together.
func seconds_per_strike() -> float:
	return (time_in(0) + time_in(1)) / maxf(float(strikes(0) + strikes(1)), 1.0)


func strikes(side: int) -> int:
	return fighters[side].strikes_thrown if is_instance_valid(fighters[side]) else thrown[side]


## Share of wind-ups at the other fighter that started into an opening.
func opening_share() -> float:
	return float(windups_into_opening[0] + windups_into_opening[1]) / maxf(float(windups_at_fighter[0] + windups_at_fighter[1]), 1.0)


func bumps_per_minute() -> float:
	return float(bumps) * 60.0 / maxf(_now, 1e-3)


func shakes_per_minute() -> float:
	return float(shakes) * 60.0 / maxf(_now, 1e-3)


## Seconds until the first fighter went in the water (the whole duel when nobody did).
func bout_seconds() -> float:
	var first := _now
	for side in 2:
		if out_at[side] >= 0.0:
			first = minf(first, out_at[side])
	return first


func median_gap() -> float:
	if gaps.is_empty():
		return INF
	var sorted := gaps.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func sample(now: float, rafts: Array[RaftFrame]) -> void:
	_now = now
	var offset := rafts[1].center() - rafts[0].center()
	offset.y = 0.0
	var gap := offset.length() - rafts[0].radius - rafts[1].radius
	gaps.append(gap)
	_rafts = rafts
	_sample_pacing(rafts)
	for side in 2:
		var steerer := fighters[side]
		if is_instance_valid(steerer) and not steerer.is_out() and not steerer.airborne and steerer.raft == steerer.home_raft and _both_home() and steerer.up().y >= steerer.footing_up() and steerer.feet_free_to_jog(gap):
			var wanted := steerer.tactics.wanted_gap()
			if gap > wanted + 0.2:
				far_ticks[side] += 1
				closing_ticks[side] += 1 if steerer.paddling > 0 else 0
			elif gap < wanted * 0.8 - 0.1:
				crowded_ticks[side] += 1
				backing_ticks[side] += 1 if steerer.paddling < 0 else 0
	for side in 2:
		var defender := fighters[side]
		if is_instance_valid(defender) and not defender.is_out() and defender.defending_roll:
			repel_ticks[side] += 1
	for side in 2:
		var fighter := fighters[side]
		if not is_instance_valid(fighter) or fighter.is_out() or fighter.airborne:
			continue
		var other := fighters[1 - side]
		if not is_instance_valid(other):
			continue
		standing_ticks[side] += 1
		lowest_up[side] = minf(lowest_up[side], fighter.up().y)
		var toward := RaftFrame.tangent(other.global_position - fighter.global_position, fighter.up())
		if fighter.facing().dot(toward) > 0.7:
			facing_ticks[side] += 1


func summary() -> String:
	var lines: Array[String] = []
	for side in 2:
		var fighter := fighters[side]
		lines.append("DUEL %s: threw %d, landed %d (first at %.1f s), blocked %d, wounds taken %d, nets cast %d, faced the other %.0f%%, lowest up.y %.2f, out %s" % [
			fighter.name, fighter.strikes_thrown, landed[side], first_blow[side], blocked[side], wounds[side], nets[side],
			facing_share(side) * 100.0, lowest_up[side],
			("at %.1f s (%s)" % [out_at[side], "after a blow" if hit_before_out[side] else "UNPROVOKED"]) if out_at[side] >= 0.0 else "no"])
	lines.append("DUEL median gap %.2f m over %.1f s" % [median_gap(), _now])
	lines.append("DUEL pacing: circling %.0f%% of travel, %.2f s per strike, %.0f%% into openings, %.1f bumps/min, %.1f shakes/min, bout %.1f s" % [
		circling_share() * 100.0, seconds_per_strike(), opening_share() * 100.0, bumps_per_minute(), shakes_per_minute(), bout_seconds()])
	return "\n".join(lines)


func _sample_pacing(rafts: Array[RaftFrame]) -> void:
	var centers: Array[Vector3] = [rafts[0].center(), rafts[1].center()]
	if _last_centers.size() == 2 and _both_home():
		for side in 2:
			var moved := centers[side] - _last_centers[side]
			moved.y = 0.0
			var along := centers[1 - side] - centers[side]
			along.y = 0.0
			if along.length_squared() < 1e-6 or moved.length() > 0.5:
				continue
			var toward := moved.dot(along.normalized())
			travel[side] += moved.length()
			circling_travel[side] += sqrt(maxf(moved.length_squared() - toward * toward, 0.0))
	_last_centers = centers
	for side in 2:
		var fighter := fighters[side]
		if not is_instance_valid(fighter) or fighter.is_out():
			_was_winding_up[side] = false
			continue
		var winding_up := fighter.state == RaftEnemy.State.WINDUP and not fighter.hacking_raft and not (fighter.tactics != null and fighter.tactics.feinting)
		if winding_up and not _was_winding_up[side]:
			windups_at_fighter[side] += 1
			var kind := EnemyTactics.opening(fighter, fighter.target)
			opening_kinds[kind] = int(opening_kinds.get(kind, 0)) + 1
			if kind != EnemyTactics.Opening.NONE:
				windups_into_opening[side] += 1
		_was_winding_up[side] = winding_up


## Both fighters on their own ball (rolling toward or away only means something then).
func _both_home() -> bool:
	for fighter in fighters:
		if not is_instance_valid(fighter) or fighter.is_out() or fighter.raft != fighter.home_raft:
			return false
	return true


func _side_of(walker: Object) -> int:
	for side in 2:
		if fighters[side] == walker:
			return side
	return -1


func _on_struck(event: FighterStruck) -> void:
	var side := _side_of(event.attacker)
	var target_side := _side_of(event.target)
	if side < 0 or target_side < 0:
		return
	landed[side] += 1
	if fighters[side].raft == fighters[side].home_raft and fighters[target_side].raft == fighters[side].home_raft:
		strikes_while_boarded[side] += 1
	if first_blow[side] < 0.0:
		first_blow[side] = _now
	blow_distances.append(event.attacker.global_position.distance_to(event.target.global_position))
	blow_reaches.append(fighters[side].archetype.reach)
	_last_struck[target_side] = _now
	_down_since_struck[target_side] = false


func _on_deflected(event: StrikeDeflected) -> void:
	var side := _side_of(event.target)
	if side >= 0 and event.defence == StrikeGuard.Defence.BLOCK:
		blocked[side] += 1


func _on_wound(event: WoundTaken) -> void:
	var side := _side_of(event.walker)
	if side >= 0:
		wounds[side] += 1


func _on_net(event: NetTangled) -> void:
	var side := _side_of(event.target)
	if side >= 0:
		nets[1 - side] += 1
		_last_struck[side] = _now


func _on_landed(event: RaftLanded) -> void:
	var side := _side_of(event.walker)
	if side >= 0:
		_down_since_struck[side] = true
	if side >= 0 and event.boarded and is_instance_valid(fighters[1 - side]) and event.raft == fighters[1 - side].home_raft:
		boardings[side] += 1


## A blow on a fighter's raft counts as being hit (the shake can throw him in).
func _on_shaken(event: RaftShaken) -> void:
	if event.raft in _rafts:
		shakes += 1
	for side in 2:
		if is_instance_valid(fighters[side]) and fighters[side].raft == event.raft:
			_last_struck[side] = _now


func _on_bumped(event: RaftBumped) -> void:
	if event.closing_speed >= RaftFrame.BUMP_SHOVE_FROM and event.a in _rafts and event.b in _rafts:
		bumps += 1


func _on_out(event: EnemyOut) -> void:
	var side := _side_of(event.enemy)
	if side < 0 or out_at[side] >= 0.0:
		return
	out_at[side] = _now
	hit_before_out[side] = _now - _last_struck[side] <= STRUCK_BEFORE_OUT_SECONDS or not _down_since_struck[side]
