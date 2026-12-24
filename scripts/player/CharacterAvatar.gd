class_name CharacterAvatar
extends Node3D
## Modular Q-style character avatar supporting 4 adorable switchable species:
## 0: Cute Human Engineer, 1: Shiba Inu Engineer, 2: Ginger Cat Engineer, 3: Capybara Engineer.

enum Species {
	HUMAN_ENGINEER = 0,
	SHIBA_ENGINEER = 1,
	CAT_ENGINEER = 2,
	CAPYBARA_ENGINEER = 3,
}

const SPECIES_KEYS: Array[String] = [
	"AVATAR_HUMAN",
	"AVATAR_SHIBA",
	"AVATAR_CAT",
	"AVATAR_CAPYBARA",
]

const UNIFORM_PALETTES: Array[Color] = [
	Color(0.20, 0.50, 0.84, 1.0), # Classic Engineer Blue
	Color(0.94, 0.50, 0.18, 1.0), # Safety Orange
	Color(0.18, 0.68, 0.58, 1.0), # Mint Teal
	Color(0.84, 0.34, 0.54, 1.0), # Berry Pink
]

var current_species: Species = Species.HUMAN_ENGINEER
var carry_socket: Node3D

var _visual_container: Node3D
var _body_pivot: Node3D
var _head_pivot: Node3D
var _tail_pivot: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_foot: Node3D
var _right_foot: Node3D
var _eye_nodes: Array[Node3D] = []
var _uniform_material: StandardMaterial3D
var _palette_index: int = 0
var _walk_phase: float = 0.0
var _idle_phase: float = 0.0
var _blink_timer: float = 2.5
var _interact_pulse: float = 0.0


func _ready() -> void:
	_rebuild_character_mesh()


func cycle_species() -> Species:
	var next_idx := (int(current_species) + 1) % 4
	set_species(next_idx as Species)
	return current_species


func set_species(new_species: Species) -> void:
	current_species = new_species
	if is_node_ready():
		_rebuild_character_mesh()


func get_species_translation_key() -> String:
	return SPECIES_KEYS[clampi(int(current_species), 0, SPECIES_KEYS.size() - 1)]


func cycle_uniform_color() -> int:
	set_uniform_palette(_palette_index + 1)
	return _palette_index


func set_uniform_palette(idx: int) -> void:
	_palette_index = posmod(idx, UNIFORM_PALETTES.size())
	if _uniform_material != null:
		_uniform_material.albedo_color = UNIFORM_PALETTES[_palette_index]


func get_palette_index() -> int:
	return _palette_index


func trigger_interact_pose() -> void:
	_interact_pulse = 1.0


func update_animation(speed_ratio: float, is_running: bool, is_carrying: bool, delta: float) -> void:
	if _body_pivot == null:
		return
	_idle_phase += delta * 2.6
	_interact_pulse = maxf(0.0, _interact_pulse - delta * 4.5)

	# Periodic cute eye blink across all 4 species!
	_blink_timer -= delta
	var eye_scale_y := 1.0
	if _blink_timer <= 0.13:
		eye_scale_y = 0.14
	if _blink_timer <= 0.0:
		_blink_timer = 3.2 + fmod(absf(sin(_idle_phase * 3.7)), 1.4)
	for e_node in _eye_nodes:
		if is_instance_valid(e_node):
			e_node.scale.y = eye_scale_y

	if speed_ratio > 0.05:
		var freq := 13.5 if is_running else 9.5
		_walk_phase += delta * freq * clampf(speed_ratio, 0.35, 1.35)
		var swing := sin(_walk_phase)
		var bounce := absf(cos(_walk_phase)) * (0.09 if is_running else 0.055)
		_body_pivot.position.y = bounce
		_body_pivot.rotation.z = swing * 0.06
		_head_pivot.rotation.x = 0.08 if is_running else 0.03
		_left_foot.position.z = swing * 0.16
		_right_foot.position.z = -swing * 0.16
		_left_foot.position.y = 0.12 + maxf(0.0, -cos(_walk_phase)) * 0.07
		_right_foot.position.y = 0.12 + maxf(0.0, cos(_walk_phase)) * 0.07

		if _tail_pivot != null:
			_tail_pivot.rotation.y = sin(_walk_phase * 1.4) * 0.42

		if is_carrying:
			_left_arm.rotation.x = -1.18 + swing * 0.06
			_right_arm.rotation.x = -1.18 - swing * 0.06
		else:
			_left_arm.rotation.x = -swing * 0.65
			_right_arm.rotation.x = swing * 0.65
	else:
		var breathe := sin(_idle_phase) * 0.02
		_body_pivot.position.y = lerpf(_body_pivot.position.y, breathe, delta * 10.0)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, delta * 10.0)
		_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, sin(_idle_phase * 0.7) * 0.04, delta * 8.0)
		_left_foot.position.z = lerpf(_left_foot.position.z, 0.0, delta * 12.0)
		_right_foot.position.z = lerpf(_right_foot.position.z, 0.0, delta * 12.0)
		_left_foot.position.y = lerpf(_left_foot.position.y, 0.12, delta * 12.0)
		_right_foot.position.y = lerpf(_right_foot.position.y, 0.12, delta * 12.0)

		if _tail_pivot != null:
			_tail_pivot.rotation.y = sin(_idle_phase * 1.8) * 0.22

		var target_arm_x := -1.15 if is_carrying else (-0.7 * _interact_pulse)
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, target_arm_x, delta * 12.0)
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, target_arm_x, delta * 12.0)


