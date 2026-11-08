class_name PlayerCameraRig
extends Node3D
## The player's camera rig: ONE real Camera3D carrying a PhantomCameraHost, and every shot a
## PhantomCamera3D on that host. Shots today:
## - `OrbitShot`: user-controlled orbit around the ball in the ball's gravity frame
##   (`OrbitShotDriver`), the default.
## - `BuildMenuShot`: the camera inside the ball looking outward, active while the build menu is
##   open (`BuildMenuToggled`). Blends to and from the orbit shot through the host.
##
## Which shot is live is the host's call: highest `priority` among visible pcams. The rig only
## shows or hides the build-menu pcam, and lends it (or the orbit shot) a tween for the one
## transition, then takes it back (a pcam left with a tween replays a full crawl whenever the host
## re-resolves, e.g. after a reparent).

const ORBIT_PRIORITY := 10
const BUILD_MENU_PRIORITY := 20

@export var blend_seconds := 0.6
@export var capture_mouse_on_ready := true

@onready var camera: Camera3D = $Camera3D
@onready var host: PhantomCameraHost = $Camera3D/PhantomCameraHost
@onready var orbit_shot: PhantomCamera3D = $OrbitShot
@onready var build_menu_shot: PhantomCamera3D = $BuildMenuShot
@onready var orbit: OrbitShotDriver = $OrbitShotDriver

var target: Node3D

var _blend_left := 0.0


func _ready() -> void:
	orbit_shot.priority = ORBIT_PRIORITY
	build_menu_shot.priority = BUILD_MENU_PRIORITY
	build_menu_shot.visible = false
	EventBus.subscribe(BuildMenuToggled, _on_build_menu_toggled)
	if capture_mouse_on_ready:
		MouseCapture.capture()


func _exit_tree() -> void:
	EventBus.unsubscribe(BuildMenuToggled, _on_build_menu_toggled)


func _physics_process(delta: float) -> void:
	if target != null:
		build_menu_shot.global_transform = Transform3D(orbit.flat_basis(), target.global_position)
	if _blend_left > 0.0:
		_blend_left -= delta
		if _blend_left <= 0.0:
			_land_tweens()


func set_target(new_target: Node3D) -> void:
	target = new_target
	orbit.set_target(new_target)
	build_menu_shot.global_transform = Transform3D(orbit.flat_basis(), new_target.global_position)


## The pcam the host treats as live (null before the host has resolved one).
func active_shot() -> PhantomCamera3D:
	return host.get_active_pcam() as PhantomCamera3D


func is_build_menu_shot_active() -> bool:
	return build_menu_shot.visible


func set_build_menu_shot_active(active: bool) -> void:
	if build_menu_shot.visible == active:
		return
	var arriving := build_menu_shot if active else orbit_shot
	arriving.tween_duration = blend_seconds
	_blend_left = blend_seconds
	build_menu_shot.visible = active


func _on_build_menu_toggled(event: BuildMenuToggled) -> void:
	set_build_menu_shot_active(event.open)


func _land_tweens() -> void:
	orbit_shot.tween_duration = 0.0
	build_menu_shot.tween_duration = 0.0
