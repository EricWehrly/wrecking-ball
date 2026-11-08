class_name CombatController
extends Node
## All combat for one ball, aggregate by design. Guns are presentation only; this node does every decision:
##
## - One beat clock. On each tick it runs ONE targeting pass over the whole enemy group, keeps the best few, and
##   assigns shots to the attached guns whose socket normal faces each target and whose cadence is due this tick.
## - Damage is resolved here: hitscan shots are summed per target and applied once; projectiles are rows in a
##   `ProjectileField`. Guns are only told to play the shot they were given.
## - Incoming hits (`BallStruck`, landed enemy projectiles) are mapped to the nearest sockets and weaken those bonds;
##   a gun whose bond reaches zero is thrown off.
##
## Per-tick cost: one group read, O(enemies x max_targets) ranking, at most `max_targets` line-of-sight rays, and an
## index band of the socket lattice per target. The rays and the ranking do not grow with the gun count; only the
## band walk and the shots actually fired do.

const NO_TICK := -1
const HITSCAN_SPARK_COLOR := Color(1.0, 0.85, 0.3)
const PROJECTILE_SPARK_COLOR := Color(1.0, 0.7, 0.2)

@export var targeting: TargetingProfile
## Combat numbers for guns whose spec is a plain `GunSpec`.
@export var default_gun_spec: CombatGunSpec
@export var beat_seconds: float = 2.0:
	set(value):
		beat_seconds = value
		clock.beat_seconds = value
@export var enabled: bool = true
## Physics layers a target must be visible through; 0 turns the line-of-sight rays off.
@export_flags_3d_physics var line_of_sight_mask: int = 1
@export_group("Incoming hits")
## How far from an impact direction a gun can be and still share the hit.
@export_range(5.0, 90.0) var impact_cone_degrees: float = 35.0
## At most this many guns' bonds take one hit.
@export_range(1, 12) var impact_gun_count: int = 3
## A gun with this many bonds takes the damage as written; fewer bonds take more, more bonds take less.
@export var reference_bonds: float = 4.0
@export var min_looseness: float = 0.5
@export var max_looseness: float = 4.0
@export var breakaway_speed: float = 5.0
## Seconds before a thrown-off gun can be picked up again.
@export var breakaway_cooldown: float = 4.0
## How far a landing enemy shot may be from the ball's surface and still connect.
@export var enemy_shot_tolerance: float = 0.6
## How far a landing ball shot may be from the enemy's hit sphere and still connect.
@export var player_shot_tolerance: float = 0.3

var clock := BeatClock.new()
var bonds := BondField.new()
var projectiles := ProjectileField.new()
var fx: ShotFx

var physics_queries_last_tick: int = 0
var physics_queries_total: int = 0
var shots_last_tick: int = 0
var shots_total: int = 0
var targets_last_tick: int = 0
var ticks_processed: int = 0
var shots_per_second: float = 0.0

var _ball: Ball
var _rig: GunRig
var _lattice: GunSocketLattice
var _assigned_tick := PackedInt32Array()
var _presentations: Dictionary = {}
var _widest_range: float = 0.0
var _widest_cone: float = 0.0
var _ranges_dirty: bool = true
var _rate_window_shots: int = 0
var _rate_window_seconds: float = 0.0


class TargetPick extends RefCounted:
	var enemy: Enemy
	var direction := Vector3.ZERO
	var distance := 0.0
	var score := 0.0


func _ready() -> void:
	_ball = get_parent() as Ball
	assert(_ball != null, "CombatController belongs under a Ball")
	_rig = _ball.get_node("GunRig") as GunRig
	_lattice = GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	_assigned_tick.resize(GunRig.SOCKET_CAPACITY)
	_assigned_tick.fill(NO_TICK)
	if targeting == null:
		targeting = TargetingProfile.new()
	if default_gun_spec == null:
		default_gun_spec = CombatGunSpec.new()
	clock.beat_seconds = beat_seconds
	fx = ShotFx.new()
	fx.projectiles = projectiles
	add_child(fx)
	for gun in _rig.attached_guns():
		_register_gun(gun)
	EventBus.subscribe(GunAttached, _on_gun_attached)
	EventBus.subscribe(GunDetached, _on_gun_detached)
	EventBus.subscribe(GunLoadChanged, _on_gun_load_changed)
	EventBus.subscribe(BallStruck, _on_ball_struck)
	EventBus.subscribe(EnemyProjectileFired, _on_enemy_projectile_fired)


