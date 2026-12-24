class_name NuScaleReactor3D
extends Node3D
## Precision-detailed NuScale-inspired Integral PWR SMR 3D visual module supporting three display modes:
## 1. NORMAL (high-segment bolted containment vessel, manway hatch, finned CRDM towers, flanged nozzles),
## 2. CUTAWAY (dual-bank counter-wound copper/stainless helical SG coils, riser, animated control rods & flow),
## 3. ANALYSIS (unobstructed 37-slot baffled CoreGrid + heatmap/3D power bar visualization).

signal view_mode_changed(new_mode: ViewMode)

enum ViewMode {
	NORMAL,
	CUTAWAY,
	ANALYSIS,
}

var current_view_mode: ViewMode = ViewMode.CUTAWAY
var core_grid: CoreGrid

var _normal_shell_group: Node3D
var _cutaway_internals_group: Node3D
var _control_rod_cluster: Node3D
var _cherenkov_ring_mat: StandardMaterial3D
var _cherenkov_light: OmniLight3D
var _flow_bead_mat: StandardMaterial3D
var _pool_water_mat: ShaderMaterial
var _last_cherenkov_boost: float = -1.0
var _flow_beads: Array[Dictionary] = []
var _flow_time: float = 0.0
var _is_operating: bool = false
var _is_warning: bool = false
var _target_rod_insertion: float = 1.0
var _display_power_index: float = 0.0
var _display_flow_index: float = 0.2
var _display_coolant_temp: float = 0.15


func _ready() -> void:
	_pool_water_mat = VisualShaders.get_reactor_pool_water_material()
	_build_reactor_structure()
	set_view_mode(ViewMode.CUTAWAY)


func configure_topology(topology: CoreTopologyDefinition) -> void:
	if core_grid != null:
		core_grid.build_from_topology(topology)


func set_operating_visual(operating: bool, warning: bool = false) -> void:
	_is_operating = operating
	_is_warning = warning
	if _cherenkov_light != null:
		_cherenkov_light.visible = operating or warning
	if _cherenkov_ring_mat != null:
		_cherenkov_ring_mat.emission_enabled = operating or warning
	_set_pool_cherenkov_boost(1.0 if operating else 0.0)


func sync_transient_visuals(rod_insertion: float, power_index: float, flow_index: float, coolant_temp: float) -> void:
	_target_rod_insertion = clampf(rod_insertion, 0.0, 1.0)
	_display_power_index = maxf(0.0, power_index)
	_display_flow_index = clampf(flow_index, 0.1, 1.65)
	_display_coolant_temp = clampf(coolant_temp, 0.15, 2.0)
	_set_pool_cherenkov_boost(clampf(_display_power_index * 0.85, 0.0, 1.35))


func _set_pool_cherenkov_boost(val: float) -> void:
	if _pool_water_mat == null:
		_pool_water_mat = VisualShaders.get_reactor_pool_water_material()
	if _pool_water_mat != null and absf(val - _last_cherenkov_boost) > 0.005:
		_last_cherenkov_boost = val
		_pool_water_mat.set_shader_parameter("cherenkov_boost", val)


func cycle_view_mode() -> ViewMode:
	var next_idx := (int(current_view_mode) + 1) % 3
	set_view_mode(next_idx as ViewMode)
	return current_view_mode


func set_view_mode(mode: ViewMode) -> void:
	current_view_mode = mode
	if _normal_shell_group != null:
		_normal_shell_group.visible = (mode == ViewMode.NORMAL)
	if _cutaway_internals_group != null:
		_cutaway_internals_group.visible = (mode == ViewMode.CUTAWAY)
	if core_grid != null:
		core_grid.set_labels_visible(mode == ViewMode.ANALYSIS)
	view_mode_changed.emit(current_view_mode)


func get_view_mode_translation_key() -> String:
	match current_view_mode:
		ViewMode.NORMAL:
			return "VIEW_NORMAL"
		ViewMode.CUTAWAY:
			return "VIEW_CUTAWAY"
		ViewMode.ANALYSIS:
			return "VIEW_ANALYSIS"
	return "VIEW_NORMAL"


