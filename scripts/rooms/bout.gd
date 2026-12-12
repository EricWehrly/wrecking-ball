class_name Bout
extends Node
## One sumo bout: won when every enemy is out, lost when the hero touches the water (`BoutEnded`,
## once). Boarding someone's ball is allowed (no foul).

var hero: RaftWalker
var enemies: Array[RaftEnemy] = []
var ended := false
var won := false


func start(p_hero: RaftWalker, p_enemies: Array[RaftEnemy]) -> void:
	hero = p_hero
	enemies = p_enemies
	ended = false


## No bout under way (a room with nobody to fight): water and wins end nothing.
func stand_down() -> void:
	ended = true


func _enter_tree() -> void:
	EventBus.subscribe(WaterTouched, _on_water_touched)
	EventBus.subscribe(EnemyOut, _on_enemy_out)


func _exit_tree() -> void:
	EventBus.unsubscribe(WaterTouched, _on_water_touched)
	EventBus.unsubscribe(EnemyOut, _on_enemy_out)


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


func _end(p_won: bool) -> void:
	if ended or hero == null:
		return
	ended = true
	won = p_won
	EventBus.emit(BoutEnded.new(p_won))
