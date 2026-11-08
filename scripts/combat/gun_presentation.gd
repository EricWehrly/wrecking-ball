class_name GunPresentation
extends Node3D
## What one gun does for a shot: muzzle flash, tracer, hit spark, sound hooks. Presentation only. It has no collision
## shape, no query and no aiming of its own: the `CombatController` decides that this gun fires and at what point.
## Sound hooks are empty placeholders (see docs/AV_LATER.md).

const FLASH_SECONDS := 0.07
const FLASH_OFFSET := 0.12
const FLASH_SIZE := 0.09
const WORN_COLOR := Color(0.9, 0.15, 0.1)

var fx: ShotFx

var _flash: MeshInstance3D
var _flash_left: float = 0.0
var _shown_bond_ratio: float = 1.0
var _body_material: StandardMaterial3D


func _ready() -> void:
	name = &"Presentation"
	_flash = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * FLASH_SIZE
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.95, 0.6)
	_flash.mesh = box
	_flash.material_override = material
	var gun := get_parent() as Gun
	_flash.position = gun.muzzle_position() if gun != null else Vector3(0.0, FLASH_OFFSET, 0.0)
	_flash.visible = false
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)
	set_process(false)


func _process(delta: float) -> void:
	_flash_left -= delta
	if _flash_left <= 0.0:
		_flash.visible = false
		set_process(false)


func is_flashing() -> bool:
	return _flash != null and _flash.visible


func play_shot(aim_point: Vector3, color: Color, with_tracer: bool) -> void:
	_flash.visible = true
	_flash_left = FLASH_SECONDS
	set_process(true)
	if with_tracer and fx != null:
		fx.add_tracer(_flash.global_position, aim_point, color)
	_play_shot_sound()


func play_hit(point: Vector3, color: Color) -> void:
	if fx != null:
		fx.add_spark(point, color)
	_play_hit_sound()


## 1 is a fresh bond, 0 is about to break. Greybox stand-in for the bond brightness and red shift in Core-Mechanics.md.
func show_bond_ratio(ratio: float) -> void:
	if is_equal_approx(ratio, _shown_bond_ratio):
		return
	_shown_bond_ratio = ratio
	var gun := get_parent() as Gun
	if gun != null and gun.has_model():
		gun.set_wear(1.0 - clampf(ratio, 0.0, 1.0))
		return
	if _body_material == null:
		_body_material = StandardMaterial3D.new()
		var body := _find_body_mesh()
		if body == null:
			return
		body.material_override = _body_material
	_body_material.albedo_color = WORN_COLOR.lerp(Color.WHITE, clampf(ratio, 0.0, 1.0))


func _play_shot_sound() -> void:
	pass


func _play_hit_sound() -> void:
	pass


func _find_body_mesh() -> MeshInstance3D:
	for sibling in get_parent().get_children():
		if sibling is MeshInstance3D:
			return sibling
	return null
