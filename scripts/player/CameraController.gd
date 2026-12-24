class_name CameraController
extends Node3D
## Third-person isometric follow camera with 360-degree RMB orbit, zoom, wall collision avoidance,
## sticky-drag prevention, and smooth transition to top-down Core Analysis Mode.

signal camera_mode_changed(is_core_view: bool)
signal camera_interacted()

@export var follow_smoothness: float = 8.5
@export var orbit_sensitivity: float = 0.0055
@export var min_distance: float = 4.8
@export var max_distance: float = 18.0
@export var zoom_step: float = 1.15
@export var min_pitch_deg: float = -78.0
@export var max_pitch_deg: float = -22.0

var follow_target: Node3D
var core_focus_point: Vector3 = Vector3(3.2, 1.4, 0.0)
var is_core_view: bool = false

var _yaw: float = deg_to_rad(-28.0)
var _pitch: float = deg_to_rad(-44.0)
var _target_distance: float = 11.2
var _saved_follow_yaw: float = deg_to_rad(-28.0)
var _saved_follow_pitch: float = deg_to_rad(-44.0)
var _saved_follow_distance: float = 11.2
var _dragging_orbit: bool = false

@onready var pitch_pivot: Node3D = $PitchPivot
@onready var spring_arm: SpringArm3D = $PitchPivot/SpringArm3D
@onready var camera: Camera3D = $PitchPivot/SpringArm3D/Camera3D


func _ready() -> void:
	spring_arm.spring_length = _target_distance
	rotation.y = _yaw
	pitch_pivot.rotation.x = _pitch


func get_yaw() -> float:
	return _yaw


func get_camera() -> Camera3D:
	return camera


func set_core_view(enabled: bool) -> void:
	if is_core_view == enabled:
		return
	is_core_view = enabled
	if is_core_view:
		_saved_follow_yaw = _yaw
		_saved_follow_pitch = _pitch
		_saved_follow_distance = _target_distance
		_pitch = deg_to_rad(-72.0)
		_target_distance = 6.0
		spring_arm.collision_mask = 0
	else:
		_yaw = _saved_follow_yaw
		_pitch = _saved_follow_pitch
		_target_distance = _saved_follow_distance
		spring_arm.collision_mask = 1
	camera_mode_changed.emit(is_core_view)


func toggle_core_view() -> void:
	set_core_view(not is_core_view)


func _input(event: InputEvent) -> void:
	# Always catch RMB release even if cursor moved over a UI panel while dragging
	if event.is_action_released("camera_rotate"):
		_dragging_orbit = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_rotate"):
		_dragging_orbit = true
	elif event.is_action_pressed("camera_zoom_in"):
		_target_distance = clampf(_target_distance - zoom_step, min_distance, max_distance)
		camera_interacted.emit()
	elif event.is_action_pressed("camera_zoom_out"):
		_target_distance = clampf(_target_distance + zoom_step, min_distance, max_distance)
		camera_interacted.emit()
	elif event is InputEventMouseMotion and _dragging_orbit:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * orbit_sensitivity
		_pitch = clampf(
			_pitch - motion.relative.y * orbit_sensitivity,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)
		camera_interacted.emit()


func _process(delta: float) -> void:
	# Guard against browser window focus loss while RMB was held
	if _dragging_orbit and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_dragging_orbit = false

	var goal_pos := core_focus_point
	if not is_core_view and follow_target != null:
		goal_pos = follow_target.global_position + Vector3(0.0, 1.0, 0.0)

	global_position = global_position.lerp(goal_pos, clampf(follow_smoothness * delta, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _yaw, clampf(14.0 * delta, 0.0, 1.0))
	pitch_pivot.rotation.x = lerp_angle(pitch_pivot.rotation.x, _pitch, clampf(14.0 * delta, 0.0, 1.0))
	spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_distance, clampf(10.0 * delta, 0.0, 1.0))
