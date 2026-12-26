class_name RaftEnemy
extends RaftWalker
## An arena fighter on its own raft: a `RaftWalker` (so it jumps, gets shoved, staggers and falls in
## the water by the hero's rules) driven by a small brain. No health: it is out of the bout when it
## touches the water (`EnemyOut`).
##
## HOLD/ADVANCE: enemies fight from their own raft. Walk to its edge nearest the hero and steer the
## raft at hers until the gap is `engage_gap` (a brute rams, a netter stands off and throws). If the
## hero boards its raft, walk straight at her.
## A weapon that comes down on a raft also shoves that raft along the blow.
## WINDUP → strike (a shove if she's in reach and in front; `WeaponHitRaft` if the blow comes down
## on a raft instead) → RECOVER. A shove taken during a wind-up interrupts it.
##
## Posed by IK only: the right hand follows a grip marker swung through guard/wind-up/strike
## poses per weapon, the left hand holds the shield, the off-hand axe or the haft.

const GROUP := &"raft_enemies"
const OUT_SINK_SPEED := 1.4
const OUT_SECONDS := 2.5
const STRIKE_HOLD_SECONDS := 0.15
const STRIKE_FRONT_DEGREES := 60.0
const STRIKE_SPEED := 9.0
## How long before a blow lands the attack button parries instead of spinning. Longer than the
## parry window, so pressing at the first sign of it is too early.
const STRIKE_IMMINENT_SECONDS := 0.35
## The wrecking ball is coming at it from `ball`: once per approach, a `defence_skill` chance to
## dodge away from it, never downhill toward the water. True when it dodged.
func react_to_ball(ball: Vector3) -> bool:
	if is_out() or airborne or _ball_reaction_cooldown > 0.0:
		return false
	_ball_reaction_cooldown = BALL_REACTION_COOLDOWN
	if _rng.randf() >= archetype.defence_skill:
		return false
	var away := RaftFrame.tangent(global_position - ball, up())
	if away.y < 0.0:
		away = RaftFrame.tangent(Vector3.UP, up())
	if not dodge(away):
		return false
	EventBus.emit(BallEvaded.new(self))
	return true


## Footing: the point it fights from is no lower on its raft than its archetype's `hold_up` (the
## vertical part of the radial up there); below `footing_up()` it climbs back toward the top.
const FOOTING_MARGIN := 0.15
## Never lets itself get lower than this (well above the waterline).
const LOWEST_FOOTING := 0.45
## Enemies dodge shorter than the hero (their rafts are small) and judge each incoming ball once.
const ENEMY_DODGE_SPEED := 4.0
const BALL_REACTION_COOLDOWN := 1.0
## Fighters dig in after a blow (slide speed lost per second): one clean hit staggers a man down
## his ball rather than sliding him off it; it takes a few, or a blow while he's rolling.
const ENEMY_STAGGER_FRICTION := 11.0
## How close to its held point it stands before it stops stepping (m); the roll keeps nudging it off.
const EDGE_TOLERANCE := 0.12
const NET_SPEED := 13.0
const LASSO_SPEED := 12.0
## A javelin reaches its mark in about this many seconds per metre (clamped).
const JAVELIN_SECONDS_PER_METRE := 0.07
## Share of javelins aimed at the opponent rather than his ball.
const JAVELIN_AT_FIGHTER := 0.3
## After catching the chain, the scissor can't catch it again for this long.
const CATCH_COOLDOWN := 2.5
## Inside this share of its reach a thrusting weapon only lands this share of its force.
const INSIDE_GUARD_SHARE := 0.35
const INSIDE_GUARD_FORCE := 0.3
## Boarding: seconds between tries, how far beside its man it aims to land (m), and how far off his
## facing it must be (dot product) to count as looking away.
const BOARD_COOLDOWN := 2.0
const BOARD_BESIDE := 0.9
const OPEN_FACING := 0.3
## It boards only from (near) its spot by the gap, not from across its own ball.
const BOARD_FROM_SPOT := 0.5
## Home advantage when its ball is boarded: seconds, and the share of its wind-up it needs.
const HOME_BOOST_SECONDS := 3.0
## Home advantage (see `RaftWalker.HOME_ADVANTAGE`): a quarter quicker to swing, a quarter surer.
## Rolling its ball under a boarder: this many times its usual raft speed.
const REPEL_ROLL_SPEED := 1.5
## With an armed ball: within this gap of its opponent's ball it brings its spikes round to face
## it, then rams once they're within `ARMED_AIM_ANGLE` (radians). Turning spin is capped (rad/s).
const ARMED_AIM_GAP := 2.0
const ARMED_AIM_ANGLE := 0.3
const ARMED_TURN_SPIN := 2.0
## Striking while jogging: a lighter blow, and the share of a blow that comes back on the striker
## when braced or not.
const JOGGING_STRIKE_SHARE := 0.6
const RECOIL_BRACED := 0.05
const RECOIL_UNBRACED := 0.2
## A gap this much wider than it wants (m), or under half of it, is worth jogging for at once;
## otherwise it walks to within `SPOT_BEFORE_JOGGING` of its spot first.
const URGENT_GAP_ERROR := 1.0
const SPOT_BEFORE_JOGGING := 0.4
## Its ring: within this much (m) past the gap it wants (or half this short of 80% of it) it
## holds and circles instead of closing or backing off.
const RING_SLACK := 0.15
## Closing in, it rolls at full speed until it's this far (m) past the gap it wants, then eases
## off toward this share of it, so the balls meet without a slam.
const EASE_IN_GAP := 1.5
const EASE_IN_SLOWEST := 0.3
## Closing in or backing off, it rolls its ball this much sideways too (round its opponent's).
const SPIRAL_SHARE := 0.5
## Share of a blocked strike that still shoves the shield-bearer.
const BLOCKED_SHOVE_SHARE := 0.3