func get_core_focus_world_position() -> Vector3:
	if core_grid != null:
		return core_grid.global_position + Vector3(0.0, 0.65, 0.0)
	return global_position + Vector3(0.0, 1.3, 0.0)


func get_interactable_kind() -> StringName:
	return &"REACTOR_CORE"


func _process(delta: float) -> void:
	_flow_time += delta

	if _control_rod_cluster != null:
		var target_y := lerpf(2.92, 1.85, _target_rod_insertion)
		_control_rod_cluster.position.y = lerpf(_control_rod_cluster.position.y, target_y, clampf(delta * 7.0, 0.0, 1.0))

	if _cherenkov_light != null and _cherenkov_light.visible:
		var pulse := sin(_flow_time * (8.0 if _is_warning else 3.2)) * 0.4
		if _is_warning:
			_cherenkov_light.light_color = Color(1.0, 0.28, 0.18, 1.0)
			_cherenkov_light.light_energy = 2.8 + pulse * 1.2
			_cherenkov_ring_mat.emission = Color(1.0, 0.24, 0.16, 1.0)
			_cherenkov_ring_mat.emission_energy_multiplier = 2.2 + pulse
		else:
			_cherenkov_light.light_color = Color(0.16, 0.76, 1.0, 1.0)
			_cherenkov_light.light_energy = clampf(0.7 + _display_power_index * 1.9 + pulse * 0.25, 0.4, 3.4)
			_cherenkov_ring_mat.emission = Color(0.12, 0.70, 1.0, 1.0)
			_cherenkov_ring_mat.emission_energy_multiplier = clampf(0.7 + _display_power_index * 1.5, 0.5, 2.6)

	if _cutaway_internals_group == null or not _cutaway_internals_group.visible:
		return

	var speed := clampf(0.24 + _display_flow_index * 0.75, 0.22, 1.45)
	if _flow_bead_mat != null:
		var heat_t := clampf((_display_coolant_temp - 0.15) / 0.95, 0.0, 1.0)
		var bead_col := Color(0.22, 0.86, 1.0, 1.0).lerp(Color(1.0, 0.52, 0.20, 1.0), heat_t)
		_flow_bead_mat.albedo_color = bead_col
		_flow_bead_mat.emission = bead_col

	for bead_info in _flow_beads:
		var node := bead_info["node"] as MeshInstance3D
		var phase := fmod(_flow_time * speed + float(bead_info["offset"]), 1.0)
		var angle := float(bead_info["angle"])
		if phase < 0.5:
			var t := phase * 2.0
			var y := lerpf(1.25, 4.65, t)
			node.position = Vector3(cos(angle) * 0.36, y, sin(angle) * 0.36)
		else:
			var t := (phase - 0.5) * 2.0
			var y := lerpf(4.65, 1.25, t)
			node.position = Vector3(cos(angle) * 1.48, y, sin(angle) * 1.48)