func _exit_tree() -> void:
	EventBus.unsubscribe(GunAttached, _on_gun_attached)
	EventBus.unsubscribe(GunDetached, _on_gun_detached)
	EventBus.unsubscribe(GunLoadChanged, _on_gun_load_changed)
	EventBus.unsubscribe(BallStruck, _on_ball_struck)
	EventBus.unsubscribe(EnemyProjectileFired, _on_enemy_projectile_fired)


func _physics_process(delta: float) -> void:
	if enabled:
		advance(delta)


## One step of the fight: shots in flight, then every beat tick this step crossed. Public so tests drive it directly.
func advance(delta: float) -> void:
	_resolve_landings(projectiles.advance(delta))
	var crossed := clock.advance(delta)
	for step in crossed:
		_fire_tick(clock.tick_index - crossed + 1 + step)
	_update_rate(delta)


func bond_total() -> float:
	return bonds.total


func bond_maximum() -> float:
	return bonds.maximum_total


## Bond total over its maximum: 1 when every bond is fresh (or there are none), toward 0 as they wear.
func bond_ratio() -> float:
	return bonds.total / bonds.maximum_total if bonds.maximum_total > 0.0 else 1.0


## Weakens the bonds nearest an impact from `from_position`. Returns how many guns broke away.
func strike(from_position: Vector3, damage: float) -> int:
	var direction := from_position - _ball.global_position
	direction = direction.normalized() if direction.length_squared() > 0.000001 else Vector3.UP
	var local_direction := (_ball.global_basis.inverse() * direction).normalized()
	var sockets := _sockets_nearest_impact(local_direction)
	if sockets.is_empty():
		return 0
	var weights := PackedFloat32Array()
	var weight_total := 0.0
	for socket_index in sockets:
		var weight := pow(maxf(_lattice.directions[socket_index].dot(local_direction), 0.0), 8.0) + 0.001
		weights.append(weight)
		weight_total += weight
	var broken: Array[Gun] = []
	for slot in sockets.size():
		var gun := _rig.socket_occupant(sockets[slot])
		if not bonds.has(gun):
			_register_gun(gun)
		var looseness := clampf(reference_bonds / float(maxi(_rig.bonds_at(sockets[slot]), 1)), min_looseness, max_looseness)
		var remaining := bonds.weaken(gun, damage * weights[slot] / weight_total * looseness)
		_presentation_of(gun).show_bond_ratio(bonds.ratio_of(gun))
		if remaining <= 0.0:
			broken.append(gun)
	for gun in broken:
		_break_away(gun)
	return broken.size()


func _fire_tick(tick: int) -> void:
	physics_queries_last_tick = 0
	shots_last_tick = 0
	targets_last_tick = 0
	ticks_processed += 1
	if _rig.attached_count() == 0:
		return
	_refresh_gun_extents()
	var enemies := get_tree().get_nodes_in_group(Enemy.GROUP)
	if enemies.is_empty():
		return
	var picks := _select_targets(enemies)
	_drop_blocked_targets(picks)
	targets_last_tick = picks.size()
	var to_local := _ball.global_basis.inverse()
	for pick in picks:
		_assign_shots(pick, tick, to_local)
	shots_total += shots_last_tick
	_rate_window_shots += shots_last_tick


func _select_targets(enemies: Array[Node]) -> Array[TargetPick]:
	var picks: Array[TargetPick] = []
	if _widest_range <= 0.0:
		return picks
	var ball_position := _ball.global_position
	var travel := _travel_direction()
	for node in enemies:
		var enemy := node as Enemy
		if enemy.dead:
			continue
		var offset := enemy.hit_center() - ball_position
		var distance := offset.length()
		if distance > _widest_range or distance < 0.001:
			continue
		var direction := offset / distance
		var score := targeting.score(1.0 - distance / _widest_range, enemy.def.threat, maxf(direction.dot(travel), 0.0))
		if picks.size() >= targeting.max_targets and score <= picks.back().score:
			continue
		var pick := TargetPick.new()
		pick.enemy = enemy
		pick.direction = direction
		pick.distance = distance
		pick.score = score
		_insert_ranked(picks, pick)
	return picks