enum State { HOLD, ADVANCE, WINDUP, RECOVER, OUT }

var archetype: EnemyArchetype
var target: RaftWalker
var state := State.HOLD
## Last tick's steering of its raft: 1 toward its opponent, -1 away, 0 neither.
var paddling := 0
## Wind-ups carried through to a strike (landed, blocked or missed).
var strikes_thrown := 0
## The current wind-up is aimed at the opponent's raft, not at him.
var hacking_raft := false
## This tick it rolled its own ball to throw off a boarder.
var defending_roll := false
## Where the current swing is aimed (world).
var aim_point_world := Vector3.ZERO
## When it strikes, circles and backs off (`EnemyTactics`).
var tactics: EnemyTactics

var _timer := 0.0
var _strike_hold := 0.0
var _net_cooldown := 0.0
var _lasso_cooldown := 0.0
var _javelin_cooldown := 0.0
var _hook_cooldown := 0.0
var _grab_cooldown := 0.0
var _hook: PoleHook
var _hold: GrappleHold
var _catch_cooldown := 0.0
var _chain_catch: ChainCatch
var _rope: LassoRope
var _ball_reaction_cooldown := 0.0
var _board_cooldown := 0.0
var _home_boost_left := 0.0
var _out_time := 0.0
var _rng := RandomNumberGenerator.new()
var _grip: Node3D
var _off_hand: Node3D
var _lean: Node3D
var _swing := EnemyPoses.Swing.OVERHEAD


## Call before adding to the tree.
func setup(p_archetype: EnemyArchetype, p_home_raft: RaftFrame, p_target: RaftWalker, seed_value: int) -> void:
	archetype = p_archetype
	home_raft = p_home_raft
	target = p_target
	_rng.seed = seed_value


func _ready() -> void:
	add_to_group(GROUP)
	bounces_from_water = false
	if archetype == null:
		archetype = EnemyArchetypes.thug()
	walk_speed = archetype.walk_speed
	balance = archetype.aptitude
	drive = archetype.aptitude
	dodge_speed = ENEMY_DODGE_SPEED
	stagger_friction = ENEMY_STAGGER_FRICTION
	_net_cooldown = archetype.net_cooldown * 0.5
	tactics = EnemyTactics.new(self, _rng)
	EventBus.subscribe(WaterTouched, _on_water_touched)
	EventBus.subscribe(RaftLanded, _on_raft_landed)
	if archetype.block_arc_degrees > 0.0:
		guard = ShieldGuard.new(self, archetype.block_arc_degrees)
	_build_body()


func _exit_tree() -> void:
	EventBus.unsubscribe(WaterTouched, _on_water_touched)
	EventBus.unsubscribe(RaftLanded, _on_raft_landed)


func is_out() -> bool:
	return state == State.OUT


func is_in_bout() -> bool:
	return not is_out()


func mass() -> float:
	return archetype.mass


func body_radius() -> float:
	return archetype.body_radius


func body_height() -> float:
	return archetype.body_height


## The capsule the wrecking ball tests: feet and head.
func body_segment() -> PackedVector3Array:
	return PackedVector3Array([global_position + up() * archetype.body_radius, global_position + up() * (archetype.body_height - archetype.body_radius)])


func footing_up() -> float:
	return maxf(archetype.hold_up - FOOTING_MARGIN, LOWEST_FOOTING)


