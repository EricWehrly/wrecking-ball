class_name PlayerCameraRig
extends Node3D
## The player's camera rig: ONE real Camera3D carrying a PhantomCameraHost, and every shot a
## PhantomCamera3D on that host. Shots today:
## - `OrbitShot`: user-controlled orbit around the target in the target's gravity frame
##   (`OrbitShotDriver`), the default.
##
## Which shot is live is the host's call: highest `priority` among visible pcams. A new shot is
## another pcam on this host with its own priority.

const ORBIT_PRIORITY := 10

@export var capture_mouse_on_ready := true

@onready var camera: Camera3D = $Camera3D
@onready var host: PhantomCameraHost = $Camera3D/PhantomCameraHost
@onready var orbit_shot: PhantomCamera3D = $OrbitShot
@onready var orbit: OrbitShotDriver = $OrbitShotDriver

var target: Node3D


func _ready() -> void:
	orbit_shot.priority = ORBIT_PRIORITY
	if capture_mouse_on_ready:
		MouseCapture.capture()


func set_target(new_target: Node3D) -> void:
	target = new_target
	orbit.set_target(new_target)


## The pcam the host treats as live (null before the host has resolved one).
func active_shot() -> PhantomCamera3D:
	return host.get_active_pcam() as PhantomCamera3D