func _insert_ranked(picks: Array[TargetPick], pick: TargetPick) -> void:
	var position := picks.size()
	while position > 0 and picks[position - 1].score < pick.score:
		position -= 1
	picks.insert(position, pick)
	if picks.size() > targeting.max_targets:
		picks.pop_back()


func _drop_blocked_targets(picks: Array[TargetPick]) -> void:
	if line_of_sight_mask == 0 or picks.is_empty():
		return
	var space := _ball.get_world_3d().direct_space_state
	var exclude: Array[RID] = [_ball.get_rid()]
	var index := picks.size() - 1
	while index >= 0:
		var query := PhysicsRayQueryParameters3D.create(
			_ball.global_position, picks[index].enemy.hit_center(), line_of_sight_mask, exclude,
		)
		physics_queries_last_tick += 1
		physics_queries_total += 1
		if not space.intersect_ray(query).is_empty():
			picks.remove_at(index)
		index -= 1


func _assign_shots(pick: TargetPick, tick: int, to_local: Basis) -> void:
	var enemy := pick.enemy
	var local_direction := (to_local * pick.direction).normalized()
	var band := SocketCone.index_band(_lattice, local_direction, _widest_cone)
	var pending := 0.0
	var instant_damage := 0.0
	var spark_presenter: GunPresentation
	var center := enemy.hit_center()
	for socket_index in range(band.x, band.y + 1):
		if pending >= enemy.health:
			break
		var gun := _rig.socket_occupant(socket_index)
		if gun == null or gun.state != Gun.State.ATTACHED or _assigned_tick[socket_index] == tick:
			continue
		var spec := _spec_of(gun)
		if not BeatClock.is_due(spec.cadence, tick) or pick.distance > spec.max_range:
			continue
		if _lattice.directions[socket_index].dot(local_direction) < spec.cone_cos():
			continue
		var presenter := _presentation_of(gun)
		if spec.shot_kind == CombatGunSpec.ShotKind.HITSCAN:
			instant_damage += spec.damage
			presenter.play_shot(center, spec.tracer_color, true)
			spark_presenter = presenter
		elif not _launch_player_projectile(gun, spec, enemy, presenter):
			continue
		_assigned_tick[socket_index] = tick
		pending += spec.damage
		shots_last_tick += 1
	if instant_damage > 0.0:
		spark_presenter.play_hit(center, HITSCAN_SPARK_COLOR)
		enemy.take_damage(instant_damage)


func _launch_player_projectile(gun: Gun, spec: CombatGunSpec, enemy: Enemy, presenter: GunPresentation) -> bool:
	var origin := gun.global_position
	var flight := origin.distance_to(enemy.hit_center()) / maxf(spec.projectile_speed, 0.1)
	var destination := enemy.hit_center() + enemy.velocity * flight
	var launched := projectiles.launch(origin, destination, flight, Vector3.ZERO, spec.damage, ProjectileField.Side.PLAYER, enemy, gun)
	if launched:
		presenter.play_shot(destination, spec.tracer_color, false)
	return launched


func _resolve_landings(landings: Array[ProjectileField.Landing]) -> void:
	for landing in landings:
		if landing.side == ProjectileField.Side.PLAYER:
			_resolve_player_landing(landing)
		else:
			_resolve_enemy_landing(landing)


func _resolve_player_landing(landing: ProjectileField.Landing) -> void:
	var enemy := landing.target as Enemy
	if enemy == null or enemy.dead:
		return
	if landing.position.distance_to(enemy.hit_center()) > enemy.def.hit_radius + player_shot_tolerance:
		return
	var gun := landing.source_gun as Gun
	if gun != null:
		_presentation_of(gun).play_hit(landing.position, PROJECTILE_SPARK_COLOR)
	elif fx != null:
		fx.add_spark(landing.position, PROJECTILE_SPARK_COLOR)
	enemy.take_damage(landing.damage)


func _resolve_enemy_landing(landing: ProjectileField.Landing) -> void:
	var reach := _rig.outer_radius() + enemy_shot_tolerance
	if landing.position.distance_to(_ball.global_position) <= reach:
		EventBus.emit(BallStruck.new(_ball, landing.source_position, landing.damage))


func _sockets_nearest_impact(local_direction: Vector3) -> PackedInt32Array:
	var cone := deg_to_rad(impact_cone_degrees)
	var found := _nearest_occupied(local_direction, SocketCone.index_band(_lattice, local_direction, cone), cos(cone))
	if found.is_empty():
		found = _nearest_occupied(local_direction, Vector2i(0, _lattice.size() - 1), -1.0)
	return found