func push(velocity_change: Vector3) -> void:
	if is_out():
		return
	if archetype.frontal_brace < 1.0 and is_braced() and velocity_change.dot(facing()) < 0.0:
		velocity_change *= archetype.frontal_brace
	super.push(velocity_change)
	if state == State.WINDUP and velocity_change.length() >= archetype.poise:
		state = State.RECOVER
		_timer = archetype.recover_seconds * 0.5


func _physics_process(delta: float) -> void:
	if state == State.OUT:
		_sink(delta)
		return
	think(delta)


## One brain tick (public so tests can step it without the scene's physics).
func think(delta: float) -> void:
	_net_cooldown = maxf(_net_cooldown - delta, 0.0)
	_lasso_cooldown = maxf(_lasso_cooldown - delta, 0.0)
	_javelin_cooldown = maxf(_javelin_cooldown - delta, 0.0)
	_hook_cooldown = maxf(_hook_cooldown - delta, 0.0)
	_grab_cooldown = maxf(_grab_cooldown - delta, 0.0)
	_catch_cooldown = maxf(_catch_cooldown - delta, 0.0)
	defending_roll = false
	_board_cooldown = maxf(_board_cooldown - delta, 0.0)
	_home_boost_left = maxf(_home_boost_left - delta, 0.0)
	_ball_reaction_cooldown = maxf(_ball_reaction_cooldown - delta, 0.0)
	_strike_hold = maxf(_strike_hold - delta, 0.0)
	tactics.tick(delta)
	if airborne:
		walk(Vector3.ZERO, delta)
		return
	if target == null or not is_instance_valid(target) or not target.is_in_bout():
		walk(Vector3.ZERO, delta)
		return
	_keep_apart()
	var holding_on := is_holding_chain() or is_hauling() or is_hooking() or is_grappling()
	if not holding_on:
		_steer_raft(delta)
	if up().y < footing_up():
		step_toward_facing(raft.center() + Vector3.UP * raft.radius, target.global_position, 1.0, delta)
		return
	if holding_on:
		walk(Vector3.ZERO, delta)
		face_toward(target.global_position, delta)
		return
	match state:
		State.HOLD, State.ADVANCE:
			_advance(delta)
		State.WINDUP:
			_track_aim()
			face_toward(aim_point_world, delta)
			_timer -= delta
			if tactics.feint_over(_timer, windup_seconds()):
				state = State.HOLD
				tactics.end_feint()
			elif _timer <= 0.0:
				_strike()
		State.RECOVER:
			face_toward(target.global_position, delta)
			_timer -= delta
			if _timer <= 0.0:
				state = State.ADVANCE
				tactics.start_reset()


func _advance(delta: float) -> void:
	var to_target := target.global_position - global_position
	if _repelling_boarder():
		_roll_out_from_under(delta)
		if to_target.length() > archetype.reach:
			face_toward(target.global_position, delta)
			return
	if _crowded_inside_guard(to_target.length()):
		state = State.ADVANCE
		var away := global_position - RaftFrame.tangent(to_target, up()) * 1.0
		step_toward_facing(away, target.global_position, 1.0, delta)
		return
	if _try_grab(to_target.length()) or _try_hook():
		return
	var in_reach := to_target.length() <= archetype.reach and not target.airborne
	if in_reach and _ready_to_commit(delta):
		_begin_windup(false, target.global_position + target.up() * target.body_height() * 0.55)
		face_toward(target.global_position, delta)
		return
	if in_reach and target.raft == raft:
		face_toward(target.global_position, delta)
		return
	if not in_reach and _try_boarding():
		return
	var hack_point := Vector3.INF if in_reach else _hackable_point()
	if hack_point != Vector3.INF and _ready_to_hack(delta):
		_begin_windup(true, hack_point)
		face_toward(hack_point, delta)
		return
	var same_raft := target.raft == raft and not target.airborne
	if not same_raft and _can_throw_net(to_target.length()):
		_throw_net()
	if not same_raft and _can_throw_lasso(to_target.length()):
		_throw_lasso()
	if not same_raft and _can_throw_javelin(to_target.length()):
		_throw_javelin()
	if same_raft:
		state = State.ADVANCE
		walk_toward(target.global_position, 1.0, delta)
		return
	var edge := held_edge()
	var off_by := global_position.distance_to(edge)
	if paddling != 0:
		face_toward(target.global_position, delta)
		return
	if off_by > EDGE_TOLERANCE:
		state = State.ADVANCE
		step_toward_facing(edge, target.global_position, clampf(off_by / 0.5, 0.3, 1.0), delta)
		return
	face_toward(target.global_position, delta)


