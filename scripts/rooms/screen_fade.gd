class_name ScreenFade
extends MeshInstance3D
## Fades the view to black and back: a black quad hung in front of the camera (a screen effect,
## not UI, so the UI theme has nothing to say about it).

const DISTANCE := 0.4
const SIZE := 6.0
const RENDER_PRIORITY := 127

## 0 clear, 1 black.
var darkness := 0.0: set = set_darkness

var _material := StandardMaterial3D.new()
var _tween: Tween


static func attach(camera: Camera3D) -> ScreenFade:
	var fade := ScreenFade.new()
	fade.name = "ScreenFade"
	camera.add_child(fade)
	return fade


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE, SIZE)
	mesh = quad
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.no_depth_test = true
	_material.render_priority = RENDER_PRIORITY
	_material.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(0.0, 0.0, -DISTANCE)
	visible = false


func set_darkness(value: float) -> void:
	darkness = clampf(value, 0.0, 1.0)
	_material.albedo_color.a = darkness
	visible = darkness > 0.001


## Fades to `target` darkness over `seconds`; completes when it gets there.
func fade_to(target: float, seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if seconds <= 0.0:
		darkness = target
		return
	_tween = create_tween()
	_tween.tween_property(self, "darkness", target, seconds)
	await _tween.finished