func _rebuild_character_mesh() -> void:
	# Preserve carried visual children if swapping species mid-carry!
	var preserved_carried: Array[Node] = []
	if carry_socket != null:
		for c in carry_socket.get_children():
			carry_socket.remove_child(c)
			preserved_carried.append(c)

	if _visual_container != null:
		_visual_container.queue_free()

	_visual_container = Node3D.new()
	_visual_container.name = "VisualContainer"
	add_child(_visual_container)
	_tail_pivot = null
	_eye_nodes.clear()

	_uniform_material = _make_mat(UNIFORM_PALETTES[_palette_index], 0.5)
	var helmet_mat := _make_mat(Color(1.0, 0.80, 0.14, 1.0), 0.25)
	var white_mat := _make_mat(Color(0.96, 0.97, 0.99, 1.0), 0.3)
	var boot_mat := _make_mat(Color(0.20, 0.24, 0.30, 1.0), 0.55)
	var belt_mat := _make_mat(Color(0.28, 0.22, 0.18, 1.0), 0.55)
	var gold_mat := _make_mat(Color(0.94, 0.78, 0.28, 1.0), 0.25)
	var eye_mat := _make_mat(Color(0.10, 0.12, 0.16, 1.0), 0.1)
	var blush_mat := _make_mat(Color(0.98, 0.54, 0.58, 1.0), 0.65)
	var stripe_mat := _make_mat(Color(0.98, 0.92, 0.32, 1.0), 0.35)
	var goggle_lens_mat := _make_mat(Color(0.32, 0.78, 0.96, 1.0), 0.12)
	var pack_mat := _make_mat(Color(0.32, 0.38, 0.46, 1.0), 0.5)

	# Soft contact shadow disc
	var shadow_disc := MeshInstance3D.new()
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.36
	disc_mesh.bottom_radius = 0.36
	disc_mesh.height = 0.01
	shadow_disc.mesh = disc_mesh
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.08, 0.12, 0.18, 0.28)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_disc.material_override = shadow_mat
	shadow_disc.position = Vector3(0.0, 0.02, 0.0)
	_visual_container.add_child(shadow_disc)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	_visual_container.add_child(_body_pivot)

	# Coverall torso + vest stripe + belt + badge + backpack
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.25
	torso_mesh.height = 0.68
	torso.mesh = torso_mesh
	torso.material_override = _uniform_material
	torso.position = Vector3(0.0, 0.48, 0.0)
	_body_pivot.add_child(torso)

	var stripe := MeshInstance3D.new()
	var stripe_mesh := CylinderMesh.new()
	stripe_mesh.top_radius = 0.262
	stripe_mesh.bottom_radius = 0.262
	stripe_mesh.height = 0.08
	stripe.mesh = stripe_mesh
	stripe.material_override = stripe_mat
	stripe.position = Vector3(0.0, 0.48, 0.0)
	_body_pivot.add_child(stripe)

	var belt := MeshInstance3D.new()
	var belt_mesh := CylinderMesh.new()
	belt_mesh.top_radius = 0.258
	belt_mesh.bottom_radius = 0.258
	belt_mesh.height = 0.06
	belt.mesh = belt_mesh
	belt.material_override = belt_mat
	belt.position = Vector3(0.0, 0.34, 0.0)
	_body_pivot.add_child(belt)

	var buckle := MeshInstance3D.new()
	var buckle_mesh := BoxMesh.new()
	buckle_mesh.size = Vector3(0.09, 0.075, 0.04)
	buckle.mesh = buckle_mesh
	buckle.material_override = gold_mat
	buckle.position = Vector3(0.0, 0.34, -0.255)
	_body_pivot.add_child(buckle)

	var badge := MeshInstance3D.new()
	var badge_mesh := BoxMesh.new()
	badge_mesh.size = Vector3(0.09, 0.065, 0.025)
	badge.mesh = badge_mesh
	badge.material_override = white_mat
	badge.position = Vector3(0.10, 0.59, -0.24)
	_body_pivot.add_child(badge)

	var backpack := MeshInstance3D.new()
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.26, 0.28, 0.13)
	backpack.mesh = pack_mesh
	backpack.material_override = pack_mat
	backpack.position = Vector3(0.0, 0.52, 0.23)
	_body_pivot.add_child(backpack)

	# Species-specific head, paws/gloves, ears, snout & tail!
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.94, 0.0)
	_body_pivot.add_child(_head_pivot)

	var paw_mat: Material = white_mat
	match current_species:
		Species.HUMAN_ENGINEER:
			_build_human_head(helmet_mat, white_mat, eye_mat, blush_mat, goggle_lens_mat)
		Species.SHIBA_ENGINEER:
			var shiba_fur := _make_mat(Color(0.92, 0.62, 0.26, 1.0), 0.6)
			var cream_fur := _make_mat(Color(0.98, 0.94, 0.86, 1.0), 0.6)
			paw_mat = cream_fur
			_build_shiba_head(shiba_fur, cream_fur, helmet_mat, white_mat, eye_mat, blush_mat)
			_build_animal_tail(shiba_fur, true)
		Species.CAT_ENGINEER:
			var cat_fur := _make_mat(Color(0.96, 0.72, 0.36, 1.0), 0.58)
			var pink_mat := _make_mat(Color(0.98, 0.62, 0.68, 1.0), 0.5)
			paw_mat = white_mat
			_build_cat_head(cat_fur, white_mat, pink_mat, helmet_mat, eye_mat)
			_build_animal_tail(cat_fur, false)
		Species.CAPYBARA_ENGINEER:
			var capy_fur := _make_mat(Color(0.62, 0.42, 0.26, 1.0), 0.68)
			var snout_fur := _make_mat(Color(0.46, 0.30, 0.18, 1.0), 0.7)
			paw_mat = snout_fur
			_build_capybara_head(capy_fur, snout_fur, helmet_mat, white_mat, eye_mat, blush_mat)

	_left_arm = _create_arm(Vector3(-0.31, 0.62, 0.0), _uniform_material, paw_mat)
	_right_arm = _create_arm(Vector3(0.31, 0.62, 0.0), _uniform_material, paw_mat)
	_body_pivot.add_child(_left_arm)
	_body_pivot.add_child(_right_arm)

	_left_foot = _create_foot(Vector3(-0.12, 0.12, 0.0), boot_mat)
	_right_foot = _create_foot(Vector3(0.12, 0.12, 0.0), boot_mat)
	_body_pivot.add_child(_left_foot)
	_body_pivot.add_child(_right_foot)

	carry_socket = Node3D.new()
	carry_socket.name = "CarrySocket3D"
	carry_socket.position = Vector3(0.0, 0.56, -0.52)
	_body_pivot.add_child(carry_socket)

	for item in preserved_carried:
		carry_socket.add_child(item)