## The point on its raft it fights from: toward its opponent, but no lower than `hold_up`.
func held_edge() -> Vector3:
	var toward := (target.global_position - raft.center()).normalized()
	var hold := archetype.hold_up
	if toward.y < hold:
		var flat := Vector3(toward.x, 0.0, toward.z)
		flat = flat.normalized() if flat.length_squared() > 1e-6 else Vector3.FORWARD
		toward = flat * sqrt(1.0 - hold * hold) + Vector3.UP * hold
	return raft.center() + toward * (raft.radius + height)


## Whether its feet are free to jog at this `gap` (shell to shell): when the gap is badly wrong,
## or once it's at its spot. Otherwise it's walking to the spot.
func feet_free_to_jog(gap: float) -> bool:
	var wanted := tactics.wanted_gap()
	var urgent := gap > wanted + URGENT_GAP_ERROR or gap < wanted * 0.5
	return urgent or global_position.distance_to(held_edge()) <= SPOT_BEFORE_JOGGING


## Rolls its own raft by footwork toward its opponent's until the gap between the shells is
## `engage_gap`, backs off when crowded, and brakes in between. Its feet do one thing at a time:
## when the gap is badly wrong it jogs where it stands (`paddling` set; `_advance` doesn't walk);
## otherwise it gets to its spot first and jogs from there. Climbing back up comes before both.
func _steer_raft(delta: float) -> void:
	paddling = 0
	if raft != home_raft or target.raft == null or target.raft == raft or up().y < footing_up():
		return
	var offset := target.raft.center() - raft.center()
	offset.y = 0.0
	var gap := offset.length() - raft.radius - target.raft.radius
	if raft.armed != null and gap < ARMED_AIM_GAP and _ram_with_spikes(offset, delta):
		return
	if not feet_free_to_jog(gap):
		return
	var wanted := tactics.wanted_gap()
	var sideways := tactics.circle_direction(offset)
	if gap > wanted + RING_SLACK:
		paddling = 1
		var easing := clampf((gap - wanted) / EASE_IN_GAP, EASE_IN_SLOWEST, 1.0)
		drive_raft(offset.normalized() + sideways * SPIRAL_SHARE, archetype.raft_speed * easing, delta)
	elif gap < wanted * 0.8 - RING_SLACK * 0.5:
		paddling = -1
		drive_raft(-offset.normalized() + sideways * SPIRAL_SHARE, archetype.raft_speed, delta)
	elif state != State.WINDUP and tactics.is_circling():
		drive_raft(sideways, tactics.circle_speed(), delta)


## Brings its ball's spikes round to face its opponent's ball, then rolls into it. False once the
## spikes have just struck that ball (it falls back to its usual footwork while they recover).
func _ram_with_spikes(offset: Vector3, delta: float) -> bool:
	if raft.armed.recently_struck(target.raft):
		return false
	paddling = 0
	var toward := offset.normalized()
	var facing := raft.armed.world_direction()
	var angle := facing.angle_to(toward)
	if angle < ARMED_AIM_ANGLE:
		paddling = 1
		drive_raft(offset, archetype.raft_speed, delta)
		return true
	var axis := facing.cross(toward)
	if axis.length_squared() < 1e-6:
		axis = Vector3.UP
	turn_raft(axis.normalized() * minf(angle * 2.0, ARMED_TURN_SPIN), delta)
	return true


## Bodies don't overlap: step back out of any fighter it touches, on its raft or across the gap.
func _keep_apart() -> void:
	var others: Array[Node] = get_tree().get_nodes_in_group(GROUP)
	others.append(target)
	for node in others:
		var other := node as RaftWalker
		if other == null or other == self or other.airborne or not other.is_in_bout():
			continue
		var apart := RaftFrame.tangent(global_position - other.global_position, up())
		var overlap := body_radius() + other.body_radius() - global_position.distance_to(other.global_position)
		if overlap <= 0.0 or apart == Vector3.ZERO:
			continue
		var stepped := raft.surface_point(global_position + apart * overlap, height)
		if raft.up_at(stepped).y < footing_up() and raft.up_at(stepped).y < up().y:
			continue
		global_position = stepped


## Holding the hero's chain in its blade right now.
func is_holding_chain() -> bool:
	return _chain_catch != null and is_instance_valid(_chain_catch) and not _chain_catch.is_queued_for_deletion()


## Has a lasso on someone right now.
func is_hauling() -> bool:
	return _rope != null and is_instance_valid(_rope) and not _rope.is_queued_for_deletion()


## Where its off hand is (the scissor's blade, the lasso's hand).
func off_hand_position() -> Vector3:
	if _off_hand != null and _off_hand.is_inside_tree():
		return _off_hand.global_position
	return global_position + up() * 1.2 + facing() * 0.4


