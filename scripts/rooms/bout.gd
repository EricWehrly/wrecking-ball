class_name Bout
extends Node
## One sumo bout: won when every enemy is out, lost when the hero touches the water (`BoutEnded`,
## once). Also calls fouls: the hero landing on the raft of an enemy still in the bout (`RaftFoul`).

var hero: RaftWalker
var enemies: Array[RaftEnemy] = []
var ended := false
var won := false


func start(p_hero: RaftWalker, p_enemies: Array[RaftEnemy]) -> void:
	hero = p_hero
	enemies = p_enemies
	ended = false


func _enter_tree() -> void:
	EventBus.subscribe(WaterTouched, _on_water_touched)
	EventBus.subscribe(EnemyOut, _on_enemy_out)
	EventBus.subscribe(RaftLanded, _on_raft_landed)


func _exit_tree() -> void:
	EventBus.unsubscribe(WaterTouched, _on_water_touched)
	EventBus.unsubscribe(EnemyOut, _on_enemy_out)
	EventBus.unsubscribe(RaftLanded, _on_raft_landed)


func enemies_left() -> int:
	var count := 0
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_out():
			count += 1
	return count


func _on_water_touched(event: WaterTouched) -> void:
	if event.walker == hero:
		_end(false)


func _on_enemy_out(_event: EnemyOut) -> void:
	if enemies_left() == 0:
		_end(true)


func _on_raft_landed(event: RaftLanded) -> void:
	if event.walker != hero or not event.boarded or ended:
		return
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.is_out() and enemy.home_raft == event.raft:
			EventBus.emit(RaftFoul.new(enemy))
			return


func _end(p_won: bool) -> void:
	if ended or hero == null:
		return
	ended = true
	won = p_won
	EventBus.emit(BoutEnded.new(p_won))