func _build_human_head(helmet_mat: Material, white_mat: Material, eye_mat: Material, blush_mat: Material, goggle_mat: Material) -> void:
	var skin_mat := _make_mat(Color(1.0, 0.84, 0.72, 1.0), 0.55)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.275
	head_mesh.height = 0.53
	head.mesh = head_mesh
	head.material_override = skin_mat
	_head_pivot.add_child(head)

	_add_cute_eyes_and_blush(eye_mat, white_mat, blush_mat, -0.248)
	for side in [-1.0, 1.0]:
		var lens := MeshInstance3D.new()
		var lens_mesh := CylinderMesh.new()
		lens_mesh.top_radius = 0.068
		lens_mesh.bottom_radius = 0.068
		lens_mesh.height = 0.045
		lens.mesh = lens_mesh
		lens.material_override = goggle_mat
		lens.rotation.x = deg_to_rad(82.0)
		lens.position = Vector3(side * 0.09, 0.14, -0.285)
		_head_pivot.add_child(lens)

	var smile := MeshInstance3D.new()
	var smile_mesh := TorusMesh.new()
	smile_mesh.inner_radius = 0.026
	smile_mesh.outer_radius = 0.038
	smile.mesh = smile_mesh
	smile.material_override = eye_mat
	smile.scale = Vector3(1.1, 0.65, 0.5)
	smile.rotation.x = deg_to_rad(90.0)
	smile.position = Vector3(0.0, -0.07, -0.258)
	_head_pivot.add_child(smile)

	_add_safety_helmet(helmet_mat, white_mat, 1.0, Vector3(0.0, 0.055, 0.0))