## The scissor's catch: a ball about to hit it from the front may be caught in its blade instead
## (chance `catch_skill`). True when caught; the hit doesn't land.
func try_catch_chain(rig: WreckingRig, ball: Vector3) -> bool:
	if archetype.catch_skill <= 0.0 or airborne or is_out() or is_holding_chain() or _catch_cooldown > 0.0 or rig.sim.is_bound():
		return false
	var toward_ball := RaftFrame.tangent(ball - global_position, up())
	if toward_ball == Vector3.ZERO or facing().dot(toward_ball) < cos(deg_to_rad(archetype.catch_arc_degrees * 0.5)):
		return false
	if _rng.randf() >= archetype.catch_skill:
		return false
	_catch_cooldown = CATCH_COOLDOWN
	state = State.HOLD
	_chain_catch = ChainCatch.start(self, rig)
	return true


## Takes up the rope its lasso caught.
func hold_rope(rope: LassoRope) -> void:
	_rope = rope
	state = State.HOLD


func _can_throw_lasso(distance: float) -> bool:
	return archetype.lasso_range > 0.0 and _lasso_cooldown <= 0.0 and not is_hauling() and distance <= archetype.lasso_range and distance > archetype.reach


func _throw_lasso() -> void:
	_lasso_cooldown = archetype.lasso_cooldown
	var lasso := ThrownLasso.new()
	lasso.name = "ThrownLasso"
	get_parent().add_child(lasso)
	lasso.launch(self, target, LASSO_SPEED)


func is_hooking() -> bool:
	return _hook != null and is_instance_valid(_hook) and not _hook.is_queued_for_deletion()


func is_grappling() -> bool:
	return _hold != null and is_instance_valid(_hold) and not _hold.is_queued_for_deletion()


## The pole-hook: sets the hook in its opponent's ball when that ball's near side is within reach
## of its hands. True when it hooked.
func _try_hook() -> bool:
	if not can_hook():
		return false
	var their_raft := target.raft
	var toward_me := RaftFrame.tangent(global_position - their_raft.center(), Vector3.UP)
	var point := their_raft.surface_point(their_raft.center() + toward_me * their_raft.radius + Vector3.UP * their_raft.radius * 0.3)
	_hook_cooldown = archetype.hook_cooldown
	_hook = PoleHook.set_in(self, their_raft, point)
	state = State.HOLD
	return true


func can_hook() -> bool:
	if archetype.hook_reach <= 0.0 or _hook_cooldown > 0.0 or is_hooking() or target.raft == null or target.raft == raft or not target.raft.rolls:
		return false
	var offset := target.raft.center() - global_position
	offset.y = 0.0
	return offset.length() - target.raft.radius <= archetype.hook_reach


## The boxer: grabs its opponent when they share a ball and it's within `grab_range`. True when it grabbed.
func _try_grab(distance: float) -> bool:
	if not can_grab(distance):
		return false
	_grab_cooldown = archetype.grab_cooldown
	_hold = GrappleHold.grab(self, target)
	state = State.HOLD
	return true


func can_grab(distance: float) -> bool:
	return archetype.grab_range > 0.0 and _grab_cooldown <= 0.0 and not is_grappling() and target.raft == raft and not target.airborne and distance <= archetype.grab_range


func _can_throw_javelin(distance: float) -> bool:
	return archetype.javelin_range > 0.0 and _javelin_cooldown <= 0.0 and distance <= archetype.javelin_range and distance > archetype.reach * 1.5


## Lobs a javelin: mostly at its opponent's ball, on the side facing it (to chip it and shake him),
## sometimes at him.
func _throw_javelin() -> void:
	_javelin_cooldown = archetype.javelin_cooldown
	var mark: Vector3
	if _rng.randf() < JAVELIN_AT_FIGHTER or target.raft == null:
		mark = target.global_position + target.up() * target.body_height() * 0.6
	else:
		var their_raft := target.raft
		var toward_me := RaftFrame.tangent(global_position - their_raft.center(), Vector3.UP)
		mark = their_raft.surface_point(their_raft.center() + toward_me * their_raft.radius + Vector3.UP * their_raft.radius * 0.4)
	var from := global_position + up() * 1.7
	var flight := clampf(from.distance_to(mark) * JAVELIN_SECONDS_PER_METRE, 0.35, 1.0)
	var javelin := ThrownJavelin.new()
	javelin.name = "ThrownJavelin"
	get_parent().add_child(javelin)
	javelin.launch(self, from, mark, flight)


func _can_throw_net(distance: float) -> bool:
	return archetype.net_range > 0.0 and _net_cooldown <= 0.0 and distance <= archetype.net_range


