class_name FuelStorageRack
extends StaticBody3D
## Industrial nuclear fuel storage rack with unlimited fuel supply, detailed stainless/color structure,
## and a high-contrast framed signboard with deep ink-black bold typography.

const MAX_DISPLAY_BUNDLES: int = 6

@export var fuel_type_id: StringName = &"FUEL_L"

var fuel_definition: FuelDefinition

var _label_3d: Label3D
var _signboard_mesh: MeshInstance3D
var _highlight_ring: MeshInstance3D
var _header_mat: StandardMaterial3D
var _bundle_mat: StandardMaterial3D
var _mini_bundle_nodes: Array[Node3D] = []

static var _shared_mini_body_mesh: BoxMesh
static var _shared_mini_cap_mesh: BoxMesh
static var _shared_mini_spacer_mesh: BoxMesh
static var _shared_sign_quad: QuadMesh
static var _shared_frame_mat: StandardMaterial3D
static var _shared_dark_mat: StandardMaterial3D
static var _shared_ring_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_ensure_shared_rack_resources()
	_build_visuals()


func setup(p_def: FuelDefinition) -> void:
	fuel_definition = p_def
	fuel_type_id = p_def.fuel_type_id if p_def != null else fuel_type_id
	if fuel_definition != null:
		if _header_mat != null:
			_header_mat.albedo_color = fuel_definition.display_color
		if _bundle_mat != null:
			_bundle_mat.albedo_color = fuel_definition.display_color
		if _signboard_mesh != null:
			var plate_tex := ProceduralTextures.get_signboard_plate_texture(fuel_definition.display_color)
			_signboard_mesh.material_override = VisualShaders.create_signboard_plate_material(plate_tex)
	for node in _mini_bundle_nodes:
		node.visible = true
	refresh_label()


func refresh_label() -> void:
	if _label_3d == null:
		return
	_label_3d.font = GameManager.get_bold_font()
	var title := String(fuel_type_id)
	if fuel_definition != null and not fuel_definition.rack_label_key.is_empty():
		title = tr(fuel_definition.rack_label_key)
	elif fuel_definition != null and not fuel_definition.display_name_key.is_empty():
		title = tr(fuel_definition.display_name_key)
	_label_3d.text = title


func set_highlighted(active: bool) -> void:
	if _highlight_ring != null:
		_highlight_ring.visible = active


func get_interactable_kind() -> StringName:
	return &"FUEL_RACK"


static func _ensure_shared_rack_resources() -> void:
	if _shared_mini_body_mesh != null:
		return
	_shared_mini_body_mesh = BoxMesh.new()
	_shared_mini_body_mesh.size = Vector3(0.21, 0.90, 0.21)

	_shared_mini_cap_mesh = BoxMesh.new()
	_shared_mini_cap_mesh.size = Vector3(0.24, 0.08, 0.24)

	_shared_mini_spacer_mesh = BoxMesh.new()
	_shared_mini_spacer_mesh.size = Vector3(0.23, 0.04, 0.23)

	_shared_sign_quad = QuadMesh.new()
	_shared_sign_quad.size = Vector2(2.15, 0.96)

	_shared_frame_mat = StandardMaterial3D.new()
	_shared_frame_mat.albedo_color = Color(0.64, 0.70, 0.77, 1.0)
	_shared_frame_mat.metallic = 0.42
	_shared_frame_mat.roughness = 0.40

	_shared_dark_mat = StandardMaterial3D.new()
	_shared_dark_mat.albedo_color = Color(0.18, 0.23, 0.30, 1.0)
	_shared_dark_mat.metallic = 0.32
	_shared_dark_mat.roughness = 0.48

	_shared_ring_mat = StandardMaterial3D.new()
	_shared_ring_mat.albedo_color = Color(0.18, 0.90, 1.0, 1.0)
	_shared_ring_mat.emission_enabled = true
	_shared_ring_mat.emission = Color(0.16, 0.85, 1.0, 1.0)
	_shared_ring_mat.emission_energy_multiplier = 1.2


func _build_visuals() -> void:
	_header_mat = StandardMaterial3D.new()
	_header_mat.albedo_color = Color(0.4, 0.7, 0.4, 1.0)
	_header_mat.roughness = 0.34
	_header_mat.metallic = 0.15

	_bundle_mat = StandardMaterial3D.new()
	_bundle_mat.albedo_color = Color(0.4, 0.7, 0.4, 1.0)
	_bundle_mat.albedo_texture = ProceduralTextures.get_fuel_pin_grid_texture()
	_bundle_mat.roughness = 0.36
	_bundle_mat.metallic = 0.14

	var col := CollisionShape3D.new()
	var col_shape := BoxShape3D.new()
	col_shape.size = Vector3(1.62, 1.85, 1.26)
	col.shape = col_shape
	col.position = Vector3(0.0, 0.925, 0.0)
	add_child(col)

	# Heavy industrial base skid + diamond-tread deck plate
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(1.64, 0.20, 1.26)
	base.mesh = base_mesh
	base.material_override = _shared_dark_mat
	base.position = Vector3(0.0, 0.10, 0.0)
	add_child(base)

	var deck := MeshInstance3D.new()
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(1.50, 0.04, 1.12)
	deck.mesh = deck_mesh
	deck.material_override = _shared_frame_mat
	deck.position = Vector3(0.0, 0.21, 0.0)
	add_child(deck)

	# Back structural panel + four corner steel posts + dual front safety containment rails
	var back := MeshInstance3D.new()
	var back_mesh := BoxMesh.new()
	back_mesh.size = Vector3(1.52, 1.56, 0.10)
	back.mesh = back_mesh
	back.material_override = _shared_dark_mat
	back.position = Vector3(0.0, 0.98, -0.54)
	add_child(back)

	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.09, 1.56, 0.09)
	for sx: float in [-0.73, 0.73]:
		for sz: float in [-0.52, 0.52]:
			var post := MeshInstance3D.new()
			post.mesh = post_mesh
			post.material_override = _shared_frame_mat
			post.position = Vector3(sx, 0.98, sz)
			add_child(post)

	var sbar_mesh := BoxMesh.new()
	sbar_mesh.size = Vector3(1.50, 0.065, 0.06)
	for y_bar: float in [0.56, 0.96]:
		var safety_bar := MeshInstance3D.new()
		safety_bar.mesh = sbar_mesh
		safety_bar.material_override = _header_mat
		safety_bar.position = Vector3(0.0, y_bar, 0.52)
		add_child(safety_bar)

	# Color-coded top header canopy + dark trim fascia + signboard support mast
	var header := MeshInstance3D.new()
	var header_mesh := BoxMesh.new()
	header_mesh.size = Vector3(1.64, 0.22, 1.22)
	header.mesh = header_mesh
	header.material_override = _header_mat
	header.position = Vector3(0.0, 1.80, 0.0)
	add_child(header)

	var trim := MeshInstance3D.new()
	var trim_mesh := BoxMesh.new()
	trim_mesh.size = Vector3(1.68, 0.07, 1.26)
	trim.mesh = trim_mesh
	trim.material_override = _shared_dark_mat
	trim.position = Vector3(0.0, 1.93, 0.0)
	add_child(trim)

	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.045
	mast_mesh.bottom_radius = 0.055
	mast_mesh.height = 0.42
	mast.mesh = mast_mesh
	mast.material_override = _shared_dark_mat
	mast.position = Vector3(0.0, 2.14, 0.0)
	add_child(mast)

	# High-contrast billboarded signboard backing plate + deep ink-black bold Label3D!
	var sign_pos := Vector3(0.0, 2.58, 0.0)
	_signboard_mesh = MeshInstance3D.new()
	_signboard_mesh.mesh = _shared_sign_quad
	_signboard_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var default_plate := ProceduralTextures.get_signboard_plate_texture(Color(0.25, 0.55, 0.80))
	_signboard_mesh.material_override = VisualShaders.create_signboard_plate_material(default_plate)
	_signboard_mesh.position = sign_pos
	add_child(_signboard_mesh)

	_label_3d = Label3D.new()
	_label_3d.font = GameManager.get_bold_font()
	_label_3d.text = String(fuel_type_id)
	_label_3d.pixel_size = 0.0072
	_label_3d.font_size = 36
	_label_3d.line_spacing = -4.0
	# Deep ink-navy/black bold strokes with thin matching ink outline for maximum contrast on the ivory plate
	_label_3d.modulate = Color(0.04, 0.07, 0.13, 1.0)
	_label_3d.outline_size = 2
	_label_3d.outline_modulate = Color(0.04, 0.07, 0.13, 1.0)
	_label_3d.shaded = false
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.offset = Vector2(0.0, -7.0)
	_label_3d.position = sign_pos
	add_child(_label_3d)

	# 6 persistent detailed mini fuel assemblies (always stocked for unlimited supply)
	var mini_root := Node3D.new()
	mini_root.position = Vector3(0.0, 0.23, 0.02)
	add_child(mini_root)
	_mini_bundle_nodes.clear()

	for i in range(MAX_DISPLAY_BUNDLES):
		var col_i := i % 3
		var row_i := i / 3
		var holder := Node3D.new()
		holder.position = Vector3(float(col_i - 1) * 0.42, 0.0, (float(row_i) - 0.5) * 0.38)
		mini_root.add_child(holder)

		var b_base := MeshInstance3D.new()
		b_base.mesh = _shared_mini_cap_mesh
		b_base.material_override = _shared_dark_mat
		b_base.position = Vector3(0.0, 0.04, 0.0)
		holder.add_child(b_base)

		var b_body := MeshInstance3D.new()
		b_body.mesh = _shared_mini_body_mesh
		b_body.material_override = _bundle_mat
		b_body.position = Vector3(0.0, 0.49, 0.0)
		holder.add_child(b_body)

		for sy: float in [0.32, 0.66]:
			var b_sp := MeshInstance3D.new()
			b_sp.mesh = _shared_mini_spacer_mesh
			b_sp.material_override = _shared_frame_mat
			b_sp.position = Vector3(0.0, sy, 0.0)
			holder.add_child(b_sp)

		var b_cap := MeshInstance3D.new()
		b_cap.mesh = _shared_mini_cap_mesh
		b_cap.material_override = _shared_frame_mat
		b_cap.position = Vector3(0.0, 0.96, 0.0)
		holder.add_child(b_cap)

		_mini_bundle_nodes.append(holder)

	# Floor highlight ring when player is near
	_highlight_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.92
	ring_mesh.outer_radius = 1.06
	ring_mesh.rings = 28
	ring_mesh.ring_segments = 12
	_highlight_ring.mesh = ring_mesh
	_highlight_ring.material_override = _shared_ring_mat
	_highlight_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_highlight_ring.position = Vector3(0.0, 0.04, 0.18)
	_highlight_ring.visible = false
	add_child(_highlight_ring)

	# Proximity interaction trigger (Layer 3 -> bit 4)
	var area := Area3D.new()
	area.name = "InteractTrigger"
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("interactable_owner", self)
	var area_col := CollisionShape3D.new()
	var area_shape := BoxShape3D.new()
	area_shape.size = Vector3(1.95, 1.8, 2.25)
	area_col.shape = area_shape
	area_col.position = Vector3(0.0, 0.9, 0.48)
	area.add_child(area_col)
	add_child(area)