func _build_shiba_head(fur_mat: Material, cream_mat: Material, helmet_mat: Material, white_mat: Material, eye_mat: Material, blush_mat: Material) -> void:
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.275
	head_mesh.height = 0.52
	head.mesh = head_mesh
	head.material_override = fur_mat
	_head_pivot.add_child(head)

	# Cream Shiba muzzle & eyebrows
	var muzzle := MeshInstance3D.new()
	var muz_mesh := SphereMesh.new()
	muz_mesh.radius = 0.145
	muz_mesh.height = 0.22
	muzzle.mesh = muz_mesh
	muzzle.material_override = cream_mat
	muzzle.position = Vector3(0.0, -0.065, -0.20)
	_head_pivot.add_child(muzzle)

	var nose := MeshInstance3D.new()
	var nose_mesh := SphereMesh.new()
	nose_mesh.radius = 0.042
	nose_mesh.height = 0.07
	nose.mesh = nose_mesh
	nose.material_override = eye_mat
	nose.position = Vector3(0.0, -0.035, -0.325)
	_head_pivot.add_child(nose)

	_add_cute_eyes_and_blush(eye_mat, white_mat, blush_mat, -0.242)

	# Pointy Shiba ears poking out beside the mini safety helmet!
	var ear_mesh := CylinderMesh.new()
	ear_mesh.top_radius = 0.015
	ear_mesh.bottom_radius = 0.105
	ear_mesh.height = 0.24
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = ear_mesh
		ear.material_override = fur_mat
		ear.position = Vector3(side * 0.20, 0.25, -0.02)
		ear.rotation.z = deg_to_rad(-side * 22.0)
		_head_pivot.add_child(ear)

		var brow := MeshInstance3D.new()
		var b_mesh := SphereMesh.new()
		b_mesh.radius = 0.028
		b_mesh.height = 0.045
		brow.mesh = b_mesh
		brow.material_override = cream_mat
		brow.position = Vector3(side * 0.085, 0.085, -0.245)
		_head_pivot.add_child(brow)

	_add_safety_helmet(helmet_mat, white_mat, 0.76, Vector3(0.0, 0.16, 0.0))


func _build_cat_head(fur_mat: Material, white_mat: Material, pink_mat: Material, helmet_mat: Material, eye_mat: Material) -> void:
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.27
	head_mesh.height = 0.50
	head.mesh = head_mesh
	head.material_override = fur_mat
	_head_pivot.add_child(head)

	# Cute white cat muzzle pads + pink nose
	for side in [-1.0, 1.0]:
		var pad := MeshInstance3D.new()
		var p_mesh := SphereMesh.new()
		p_mesh.radius = 0.085
		p_mesh.height = 0.14
		pad.mesh = p_mesh
		pad.material_override = white_mat
		pad.position = Vector3(side * 0.055, -0.065, -0.22)
		_head_pivot.add_child(pad)

		# Whiskers
		for wy in [-0.05, -0.08]:
			var w := MeshInstance3D.new()
			var w_mesh := BoxMesh.new()
			w_mesh.size = Vector3(0.16, 0.014, 0.014)
			w.mesh = w_mesh
			w.material_override = white_mat
			w.position = Vector3(side * 0.22, wy, -0.21)
			w.rotation.z = deg_to_rad(side * (wy * -120.0))
			_head_pivot.add_child(w)

	var nose := MeshInstance3D.new()
	var nose_mesh := SphereMesh.new()
	nose_mesh.radius = 0.036
	nose_mesh.height = 0.06
	nose.mesh = nose_mesh
	nose.material_override = pink_mat
	nose.position = Vector3(0.0, -0.035, -0.295)
	_head_pivot.add_child(nose)

	_add_cute_eyes_and_blush(eye_mat, white_mat, pink_mat, -0.242)

	# Triangular cat ears + cute pink inner-ear triangles
	var ear_mesh := CylinderMesh.new()
	ear_mesh.top_radius = 0.01
	ear_mesh.bottom_radius = 0.115
	ear_mesh.height = 0.23
	var inner_ear_mesh := CylinderMesh.new()
	inner_ear_mesh.top_radius = 0.008
	inner_ear_mesh.bottom_radius = 0.065
	inner_ear_mesh.height = 0.15
	for side: float in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = ear_mesh
		ear.material_override = fur_mat
		ear.position = Vector3(side * 0.21, 0.23, -0.02)
		ear.rotation.z = deg_to_rad(-side * 28.0)
		_head_pivot.add_child(ear)

		var in_ear := MeshInstance3D.new()
		in_ear.mesh = inner_ear_mesh
		in_ear.material_override = pink_mat
		in_ear.position = Vector3(side * 0.20, 0.22, -0.065)
		in_ear.rotation.z = deg_to_rad(-side * 28.0)
		_head_pivot.add_child(in_ear)

	_add_safety_helmet(helmet_mat, white_mat, 0.74, Vector3(0.0, 0.16, 0.0))