func _throw_net() -> void:
	_net_cooldown = archetype.net_cooldown
	var net := ThrownNet.new()
	net.name = "ThrownNet"
	get_parent().add_child(net)
	net.launch(global_position + up() * 1.5, target, NET_SPEED, archetype.net_seconds, archetype.net_slow)


func _strike() -> void:
	strikes_thrown += 1
	tactics.restart_patience()
	state = State.RECOVER
	_timer = archetype.recover_seconds
	_strike_hold = STRIKE_HOLD_SECONDS
	if hacking_raft:
		hacking_raft = false
		_hack()
		return
	var to_target := target.global_position - global_position
	var accuracy := archetype.accuracy * (HOME_ADVANTAGE if is_defending_home() else 1.0)
	var lands := _rng.randf() < accuracy
	if lands and _strike_can_reach_target():
		var target_up := target.up()
		var away := RaftFrame.tangent(to_target, target_up)
		if away == Vector3.ZERO:
			away = facing()
		var defence := target.defend_against(self)
		if defence == StrikeGuard.Defence.BLOCK:
			target.push(away * archetype.shove * BLOCKED_SHOVE_SHARE / target.mass())
			push(-RaftFrame.tangent(to_target, up()) * 2.0 / mass())
			EventBus.emit(StrikeDeflected.new(self, target, defence, (global_position + target.global_position) * 0.5 + up() * 1.2))
			return
		if defence != StrikeGuard.Defence.NONE:
			var knocked := 7.0 if defence == StrikeGuard.Defence.PARRY else 4.0
			push(-RaftFrame.tangent(to_target, up()) * knocked / mass())
			if defence == StrikeGuard.Defence.PARRY:
				_timer = archetype.recover_seconds * 2.5
			var contact := (global_position + target.global_position) * 0.5 + up() * 1.3
			EventBus.emit(StrikeDeflected.new(self, target, defence, contact))
			return
		var change := (away * archetype.shove + target_up * archetype.shove * archetype.shove_lift) / target.mass()
		if archetype.weak_inside_guard and to_target.length() < archetype.reach * INSIDE_GUARD_SHARE:
			change *= INSIDE_GUARD_FORCE
		var hit_point := aim_point_world + target_up * (_swing_height() + _rng.randf_range(-0.35, 0.35)) + right() * _rng.randf_range(-0.15, 0.3)
		if is_jogging():
			change *= JOGGING_STRIKE_SHARE
		if archetype.bash_lunge > 0.0:
			push(RaftFrame.tangent(to_target, up()) * archetype.bash_lunge)
		if archetype.wounds:
			target.take_hit(change, hit_point)
		else:
			target.push(change)
		_recoil(change, target.mass())
		EventBus.emit(FighterStruck.new(self, target, change))
		return
	var tip := global_position + facing() * archetype.reach * 0.9
	var struck := _raft_under(tip)
	if struck != null:
		var impulse := STRIKE_SPEED * archetype.weapon_mass
		struck.take_blow(impulse, struck.surface_point(tip))
		EventBus.emit(WeaponHitRaft.new(struck, struck.surface_point(tip), impulse))


func _strike_can_reach_target() -> bool:
	var to_target := target.global_position - global_position
	var in_front := facing().angle_to(RaftFrame.tangent(to_target, up())) <= deg_to_rad(STRIKE_FRONT_DEGREES)
	return in_front and to_target.length() <= archetype.reach * 1.2 and not target.airborne


## Where on the body a swing tends to land, relative to the chest it was aimed at: a chop comes
## down high, a sweep across the middle, a thrust straight in.
func _swing_height() -> float:
	match _swing:
		EnemyPoses.Swing.OVERHEAD:
			return 0.3
		EnemyPoses.Swing.SIDE:
			return -0.1
	return 0.0


## Keeps the wind-up aimed at what it's swinging at as that moves.
func _track_aim() -> void:
	if hacking_raft:
		var point := _hackable_point()
		if point != Vector3.INF:
			aim_point_world = point
	else:
		aim_point_world = target.global_position + target.up() * target.body_height() * 0.55


## Out of reach of the fighter but not of his raft: the nearest point of it (INF when there's
## nothing to hack: no raft, its own raft, or a crate).
func _hackable_point() -> Vector3:
	var their_raft := target.raft
	if their_raft == null or their_raft == raft or not their_raft.rolls or target.airborne:
		return Vector3.INF
	var point := their_raft.surface_point(_shoulder())
	return point if _shoulder().distance_to(point) <= archetype.reach else Vector3.INF


func _shoulder() -> Vector3:
	return global_position + up() * body_height() * 0.8


## Someone has boarded its own ball: it knows this ball better than he does.
func _repelling_boarder() -> bool:
	return raft == home_raft and target.raft == raft and not target.airborne


