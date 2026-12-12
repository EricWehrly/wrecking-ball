class_name Hud
extends Control
## HUD readouts: frame rate, the hero's wounds (a body tinted zone by zone), and a short combat
## line at the bottom: the hero's hits taken, parries and whirl deflections, and the bout result.
## Everything arrives as EventBus events.

const TOAST_SECONDS := 1.4
const ZONE_NAMES: Array[String] = ["head", "torso", "chain arm", "off arm", "left leg", "right leg"]
const TIER_NAMES: Array[String] = ["Light", "Medium", "Heavy"]

@onready var fps_label: HudReadout = %FPSReadout
@onready var wound_figure: WoundFigure = $Margin/TopBar/LeftInfo/WoundReadout/Rows/Figure
@onready var combat_toast: HudReadout = %CombatToast
@onready var hint_readout: HudReadout = %Hint
@onready var wound_readout: Control = $Margin/TopBar/LeftInfo/WoundReadout

var _toast_left := 0.0
var _hint_left := 0.0


func _ready() -> void:
	combat_toast.visible = false
	hint_readout.visible = false
	EventBus.subscribe(HintChanged, _on_hint_changed)
	EventBus.subscribe(MaceEquipped, _on_mace_equipped)
	EventBus.subscribe(HeroWoundsChanged, _on_hero_wounds_changed)
	EventBus.subscribe(WoundTaken, _on_wound_taken)
	EventBus.subscribe(StrikeDeflected, _on_strike_deflected)
	EventBus.subscribe(BoutEnded, _on_bout_ended)
	EventBus.subscribe(FootworkModeChanged, _on_footwork_mode_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(HintChanged, _on_hint_changed)
	EventBus.unsubscribe(MaceEquipped, _on_mace_equipped)
	EventBus.unsubscribe(HeroWoundsChanged, _on_hero_wounds_changed)
	EventBus.unsubscribe(WoundTaken, _on_wound_taken)
	EventBus.unsubscribe(StrikeDeflected, _on_strike_deflected)
	EventBus.unsubscribe(BoutEnded, _on_bout_ended)
	EventBus.unsubscribe(FootworkModeChanged, _on_footwork_mode_changed)


func _process(delta: float) -> void:
	fps_label.text = "FPS: %d" % Engine.get_frames_per_second()
	if _toast_left > 0.0:
		_toast_left -= delta
		combat_toast.visible = _toast_left > 0.0
	if _hint_left > 0.0:
		_hint_left -= delta
		if _hint_left <= 0.0:
			hint_readout.visible = false


func show_wounds(shown: bool) -> void:
	wound_readout.visible = shown


func toast(message: String) -> void:
	combat_toast.text = message
	combat_toast.visible = true
	_toast_left = TOAST_SECONDS


func _on_hint_changed(event: HintChanged) -> void:
	hint_readout.text = event.text
	hint_readout.visible = not event.text.is_empty()
	_hint_left = event.seconds


func _on_mace_equipped(_event: MaceEquipped) -> void:
	show_wounds(true)
	toast("Mace in hand")


func _on_hero_wounds_changed(event: HeroWoundsChanged) -> void:
	wound_figure.show_wounds(event.loads, event.lasting)


func _on_wound_taken(event: WoundTaken) -> void:
	if event.is_hero:
		toast("%s hit: %s" % [TIER_NAMES[event.tier], ZONE_NAMES[event.zone]])


func _on_strike_deflected(event: StrikeDeflected) -> void:
	match event.defence:
		StrikeGuard.Defence.PARRY:
			toast("Parried!")
		StrikeGuard.Defence.WHIRL:
			toast("Turned by the whirl")
		StrikeGuard.Defence.BLOCK:
			toast("Blocked")


func _on_footwork_mode_changed(event: FootworkModeChanged) -> void:
	toast("Footwork: rolling the ball" if event.jogging else "Footwork: walking across the ball")


func _on_bout_ended(event: BoutEnded) -> void:
	toast("Bout won" if event.won else "In the water: bout lost")
	_toast_left = TOAST_SECONDS * 2.0