func _build_capybara_head(fur_mat: Material, snout_mat: Material, helmet_mat: Material, white_mat: Material, eye_mat: Material, blush_mat: Material) -> void:
	# Rounded Capybara head + iconic blocky chill snout!
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.255
	head_mesh.height = 0.48
	head.mesh = head_mesh
	head.material_override = fur_mat
	_head_pivot.add_child(head)

	var snout := MeshInstance3D.new()
	var snout_mesh := CapsuleMesh.new()
	snout_mesh.radius = 0.155
	snout_mesh.height = 0.36
	snout.mesh = snout_mesh
	snout.material_override = snout_mat
	snout.rotation.x = deg_to_rad(90.0)
	snout.position = Vector3(0.0, -0.04, -0.17)
	_head_pivot.add_child(snout)

	# Chill half-closed Capybara eyes & nostrils
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := BoxMesh.new()
		eye_mesh.size = Vector3(0.075, 0.026, 0.03)
		eye.mesh = eye_mesh
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.175, 0.055, -0.15)
		eye.rotation.y = deg_to_rad(-side * 28.0)
		_head_pivot.add_child(eye)
		_eye_nodes.append(eye)

		var nostril := MeshInstance3D.new()
		var n_mesh := SphereMesh.new()
		n_mesh.radius = 0.025
		n_mesh.height = 0.045
		nostril.mesh = n_mesh
		nostril.material_override = eye_mat
		nostril.position = Vector3(side * 0.055, 0.01, -0.34)
		_head_pivot.add_child(nostril)

		var ear := MeshInstance3D.new()
		var ear_mesh := SphereMesh.new()
		ear_mesh.radius = 0.058
		ear_mesh.height = 0.09
		ear.mesh = ear_mesh
		ear.material_override = snout_mat
		ear.position = Vector3(side * 0.19, 0.19, 0.05)
		_head_pivot.add_child(ear)

		var cheek := MeshInstance3D.new()
		var c_mesh := SphereMesh.new()
		c_mesh.radius = 0.04
		c_mesh.height = 0.036
		cheek.mesh = c_mesh
		cheek.material_override = blush_mat
		cheek.position = Vector3(side * 0.15, -0.05, -0.26)
		_head_pivot.add_child(cheek)

	# Adorable mini yellow hard hat + iconic tiny tangerine/yuzu perched on top!
	_add_safety_helmet(helmet_mat, white_mat, 0.68, Vector3(0.0, 0.18, 0.02))
	var yuzu := MeshInstance3D.new()
	var yuzu_mesh := SphereMesh.new()
	yuzu_mesh.radius = 0.062
	yuzu_mesh.height = 0.105
	yuzu.mesh = yuzu_mesh
	yuzu.material_override = _make_mat(Color(1.0, 0.56, 0.10, 1.0), 0.35)
	yuzu.position = Vector3(0.0, 0.44, 0.02)
	_head_pivot.add_child(yuzu)

	var leaf := MeshInstance3D.new()
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.045, 0.014, 0.024)
	leaf.mesh = leaf_mesh
	leaf.material_override = _make_mat(Color(0.22, 0.72, 0.28, 1.0), 0.4)
	leaf.position = Vector3(0.015, 0.50, 0.02)
	leaf.rotation.z = deg_to_rad(18.0)
	_head_pivot.add_child(leaf)