## Rolls its ball out from under the boarder: jogs so the ball's top turns toward him and on past
## him, which carries him off balance (it steadies itself by jogging; he only has his balance).
func _roll_out_from_under(delta: float) -> void:
	defending_roll = true
	drive_raft(target.global_position - global_position, archetype.raft_speed * REPEL_ROLL_SPEED, delta)


## A thrusting weapon can't strike properly at someone this close: it backs off on its ball first.
func _crowded_inside_guard(distance: float) -> bool:
	return archetype.weak_inside_guard and target.raft == raft and not target.airborne and distance < archetype.reach * INSIDE_GUARD_SHARE


## A closer that's out-reached and can't hit his man boards his ball when he's open: beside him,
## to his left or right, not down the line of his weapon. True when it leapt.
func _try_boarding() -> bool:
	if not archetype.boards or _board_cooldown > 0.0 or airborne:
		return false
	var their_raft := target.raft
	if their_raft == null or their_raft == raft or not their_raft.rolls or target.airborne:
		return false
	var offset := their_raft.center() - raft.center()
	offset.y = 0.0
	if offset.length() - raft.radius - their_raft.radius > archetype.leap_range:
		return false
	if global_position.distance_to(held_edge()) > BOARD_FROM_SPOT:
		return false
	if tactics.is_resetting() or not target.is_open_to_boarding(global_position) or EnemyTactics.opening(self, target) == EnemyTactics.Opening.NONE:
		return false
	_board_cooldown = BOARD_COOLDOWN
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var beside := target.global_position + target.right() * side * BOARD_BESIDE
	return leap_onto(their_raft.surface_point(beside), their_raft.velocity)


## Whether it's a good moment for someone at `from` to board this fighter's ball: he's recovering
## from a swing, or looking away.
func is_open_to_boarding(from: Vector3) -> bool:
	if state == State.RECOVER:
		return true
	var toward := RaftFrame.tangent(from - global_position, up())
	return toward != Vector3.ZERO and facing().dot(toward) < OPEN_FACING


func is_defending_home() -> bool:
	return _home_boost_left > 0.0


## Seconds before the current wind-up lands (0 when not winding up).
func windup_left() -> float:
	return _timer if state == State.WINDUP else 0.0


## A blow at `walker` that could reach him is about to come. A feint reads the same.
func is_strike_imminent(walker: RaftWalker) -> bool:
	return state == State.WINDUP and not hacking_raft and target == walker and _timer <= STRIKE_IMMINENT_SECONDS and _strike_can_reach_target()


func windup_seconds() -> float:
	return archetype.windup_seconds / (HOME_ADVANTAGE if is_defending_home() else 1.0)


func _on_raft_landed(event: RaftLanded) -> void:
	if event.raft == home_raft and event.walker != self and event.boarded and not is_out():
		_home_boost_left = HOME_BOOST_SECONDS


## Waits in reach for an opening, or until its patience runs out (`EnemyTactics`).
func _ready_to_commit(delta: float) -> bool:
	tactics.wait(delta)
	return tactics.may_commit()


## Hacking his ball is a way to make an opening, not a reply to one: only once its patience is out.
func _ready_to_hack(delta: float) -> bool:
	tactics.wait(delta)
	return tactics.may_hack()


func _begin_windup(hacking: bool, aim_point: Vector3) -> void:
	tactics.decide_feint()
	state = State.WINDUP
	_timer = windup_seconds()
	hacking_raft = hacking
	aim_point_world = aim_point
	_swing = EnemyPoses.pick_swing(archetype.weapon, _rng)
	if is_jogging():
		_swing = EnemyPoses.jogging_swing(archetype.weapon)


## Swinging into something pushes back: a little when braced, a lot while jogging or on the move
## (it isn't set to take the blow). `change` is what the target got; `their_mass` its mass.
func _recoil(change: Vector3, their_mass: float) -> void:
	var share := RECOIL_BRACED if is_braced() else RECOIL_UNBRACED
	push(-change * share * their_mass / mass())


## Brings the weapon down on its opponent's raft: chips it, hooks it toward this raft (a thrust
## shoves it away instead), and shakes whoever stands on it.
func _hack() -> void:
	var their_raft := target.raft
	if their_raft == null or their_raft == raft:
		return
	var point := their_raft.surface_point(_shoulder())
	if _shoulder().distance_to(point) > archetype.reach * 1.2:
		return
	var toward_me := raft.center() - their_raft.center()
	var drag := -toward_me if _swing == EnemyPoses.Swing.THRUST else toward_me
	var impulse := STRIKE_SPEED * archetype.weapon_mass
	their_raft.take_blow(impulse, point, drag)
	EventBus.emit(WeaponHitRaft.new(their_raft, point, impulse))


