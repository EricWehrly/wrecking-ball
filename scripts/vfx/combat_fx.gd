class_name CombatFx
extends Node3D
## World effects for blows: an impact burst where a wound lands (bigger for heavier tiers), and a
## spark burst where a strike is turned aside (bigger for a parry than for the whirl). Listens on
## the EventBus; spawns into its own parent.

const WOUND_STRENGTH: Array[float] = [0.25, 0.55, 1.0]
const WHIRL_STRENGTH := 0.45
const PARRY_STRENGTH := 0.8


func _enter_tree() -> void:
	EventBus.subscribe(WoundTaken, _on_wound_taken)
	EventBus.subscribe(StrikeDeflected, _on_strike_deflected)


func _exit_tree() -> void:
	EventBus.unsubscribe(WoundTaken, _on_wound_taken)
	EventBus.unsubscribe(StrikeDeflected, _on_strike_deflected)


func _on_wound_taken(event: WoundTaken) -> void:
	ImpactFx.spawn(get_parent(), event.point, event.walker.up(), WOUND_STRENGTH[event.tier])


func _on_strike_deflected(event: StrikeDeflected) -> void:
	var strength := PARRY_STRENGTH if event.defence == StrikeGuard.Defence.PARRY else WHIRL_STRENGTH
	var normal := (event.attacker.global_position - event.target.global_position).normalized()
	ImpactFx.spawn(get_parent(), event.point, normal, strength)
