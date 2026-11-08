class_name GunDropper
extends Node
## Turns `EnemyDied` into a free gun on the ground, per the dead enemy's `DropRule`. The ball's magnet then pulls it in
## through the normal `GunRig` pickup path; this class never attaches anything.

@export var rng_seed: int = 11
## Oldest uncollected drops are removed beyond this many, so an untouched arena does not fill up.
@export var max_uncollected: int = 40

var world: Node
var anchor: Node3D

var _rng := RandomNumberGenerator.new()
var _drops: Array[Gun] = []


func _ready() -> void:
	_rng.seed = rng_seed
	if world == null:
		world = get_parent()
	EventBus.subscribe(EnemyDied, _on_enemy_died)


func _exit_tree() -> void:
	EventBus.unsubscribe(EnemyDied, _on_enemy_died)


func uncollected_count() -> int:
	_prune_drops()
	return _drops.size()


## Rolls the rule and spawns the gun. Returns null when nothing dropped.
func drop_for(def: EnemyDef, position: Vector3) -> Gun:
	var rule := def.drop_rule
	if rule == null:
		return null
	var spec := rule.pick(_rng)
	if spec == null:
		return null
	var gun := Gun.new()
	gun.spec = spec
	world.add_child(gun)
	gun.global_position = Vector3(position.x, rule.drop_height, position.z)
	if anchor != null and rule.toss_speed > 0.0:
		var toward := anchor.global_position - gun.global_position
		toward.y = 0.0
		gun.release(toward.normalized() * rule.toss_speed, 0.0)
	_drops.append(gun)
	_cull_oldest()
	return gun


func _on_enemy_died(event: EnemyDied) -> void:
	drop_for(event.def, event.position)


func _cull_oldest() -> void:
	_prune_drops()
	while _drops.size() > max_uncollected:
		var oldest: Gun = _drops.pop_front()
		oldest.queue_free()


func _prune_drops() -> void:
	var index := _drops.size() - 1
	while index >= 0:
		var gun := _drops[index]
		if not is_instance_valid(gun) or gun.state != Gun.State.FREE or gun.is_queued_for_deletion():
			_drops.remove_at(index)
		index -= 1