func _raft_under(point: Vector3) -> RaftFrame:
	for candidate in get_tree().get_nodes_in_group(RaftFrame.GROUP):
		var other := candidate as RaftFrame
		if other != null and other.height_at(point) < 0.4:
			return other
	return null


func _on_water_touched(event: WaterTouched) -> void:
	if event.walker != self or is_out():
		return
	state = State.OUT
	EventBus.emit(EnemyOut.new(self))


func _sink(delta: float) -> void:
	_out_time += delta
	global_position += Vector3.DOWN * OUT_SINK_SPEED * delta
	if _out_time >= OUT_SECONDS:
		queue_free()


func _process(_delta: float) -> void:
	if _grip == null:
		return
	var sized := Transform3D(Basis.from_scale(Vector3.ONE * archetype.size))
	var aim_local := global_transform.affine_inverse() * _current_aim() / archetype.size
	var grip := EnemyPoses.grip(_swing, _pose_phase(), _pose_amount(), aim_local)
	_grip.transform = sized * grip
	var aim_drop := clampf((EnemyPoses.SHOULDER.y - aim_local.y) * 0.25, -0.2, 0.35)
	var strike_dip := -(0.2 + aim_drop) * (1.0 if _strike_hold > 0.0 else 0.0)
	_lean.basis = panic_tip() * Basis(Vector3.RIGHT, strike_dip)
	if _off_hand != null:
		_off_hand.transform = sized * EnemyPoses.off_hand(archetype.weapon, grip)


## What the weapon is aimed at now: the swing's aim point while swinging, else the opponent's chest.
func _current_aim() -> Vector3:
	if state == State.WINDUP or _strike_hold > 0.0 or state == State.RECOVER:
		return aim_point_world
	if target != null and is_instance_valid(target):
		return target.global_position + target.up() * target.body_height() * 0.55
	return global_position + facing() * 2.0 + up() * 1.2


func _pose_phase() -> EnemyPoses.Phase:
	if _strike_hold > 0.0:
		return EnemyPoses.Phase.STRIKE
	if state == State.WINDUP:
		return EnemyPoses.Phase.WINDUP
	if state == State.RECOVER:
		return EnemyPoses.Phase.RECOVER
	return EnemyPoses.Phase.GUARD


func _pose_amount() -> float:
	match state:
		State.WINDUP:
			return 1.0 - clampf(_timer / maxf(archetype.windup_seconds, 0.01), 0.0, 1.0)
		State.RECOVER:
			return 1.0 - clampf(_timer / maxf(archetype.recover_seconds, 0.01), 0.0, 1.0)
	return 0.0


func _build_body() -> void:
	_lean = Node3D.new()
	_lean.name = "Lean"
	add_child(_lean)
	_grip = Node3D.new()
	_grip.name = "WeaponGrip"
	add_child(_grip)
	_off_hand = Node3D.new()
	_off_hand.name = "OffHand"
	add_child(_off_hand)
	var props := EnemyProps.for_weapon(archetype.weapon)
	if props[0] != null:
		_grip.add_child(props[0])
	if props[1] != null:
		_off_hand.add_child(props[1])
	_process(0.0)
	if not ResourceLoader.exists(archetype.model_path):
		return
	var model := (load(archetype.model_path) as PackedScene).instantiate() as Node3D
	model.name = "Character"
	model.rotation.y = PI
	model.scale = Vector3.ONE * archetype.size
	_lean.add_child(model)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	var ik := TwoBoneIK3D.new()
	ik.name = "ArmIK"
	skeleton.add_child(ik)
	ik.set_setting_count(2)
	_setup_arm(ik, 0, "r", _grip, _marker("RightElbowPole", Vector3(0.9, 1.0, 0.4)))
	_setup_arm(ik, 1, "l", _off_hand, _marker("LeftElbowPole", Vector3(-0.8, 1.0, 0.4)))
	LegRig.attach(self, skeleton)


func _setup_arm(ik: TwoBoneIK3D, index: int, side: String, hand_target: Node3D, pole: Node3D) -> void:
	ik.set_root_bone_name(index, "upperarm_" + side)
	ik.set_middle_bone_name(index, "lowerarm_" + side)
	ik.set_end_bone_name(index, "hand_" + side)
	ik.set_target_node(index, ik.get_path_to(hand_target))
	ik.set_pole_node(index, ik.get_path_to(pole))


func _marker(marker_name: String, local_position: Vector3) -> Node3D:
	var marker := Node3D.new()
	marker.name = marker_name
	marker.position = local_position * archetype.size
	add_child(marker)
	return marker