func _build_reactor_structure() -> void:
	# Toned precision metallic albedos so horizontal/curved vessel surfaces never blow out to pure white
	var cnv_mat := _make_mat(Color(0.74, 0.79, 0.85, 1.0), 0.36, 0.32)
	var accent_blue := _make_mat(Color(0.13, 0.42, 0.68, 1.0), 0.34, 0.32)
	var steel_mat := _make_mat(Color(0.42, 0.48, 0.56, 1.0), 0.36, 0.52)
	var dark_steel := _make_mat(Color(0.20, 0.25, 0.32, 1.0), 0.42, 0.46)
	var sg_coil_mat := _make_mat(Color(0.82, 0.54, 0.24, 1.0), 0.28, 0.64)
	var sg_inner_mat := _make_mat(Color(0.60, 0.68, 0.76, 1.0), 0.30, 0.62)

	# Smooth high-segment lower vessel skirt pedestal + seismic support lugs + machined bolted flange
	var pedestal := MeshInstance3D.new()
	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 2.00
	ped_mesh.bottom_radius = 2.14
	ped_mesh.height = 0.72
	ped_mesh.radial_segments = 44
	pedestal.mesh = ped_mesh
	pedestal.material_override = dark_steel
	pedestal.position = Vector3(0.0, 0.36, 0.0)
	add_child(pedestal)

	var lug_mesh := BoxMesh.new()
	lug_mesh.size = Vector3(0.32, 0.52, 0.44)
	for i in range(4):
		var a := float(i) * (TAU / 4.0) + deg_to_rad(45.0)
		var lug := MeshInstance3D.new()
		lug.mesh = lug_mesh
		lug.material_override = steel_mat
		lug.position = Vector3(cos(a) * 2.12, 0.28, sin(a) * 2.12)
		lug.rotation.y = -a
		add_child(lug)

	var flange_ring := MeshInstance3D.new()
	var fl_mesh := CylinderMesh.new()
	fl_mesh.top_radius = 2.12
	fl_mesh.bottom_radius = 2.12
	fl_mesh.height = 0.15
	fl_mesh.radial_segments = 44
	flange_ring.mesh = fl_mesh
	flange_ring.material_override = steel_mat
	flange_ring.position = Vector3(0.0, 0.68, 0.0)
	add_child(flange_ring)

	# 20 dark-chrome stud bolts around the lower vessel flange
	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.048
	bolt_mesh.bottom_radius = 0.048
	bolt_mesh.height = 0.11
	bolt_mesh.radial_segments = 8
	for i in range(20):
		var a := float(i) * (TAU / 20.0)
		var bolt := MeshInstance3D.new()
		bolt.mesh = bolt_mesh
		bolt.material_override = dark_steel
		bolt.position = Vector3(cos(a) * 1.99, 0.78, sin(a) * 1.99)
		add_child(bolt)

	# Smooth inner Cherenkov operational glow ring
	_cherenkov_ring_mat = _make_mat(Color(0.14, 0.56, 0.82, 1.0), 0.25, 0.25)
	_cherenkov_ring_mat.emission = Color(0.12, 0.70, 1.0, 1.0)
	_cherenkov_ring_mat.emission_enabled = false

	var barrel_ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.75
	ring_mesh.outer_radius = 1.90
	ring_mesh.rings = 44
	ring_mesh.ring_segments = 16
	barrel_ring.mesh = ring_mesh
	barrel_ring.material_override = _cherenkov_ring_mat
	barrel_ring.position = Vector3(0.0, 0.76, 0.0)
	add_child(barrel_ring)

	_cherenkov_light = OmniLight3D.new()
	_cherenkov_light.light_color = Color(0.18, 0.78, 1.0, 1.0)
	_cherenkov_light.light_energy = 2.2
	_cherenkov_light.omni_range = 6.2
	_cherenkov_light.shadow_enabled = false
	_cherenkov_light.position = Vector3(0.0, 1.65, 0.0)
	_cherenkov_light.visible = false
	add_child(_cherenkov_light)

	# CoreGrid mounted cleanly at lower core plane
	core_grid = CoreGrid.new()
	core_grid.name = "CoreGrid"
	core_grid.position = Vector3(0.0, 0.75, 0.0)
	add_child(core_grid)

	# Vessel physical collider (Layer 1)
	var vessel_body := StaticBody3D.new()
	vessel_body.name = "VesselCollision"
	vessel_body.collision_layer = 1
	vessel_body.collision_mask = 0
	var vcol := CollisionShape3D.new()
	var vshape := CylinderShape3D.new()
	vshape.radius = 2.08
	vshape.height = 5.6
	vcol.shape = vshape
	vcol.position = Vector3(0.0, 2.8, 0.0)
	vessel_body.add_child(vcol)
	add_child(vessel_body)

	# Refueling Bridge Proximity Trigger (Layer 3 -> bit 4)
	var bridge_area := Area3D.new()
	bridge_area.name = "CoreRefuelTrigger"
	bridge_area.collision_layer = 4
	bridge_area.collision_mask = 0
	bridge_area.set_meta("interactable_owner", self)
	var bcol := CollisionShape3D.new()
	var bshape := BoxShape3D.new()
	bshape.size = Vector3(2.4, 2.2, 3.8)
	bcol.shape = bshape
	bcol.position = Vector3(-2.6, 1.1, 0.0)
	bridge_area.add_child(bcol)
	add_child(bridge_area)

	# --- 1. NORMAL MODE GROUP: Smooth Integral Containment Vessel + Manway + Finned CRDM + Flanged Piping ---
	_normal_shell_group = Node3D.new()
	_normal_shell_group.name = "NormalShellGroup"
	add_child(_normal_shell_group)

	var cyl_mesh := CylinderMesh.new()
	cyl_mesh.top_radius = 2.04
	cyl_mesh.bottom_radius = 2.04
	cyl_mesh.height = 4.6
	cyl_mesh.radial_segments = 44

	var cnv_cyl := MeshInstance3D.new()
	cnv_cyl.mesh = cyl_mesh
	cnv_cyl.material_override = cnv_mat
	cnv_cyl.position = Vector3(0.0, 3.0, 0.0)
	_normal_shell_group.add_child(cnv_cyl)

	for y_ring: float in [1.7, 3.0, 4.35, 5.24]:
		var girth := MeshInstance3D.new()
		var gmesh := CylinderMesh.new()
		gmesh.top_radius = 2.09
		gmesh.bottom_radius = 2.09
		gmesh.height = 0.14
		gmesh.radial_segments = 44
		girth.mesh = gmesh
		girth.material_override = steel_mat
		girth.position = Vector3(0.0, y_ring, 0.0)
		_normal_shell_group.add_child(girth)

	var cnv_band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 2.07
	band_mesh.bottom_radius = 2.07
	band_mesh.height = 0.64
	band_mesh.radial_segments = 44
	cnv_band.mesh = band_mesh
	cnv_band.material_override = accent_blue
	cnv_band.position = Vector3(0.0, 3.68, 0.0)
	_normal_shell_group.add_child(cnv_band)

	# Bolted inspection manway hatch on front of containment shell
	var manway := MeshInstance3D.new()
	var mw_mesh := CylinderMesh.new()
	mw_mesh.top_radius = 0.42
	mw_mesh.bottom_radius = 0.46
	mw_mesh.height = 0.24
	mw_mesh.radial_segments = 24
	manway.mesh = mw_mesh
	manway.material_override = dark_steel
	manway.rotation.x = deg_to_rad(90.0)
	manway.position = Vector3(0.0, 2.38, 2.02)
	_normal_shell_group.add_child(manway)

	var dome := MeshInstance3D.new()
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 2.04
	dome_mesh.height = 1.95
	dome_mesh.is_hemisphere = true
	dome_mesh.radial_segments = 44
	dome_mesh.rings = 20
	dome.mesh = dome_mesh
	dome.material_override = cnv_mat
	dome.position = Vector3(0.0, 5.28, 0.0)
	_normal_shell_group.add_child(dome)

	# Stepped CRDM cluster drive towers on top head
	var crdm_mesh := CylinderMesh.new()
	crdm_mesh.top_radius = 0.10
	crdm_mesh.bottom_radius = 0.12
	crdm_mesh.height = 0.85
	crdm_mesh.radial_segments = 16
	var crdm_cap := CylinderMesh.new()
	crdm_cap.top_radius = 0.15
	crdm_cap.bottom_radius = 0.15
	crdm_cap.height = 0.10
	crdm_cap.radial_segments = 16
	for offset in [Vector2(0, 0), Vector2(0.36, 0), Vector2(-0.36, 0), Vector2(0, 0.36), Vector2(0, -0.36), Vector2(0.26, 0.26), Vector2(-0.26, -0.26)]:
		var crdm := MeshInstance3D.new()
		crdm.mesh = crdm_mesh
		crdm.material_override = dark_steel
		crdm.position = Vector3(offset.x, 6.50, offset.y)
		_normal_shell_group.add_child(crdm)

		var cap := MeshInstance3D.new()
		cap.mesh = crdm_cap
		cap.material_override = accent_blue
		cap.position = Vector3(offset.x, 6.94, offset.y)
		_normal_shell_group.add_child(cap)

	# Flanged side steam & feedwater outlet nozzles
	var pipe_mesh := CylinderMesh.new()
	pipe_mesh.top_radius = 0.15
	pipe_mesh.bottom_radius = 0.15
	pipe_mesh.height = 1.2
	pipe_mesh.radial_segments = 20
	var pipe_flange := CylinderMesh.new()
	pipe_flange.top_radius = 0.25
	pipe_flange.bottom_radius = 0.25
	pipe_flange.height = 0.08
	pipe_flange.radial_segments = 20
	for side: float in [-1.0, 1.0]:
		var pipe := MeshInstance3D.new()
		pipe.mesh = pipe_mesh
		pipe.material_override = sg_coil_mat
		pipe.rotation.z = deg_to_rad(90.0)
		pipe.position = Vector3(side * 2.25, 4.65, 0.0)
		_normal_shell_group.add_child(pipe)

		var pfl := MeshInstance3D.new()
		pfl.mesh = pipe_flange
		pfl.material_override = dark_steel
		pfl.rotation.z = deg_to_rad(90.0)
		pfl.position = Vector3(side * 2.82, 4.65, 0.0)
		_normal_shell_group.add_child(pfl)

	# --- 2. CUTAWAY MODE GROUP: Glass Containment Shell + Riser + Dual-Bank Helical SG + Flow ---
	_cutaway_internals_group = Node3D.new()
	_cutaway_internals_group.name = "CutawayInternalsGroup"
	add_child(_cutaway_internals_group)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.86, 0.96, 0.14)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.10
	var glass_cyl := MeshInstance3D.new()
	glass_cyl.mesh = cyl_mesh
	glass_cyl.material_override = glass_mat
	glass_cyl.position = Vector3(0.0, 3.0, 0.0)
	_cutaway_internals_group.add_child(glass_cyl)

	var top_rim := MeshInstance3D.new()
	var top_rim_mesh := TorusMesh.new()
	top_rim_mesh.inner_radius = 1.92
	top_rim_mesh.outer_radius = 2.08
	top_rim_mesh.rings = 44
	top_rim_mesh.ring_segments = 16
	top_rim.mesh = top_rim_mesh
	top_rim.material_override = accent_blue
	top_rim.position = Vector3(0.0, 5.28, 0.0)
	_cutaway_internals_group.add_child(top_rim)

	# Central natural-circulation riser column with upper diffuser bell
	var riser := MeshInstance3D.new()
	var riser_mesh := CylinderMesh.new()
	riser_mesh.top_radius = 0.62
	riser_mesh.bottom_radius = 0.74
	riser_mesh.height = 2.55
	riser_mesh.radial_segments = 32
	riser.mesh = riser_mesh
	riser.material_override = steel_mat
	riser.position = Vector3(0.0, 3.48, 0.0)
	_cutaway_internals_group.add_child(riser)

	# Dual-bank counter-tilted helical-coil steam generator bundles (outer copper + inner stainless)
	var outer_coil_mesh := TorusMesh.new()
	outer_coil_mesh.inner_radius = 1.16
	outer_coil_mesh.outer_radius = 1.32
	outer_coil_mesh.rings = 36
	outer_coil_mesh.ring_segments = 14

	var inner_coil_mesh := TorusMesh.new()
	inner_coil_mesh.inner_radius = 0.90
	inner_coil_mesh.outer_radius = 1.04
	inner_coil_mesh.rings = 32
	inner_coil_mesh.ring_segments = 12

	for i in range(8):
		var cy := 2.34 + float(i) * 0.31
		var o_coil := MeshInstance3D.new()
		o_coil.mesh = outer_coil_mesh
		o_coil.material_override = sg_coil_mat
		o_coil.position = Vector3(0.0, cy, 0.0)
		o_coil.rotation.z = deg_to_rad(3.5)
		_cutaway_internals_group.add_child(o_coil)

		var i_coil := MeshInstance3D.new()
		i_coil.mesh = inner_coil_mesh
		i_coil.material_override = sg_inner_mat
		i_coil.position = Vector3(0.0, cy + 0.14, 0.0)
		i_coil.rotation.z = deg_to_rad(-3.5)
		_cutaway_internals_group.add_child(i_coil)

	var header_pipe := CylinderMesh.new()
	header_pipe.top_radius = 0.075
	header_pipe.bottom_radius = 0.075
	header_pipe.height = 2.55
	header_pipe.radial_segments = 14
	for side_x: float in [-1.26, 1.26]:
		var manifold := MeshInstance3D.new()
		manifold.mesh = header_pipe
		manifold.material_override = dark_steel
		manifold.position = Vector3(side_x, 3.48, 0.0)
		_cutaway_internals_group.add_child(manifold)

	# Structural cutaway guide ribs framing the glass containment wall
	var rib_mesh := BoxMesh.new()
	rib_mesh.size = Vector3(0.09, 4.55, 0.14)
	for angle_deg: float in [45.0, 135.0, 225.0, 315.0]:
		var rad := deg_to_rad(angle_deg)
		var rib := MeshInstance3D.new()
		rib.mesh = rib_mesh
		rib.material_override = dark_steel
		rib.position = Vector3(cos(rad) * 2.03, 3.0, sin(rad) * 2.03)
		rib.rotation.y = -rad + deg_to_rad(90.0)
		_cutaway_internals_group.add_child(rib)

	# Animated 3D Control Rod Cluster (visible in Cutaway mode, drops on SCRAM)
	_control_rod_cluster = Node3D.new()
	_control_rod_cluster.name = "ControlRodCluster"
	_control_rod_cluster.position = Vector3(0.0, 1.85, 0.0)
	_cutaway_internals_group.add_child(_control_rod_cluster)

	var rod_mat := _make_mat(Color(0.16, 0.20, 0.26, 1.0), 0.34, 0.68)
	var rod_cap_mat := _make_mat(Color(0.88, 0.28, 0.22, 1.0), 0.34, 0.22)
	var rod_cyl := CylinderMesh.new()
	rod_cyl.top_radius = 0.045
	rod_cyl.bottom_radius = 0.045
	rod_cyl.height = 1.65
	rod_cyl.radial_segments = 12
	for r_off in [Vector2(0, 0), Vector2(0.42, 0), Vector2(-0.42, 0), Vector2(0, 0.42), Vector2(0, -0.42)]:
		var rmesh := MeshInstance3D.new()
		rmesh.mesh = rod_cyl
		rmesh.material_override = rod_mat
		rmesh.position = Vector3(r_off.x, 0.0, r_off.y)
		_control_rod_cluster.add_child(rmesh)
	var spider := MeshInstance3D.new()
	var sp_mesh := CylinderMesh.new()
	sp_mesh.top_radius = 0.56
	sp_mesh.bottom_radius = 0.56
	sp_mesh.height = 0.12
	sp_mesh.radial_segments = 24
	spider.mesh = sp_mesh
	spider.material_override = rod_cap_mat
	spider.position = Vector3(0.0, 0.84, 0.0)
	_control_rod_cluster.add_child(spider)

	# Animated natural circulation coolant flow beads
	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.08
	bead_mesh.height = 0.16
	_flow_bead_mat = StandardMaterial3D.new()
	_flow_bead_mat.albedo_color = Color(0.24, 0.86, 1.0, 1.0)
	_flow_bead_mat.emission_enabled = true
	_flow_bead_mat.emission = Color(0.18, 0.78, 1.0, 1.0)
	_flow_bead_mat.emission_energy_multiplier = 0.95

	for i in range(12):
		var bead := MeshInstance3D.new()
		bead.mesh = bead_mesh
		bead.material_override = _flow_bead_mat
		_cutaway_internals_group.add_child(bead)
		_flow_beads.append({
			"node": bead,
			"offset": float(i) / 12.0,
			"angle": float(i) * (TAU / 6.0),
		})


func _make_mat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