func _add_cute_eyes_and_blush(eye_mat: Material, white_mat: Material, blush_mat: Material, z_pos: float) -> void:
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.038
		eye_mesh.height = 0.082
		eye.mesh = eye_mesh
		eye.material_override = eye_mat
		eye.position = Vector3(side * 0.096, 0.015, z_pos)
		_head_pivot.add_child(eye)
		_eye_nodes.append(eye)

		var glint := MeshInstance3D.new()
		var glint_mesh := SphereMesh.new()
		glint_mesh.radius = 0.014
		glint_mesh.height = 0.028
		glint.mesh = glint_mesh
		glint.material_override = white_mat
		glint.position = Vector3(side * 0.096 + 0.012, 0.032, z_pos - 0.028)
		_head_pivot.add_child(glint)

		var cheek := MeshInstance3D.new()
		var cheek_mesh := SphereMesh.new()
		cheek_mesh.radius = 0.044
		cheek_mesh.height = 0.038
		cheek.mesh = cheek_mesh
		cheek.material_override = blush_mat
		cheek.position = Vector3(side * 0.15, -0.048, z_pos + 0.025)
		_head_pivot.add_child(cheek)


func _add_safety_helmet(helmet_mat: Material, white_mat: Material, scale_factor: float, offset: Vector3) -> void:
	var h_root := Node3D.new()
	h_root.position = offset
	h_root.scale = Vector3.ONE * scale_factor
	_head_pivot.add_child(h_root)

	var helmet := MeshInstance3D.new()
	var helmet_mesh := SphereMesh.new()
	helmet_mesh.radius = 0.30
	helmet_mesh.height = 0.36
	helmet_mesh.is_hemisphere = true
	helmet.mesh = helmet_mesh
	helmet.material_override = helmet_mat
	h_root.add_child(helmet)

	var brim := MeshInstance3D.new()
	var brim_mesh := CylinderMesh.new()
	brim_mesh.top_radius = 0.325
	brim_mesh.bottom_radius = 0.34
	brim_mesh.height = 0.045
	brim.mesh = brim_mesh
	brim.material_override = helmet_mat
	brim.position = Vector3(0.0, 0.01, -0.028)
	h_root.add_child(brim)

	var ridge := MeshInstance3D.new()
	var ridge_mesh := BoxMesh.new()
	ridge_mesh.size = Vector3(0.08, 0.065, 0.45)
	ridge.mesh = ridge_mesh
	ridge.material_override = white_mat
	ridge.position = Vector3(0.0, 0.19, 0.0)
	h_root.add_child(ridge)


func _build_animal_tail(fur_mat: Material, curled_shiba: bool) -> void:
	_tail_pivot = Node3D.new()
	_tail_pivot.position = Vector3(0.0, 0.32, 0.24)
	_body_pivot.add_child(_tail_pivot)

	var tail := MeshInstance3D.new()
	if curled_shiba:
		var tmesh := TorusMesh.new()
		tmesh.inner_radius = 0.045
		tmesh.outer_radius = 0.11
		tail.mesh = tmesh
		tail.rotation.y = deg_to_rad(90.0)
		tail.position = Vector3(0.0, 0.09, 0.09)
	else:
		var tmesh := CapsuleMesh.new()
		tmesh.radius = 0.042
		tmesh.height = 0.34
		tail.mesh = tmesh
		tail.rotation.x = deg_to_rad(52.0)
		tail.position = Vector3(0.0, 0.06, 0.14)
	tail.material_override = fur_mat
	_tail_pivot.add_child(tail)


func _create_arm(pos: Vector3, sleeve_mat: Material, glove_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var sleeve := MeshInstance3D.new()
	var sleeve_mesh := CapsuleMesh.new()
	sleeve_mesh.radius = 0.075
	sleeve_mesh.height = 0.28
	sleeve.mesh = sleeve_mesh
	sleeve.material_override = sleeve_mat
	sleeve.position = Vector3(0.0, -0.11, 0.0)
	pivot.add_child(sleeve)

	var hand := MeshInstance3D.new()
	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.075
	hand_mesh.height = 0.15
	hand.mesh = hand_mesh
	hand.material_override = glove_mat
	hand.position = Vector3(0.0, -0.24, 0.0)
	pivot.add_child(hand)
	return pivot


func _create_foot(pos: Vector3, boot_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	var boot := MeshInstance3D.new()
	var boot_mesh := BoxMesh.new()
	boot_mesh.size = Vector3(0.16, 0.14, 0.26)
	boot.mesh = boot_mesh
	boot.material_override = boot_mat
	boot.position = Vector3(0.0, -0.02, -0.03)
	pivot.add_child(boot)
	return pivot


func _make_mat(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat
