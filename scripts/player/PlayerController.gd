class_name PlayerController
extends CharacterBody3D
## Controls Q-style character movement relative to the active camera using Godot Input Map actions.

signal moved_distance(dist: float)

@export var walk_speed: float = 5.4
@export var run_speed: float = 8.4
@export var carry_speed_multiplier: float = 0.86
@export var acceleration: float = 18.0
@export var turn_speed: float = 12.0
@export var gravity_strength: float = 24.0

var movement_locked: bool = false
var is_carrying_fuel: bool = false
var camera_yaw_provider: Callable

@onready var avatar_root: Node3D = $AvatarRoot
@onready var interaction_area: Area3D = $InteractionArea

var active_avatar: CharacterAvatar


func _ready() -> void:
	active_avatar = avatar_root.get_node_or_null("DefaultAvatar") as CharacterAvatar
	if active_avatar == null:
		active_avatar = CharacterAvatar.new()
		active_avatar.name = "DefaultAvatar"
		avatar_root.add_child(active_avatar)


func set_avatar(new_avatar: CharacterAvatar) -> void:
	## Future extensibility hook: swap to animal or custom character skins without altering gameplay.
	if new_avatar == null:
		return
	for child in avatar_root.get_children():
		child.queue_free()
	active_avatar = new_avatar
	avatar_root.add_child(active_avatar)


func get_carry_socket() -> Node3D:
	if active_avatar != null and active_avatar.carry_socket != null:
		return active_avatar.carry_socket
	return avatar_root


func play_interact_animation() -> void:
	if active_avatar != null:
		active_avatar.trigger_interact_pose()


func cycle_outfit_color() -> int:
	if active_avatar != null:
		return active_avatar.cycle_uniform_color()
	return 0


func cycle_avatar_species() -> CharacterAvatar.Species:
	if active_avatar != null:
		return active_avatar.cycle_species()
	return CharacterAvatar.Species.HUMAN_ENGINEER


func apply_appearance(species_idx: int, palette_idx: int) -> void:
	if active_avatar != null:
		active_avatar.set_species(clampi(species_idx, 0, 3) as CharacterAvatar.Species)
		active_avatar.set_uniform_palette(palette_idx)


func get_species_translation_key() -> String:
	if active_avatar != null:
		return active_avatar.get_species_translation_key()
	return "AVATAR_HUMAN"


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity_strength * delta
	else:
		velocity.y = 0.0

	var input_vec := Vector2.ZERO
	var running := false
	if not movement_locked:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
		running = Input.is_action_pressed("sprint")

	var move_dir := Vector3.ZERO
	if input_vec.length_squared() > 0.001:
		var yaw := 0.0
		if camera_yaw_provider.is_valid():
			yaw = float(camera_yaw_provider.call())
		var basis_yaw := Basis(Vector3.UP, yaw)
		move_dir = (basis_yaw * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()

	var base_speed := run_speed if running else walk_speed
	if is_carrying_fuel:
		base_speed *= carry_speed_multiplier

	var target_vx := move_dir.x * base_speed
	var target_vz := move_dir.z * base_speed
	velocity.x = lerpf(velocity.x, target_vx, clampf(acceleration * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vz, clampf(acceleration * delta, 0.0, 1.0))

	var prev_pos := global_position
	move_and_slide()
	var frame_dist := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z).length()
	if frame_dist > 0.002:
		moved_distance.emit(frame_dist)

	var horiz_vel := Vector2(velocity.x, velocity.z)
	if move_dir.length_squared() > 0.01:
		var desired_yaw := atan2(-move_dir.x, -move_dir.z)
		avatar_root.rotation.y = lerp_angle(avatar_root.rotation.y, desired_yaw, clampf(turn_speed * delta, 0.0, 1.0))
		interaction_area.rotation.y = avatar_root.rotation.y

	if active_avatar != null:
		var speed_ratio := horiz_vel.length() / maxf(walk_speed, 0.01)
		active_avatar.update_animation(speed_ratio, running, is_carrying_fuel, delta)
