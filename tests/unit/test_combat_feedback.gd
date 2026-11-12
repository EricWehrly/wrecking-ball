extends GutTest
## What the player sees of blows: the HUD's wound figure and combat line, fed by events, and the
## hero walker reporting its wounds.

const HUD_SCENE := preload("res://scenes/ui/hud.tscn")

var _hud: Control
var _reports: Array[HeroWoundsChanged] = []


func before_each() -> void:
	_reports.clear()
	EventBus.subscribe(HeroWoundsChanged, _on_report)
	_hud = HUD_SCENE.instantiate()
	add_child_autofree(_hud)


func after_each() -> void:
	EventBus.unsubscribe(HeroWoundsChanged, _on_report)


func _on_report(event: HeroWoundsChanged) -> void:
	_reports.append(event)


func _figure() -> WoundFigure:
	return _hud.get(&"wound_figure") as WoundFigure


func _toast() -> HudReadout:
	return _hud.get(&"combat_toast") as HudReadout


func test_the_figure_tints_from_calm_to_danger() -> void:
	var figure := _figure()
	assert_eq(figure.zone_colour(0.0), figure.get_theme_color(&"text_dim", WoundFigure.PALETTE))
	assert_eq(figure.zone_colour(0.5), figure.get_theme_color(&"warning", WoundFigure.PALETTE))
	assert_eq(figure.zone_colour(1.0), figure.get_theme_color(&"danger", WoundFigure.PALETTE))
	assert_eq(WoundFigure.zone_rects().size(), Wounds.Zone.size(), "one shape per zone")


func test_a_hit_on_the_hero_shows_on_the_figure_and_the_combat_line() -> void:
	var raft := RaftFrame.new()
	add_child_autofree(raft)
	raft.set_physics_process(false)
	var hero := RaftWalker.new()
	hero.reports_wounds = true
	add_child_autofree(hero)
	hero.place_on(raft, Vector3.UP, Vector3.FORWARD)
	assert_false(_toast().visible, "quiet until something happens")
	hero.take_hit(hero.right() * 9.0, hero.global_position + hero.up() * 0.4 - hero.right() * 0.1)
	assert_gt(_reports.size(), 0, "the hero reported the wound")
	assert_gt(_figure().loads[Wounds.Zone.LEFT_LEG], 0.4)
	assert_gt(_figure().lasting[Wounds.Zone.LEFT_LEG], 0.15, "the lasting part is outlined")
	assert_true(_toast().visible)
	assert_eq(_toast().text, "Heavy hit: left leg")


func test_an_enemy_wound_stays_off_the_combat_line() -> void:
	var raft := RaftFrame.new()
	add_child_autofree(raft)
	raft.set_physics_process(false)
	var enemy := RaftWalker.new()
	add_child_autofree(enemy)
	enemy.place_on(raft, Vector3.UP, Vector3.FORWARD)
	enemy.take_hit(enemy.right() * 3.0, enemy.global_position + enemy.up())
	assert_false(_toast().visible)
	assert_eq(_reports.size(), 0, "only the hero reports")


func test_parries_and_whirl_deflections_are_called_out_and_fade() -> void:
	var a := RaftWalker.new()
	add_child_autofree(a)
	EventBus.emit(StrikeDeflected.new(a, a, StrikeGuard.Defence.PARRY, Vector3.ZERO))
	assert_eq(_toast().text, "Parried!")
	EventBus.emit(StrikeDeflected.new(a, a, StrikeGuard.Defence.WHIRL, Vector3.ZERO))
	assert_eq(_toast().text, "Turned by the whirl")
	_hud._process(2.0)
	assert_false(_toast().visible, "gone after a moment")