## The occupied sockets in `band` with the highest alignment to `local_direction`, best first.
func _nearest_occupied(local_direction: Vector3, band: Vector2i, minimum_alignment: float) -> PackedInt32Array:
	var best := PackedInt32Array()
	var best_alignment := PackedFloat32Array()
	for socket_index in range(band.x, band.y + 1):
		if _rig.socket_occupant(socket_index) == null:
			continue
		var alignment := _lattice.directions[socket_index].dot(local_direction)
		if alignment < minimum_alignment:
			continue
		var position := best.size()
		while position > 0 and best_alignment[position - 1] < alignment:
			position -= 1
		if position >= impact_gun_count:
			continue
		best.insert(position, socket_index)
		best_alignment.insert(position, alignment)
		if best.size() > impact_gun_count:
			best.resize(impact_gun_count)
			best_alignment.resize(impact_gun_count)
	return best


func _break_away(gun: Gun) -> void:
	var socket_index := gun.socket_index
	var outward := (_ball.global_basis * _lattice.directions[socket_index]).normalized()
	if not _rig.detach(gun):
		return
	gun.release(_ball.linear_velocity + outward * breakaway_speed, breakaway_cooldown)
	EventBus.emit(GunBrokeAway.new(gun, _ball, socket_index))


func _spec_of(gun: Gun) -> CombatGunSpec:
	var combat_spec := gun.spec as CombatGunSpec
	return combat_spec if combat_spec != null else default_gun_spec


func _presentation_of(gun: Gun) -> GunPresentation:
	var key := gun.get_instance_id()
	var cached: Variant = _presentations.get(key)
	if cached != null and is_instance_valid(cached):
		return cached
	var presentation := gun.get_node_or_null("Presentation") as GunPresentation
	if presentation == null:
		presentation = GunPresentation.new()
		presentation.name = &"Presentation"
		gun.add_child(presentation)
	presentation.fx = fx
	_presentations[key] = presentation
	return presentation


func _travel_direction() -> Vector3:
	var flat := _ball.linear_velocity
	flat.y = 0.0
	return flat.normalized() if flat.length() > 1.0 else Vector3.ZERO


func _refresh_gun_extents() -> void:
	if not _ranges_dirty:
		return
	_ranges_dirty = false
	_widest_range = 0.0
	_widest_cone = 0.0
	for gun in _rig.attached_guns():
		var spec := _spec_of(gun)
		_widest_range = maxf(_widest_range, spec.max_range)
		_widest_cone = maxf(_widest_cone, deg_to_rad(spec.cone_degrees))


func _register_gun(gun: Gun) -> void:
	if gun.socket_index < 0:
		return
	bonds.register(gun, _spec_of(gun).bond_strength)
	_ranges_dirty = true


func _update_rate(delta: float) -> void:
	_rate_window_seconds += delta
	if _rate_window_seconds >= 1.0:
		shots_per_second = _rate_window_shots / _rate_window_seconds
		_rate_window_shots = 0
		_rate_window_seconds = 0.0


func _on_gun_attached(event: GunAttached) -> void:
	if event.ball != _ball:
		return
	_register_gun(event.gun)
	var presentation: Variant = _presentations.get(event.gun.get_instance_id())
	if presentation != null and is_instance_valid(presentation):
		(presentation as GunPresentation).show_bond_ratio(1.0)


func _on_gun_detached(event: GunDetached) -> void:
	if event.ball != _ball:
		return
	bonds.forget(event.gun)
	_presentations.erase(event.gun.get_instance_id())
	_ranges_dirty = true


## `GunRig.clear_guns` frees guns without per-gun events; an empty rig with bonds left over means exactly that.
func _on_gun_load_changed(event: GunLoadChanged) -> void:
	if event.ball == _ball and _rig.attached_count() == 0 and bonds.count() > 0:
		bonds.clear()
		_presentations.clear()
		_ranges_dirty = true


func _on_ball_struck(event: BallStruck) -> void:
	if event.ball == _ball:
		strike(event.from_position, event.damage)


func _on_enemy_projectile_fired(event: EnemyProjectileFired) -> void:
	if event.ball == _ball:
		projectiles.launch(
			event.origin, event.destination, event.flight_time, event.gravity,
			event.damage, ProjectileField.Side.ENEMY, null,
		)
