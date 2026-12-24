class_name FuelAssembly
extends Node3D
## Detailed Q-style low-poly fuel assembly using shared meshes & procedural pin-array texture.
## Supports fuel-type identification, heatmap overlay, and smooth lowering animation.

static var _shared_body_mesh: BoxMesh
static var _shared_nozzle_mesh: BoxMesh
static var _shared_rod_mesh: CylinderMesh
static var _shared_collar_mesh: BoxMesh
static var _shared_spacer_mesh: BoxMesh
static var _shared_top_cap_mesh: BoxMesh
static var _shared_handle_mesh: TorusMesh
static var _shared_metal_mat: StandardMaterial3D
static var _shared_pin_cap_mat: StandardMaterial3D

var assembly_id: String = ""
var fuel_definition: FuelDefinition

var _body_mat: StandardMaterial3D
var _collar_mat: StandardMaterial3D
var _is_heatmap_mode: bool = false
var _active_tween: Tween


func _ready() -> void:
	_ensure_shared_resources()
	_build_assembly_mesh()
	if fuel_definition != null:
		apply_fuel_definition(fuel_definition)


func setup(p_assembly_id: String, p_def: FuelDefinition) -> void:
	assembly_id = p_assembly_id
	fuel_definition = p_def
	if is_node_ready():
		apply_fuel_definition(p_def)


func apply_fuel_definition(p_def: FuelDefinition) -> void:
	fuel_definition = p_def
	if fuel_definition == null or _body_mat == null:
		return
	if not _is_heatmap_mode:
		_body_mat.albedo_color = fuel_definition.display_color
		_body_mat.emission_enabled = false
		_collar_mat.albedo_color = fuel_definition.accent_color
		_collar_mat.emission_enabled = false


func set_heatmap_color(color: Color, emissive_strength: float = 0.25) -> void:
	_is_heatmap_mode = true
	if _body_mat != null:
		_body_mat.albedo_color = color
		_body_mat.emission_enabled = emissive_strength > 0.01
		_body_mat.emission = color
		_body_mat.emission_energy_multiplier = emissive_strength
		_collar_mat.albedo_color = color.darkened(0.2)


func clear_heatmap_color() -> void:
	_is_heatmap_mode = false
	if fuel_definition != null:
		apply_fuel_definition(fuel_definition)


func set_carried_mode(carried: bool) -> void:
	scale = Vector3(0.62, 0.62, 0.62) if carried else Vector3.ONE


func play_lower_into_slot(target_local_pos: Vector3, drop_height: float = 1.45, duration: float = 0.34) -> void:
	if _active_tween != null and _active_tween.is_running():
		_active_tween.kill()
	position = target_local_pos + Vector3(0.0, drop_height, 0.0)
	_active_tween = create_tween()
	_active_tween.set_trans(Tween.TRANS_CUBIC)
	_active_tween.set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "position", target_local_pos, duration)


static func _ensure_shared_resources() -> void:
	if _shared_body_mesh != null:
		return
	_shared_body_mesh = BoxMesh.new()
	_shared_body_mesh.size = Vector3(0.26, 1.0, 0.26)

	_shared_nozzle_mesh = BoxMesh.new()
	_shared_nozzle_mesh.size = Vector3(0.32, 0.11, 0.32)

	_shared_collar_mesh = BoxMesh.new()
	_shared_collar_mesh.size = Vector3(0.295, 0.12, 0.295)

	_shared_spacer_mesh = BoxMesh.new()
	_shared_spacer_mesh.size = Vector3(0.295, 0.055, 0.295)

	_shared_top_cap_mesh = BoxMesh.new()
	_shared_top_cap_mesh.size = Vector3(0.26, 0.02, 0.26)

	_shared_rod_mesh = CylinderMesh.new()
	_shared_rod_mesh.top_radius = 0.024
	_shared_rod_mesh.bottom_radius = 0.024
	_shared_rod_mesh.height = 1.02
	_shared_rod_mesh.radial_segments = 6

	_shared_handle_mesh = TorusMesh.new()
	_shared_handle_mesh.inner_radius = 0.065
	_shared_handle_mesh.outer_radius = 0.092
	_shared_handle_mesh.rings = 10
	_shared_handle_mesh.ring_segments = 6

	_shared_metal_mat = StandardMaterial3D.new()
	_shared_metal_mat.albedo_color = Color(0.76, 0.81, 0.86, 1.0)
	_shared_metal_mat.metallic = 0.45
	_shared_metal_mat.roughness = 0.34

	_shared_pin_cap_mat = StandardMaterial3D.new()
	_shared_pin_cap_mat.albedo_texture = ProceduralTextures.get_fuel_top_cap_texture()
	_shared_pin_cap_mat.metallic = 0.35
	_shared_pin_cap_mat.roughness = 0.36


func _build_assembly_mesh() -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.6, 0.7, 0.8, 1.0)
	_body_mat.albedo_texture = ProceduralTextures.get_fuel_pin_grid_texture()
	_body_mat.roughness = 0.38
	_body_mat.metallic = 0.12

	_collar_mat = StandardMaterial3D.new()
	_collar_mat.albedo_color = Color(0.3, 0.38, 0.48, 1.0)
	_collar_mat.roughness = 0.42

	# Bottom tie-plate nozzle
	var bottom := MeshInstance3D.new()
	bottom.mesh = _shared_nozzle_mesh
	bottom.material_override = _shared_metal_mat
	bottom.position = Vector3(0.0, 0.055, 0.0)
	add_child(bottom)

	# Textured multi-pin fuel bundle core
	var body := MeshInstance3D.new()
	body.mesh = _shared_body_mesh
	body.material_override = _body_mat
	body.position = Vector3(0.0, 0.61, 0.0)
	add_child(body)

	# Three metallic horizontal spacer grids
	for y_grid in [0.34, 0.62, 0.90]:
		var spacer := MeshInstance3D.new()
		spacer.mesh = _shared_spacer_mesh
		spacer.material_override = _shared_metal_mat
		spacer.position = Vector3(0.0, y_grid, 0.0)
		add_child(spacer)

	# Four corner stainless guide tubes
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var rod := MeshInstance3D.new()
			rod.mesh = _shared_rod_mesh
			rod.material_override = _shared_metal_mat
			rod.position = Vector3(sx * 0.132, 0.61, sz * 0.132)
			add_child(rod)

	# Identification color collar
	var collar := MeshInstance3D.new()
	collar.mesh = _shared_collar_mesh
	collar.material_override = _collar_mat
	collar.position = Vector3(0.0, 1.12, 0.0)
	add_child(collar)

	# Top nozzle + 5x5 fuel-pin matrix top face + rounded lifting grapple handle
	var top := MeshInstance3D.new()
	top.mesh = _shared_nozzle_mesh
	top.material_override = _shared_metal_mat
	top.position = Vector3(0.0, 1.22, 0.0)
	add_child(top)

	var pin_cap := MeshInstance3D.new()
	pin_cap.mesh = _shared_top_cap_mesh
	pin_cap.material_override = _shared_pin_cap_mat
	pin_cap.position = Vector3(0.0, 1.272, 0.0)
	add_child(pin_cap)

	var handle := MeshInstance3D.new()
	handle.mesh = _shared_handle_mesh
	handle.material_override = _shared_metal_mat
	handle.position = Vector3(0.0, 1.31, 0.0)
	handle.rotation.x = deg_to_rad(90.0)
	add_child(handle)
