class_name CoreGrid
extends Node3D
## 3D visualizer and interactive selector for any data-driven CoreTopologyDefinition.
## Features a machined dark-gunmetal Lower Core Support Plate, PWR Core Baffle Former blocks
## around the cruciform core perimeter, bold coordinate labels, and 5 physics display modes.

const SLOT_TOP_Y: float = 0.038
const EMPTY_LABEL_Y: float = 0.085

var topology: CoreTopologyDefinition

var _slot_nodes: Dictionary = {} ## Vector2i -> Dictionary {root, base_mat, highlight, label, area, col, bar, bar_mat}
var _assembly_visuals: Dictionary = {} ## Vector2i -> FuelAssembly
var _highlighted_coord: Vector2i = Vector2i(-1, -1)
var _selected_coord: Vector2i = Vector2i(-1, -1)
var _labels_visible: bool = false

var _shared_base_mesh: BoxMesh
var _shared_socket_rim_mesh: BoxMesh
var _shared_frame_mesh: BoxMesh
var _shared_bar_mesh: BoxMesh
var _shared_empty_slot_shape: BoxShape3D
var _shared_occupied_slot_shape: BoxShape3D
var _shared_highlight_mat: StandardMaterial3D
var _shared_selected_mat: StandardMaterial3D
var _shared_rim_mat: StandardMaterial3D

var _vis_mode: HeatmapRenderer.DisplayMode = HeatmapRenderer.DisplayMode.FUEL_TYPE
var _color_scale: HeatmapRenderer.ColorScale = HeatmapRenderer.ColorScale.VIRIDIS
var _fixed_scale: bool = false
var _last_result: SimulationResult = null


func build_from_topology(p_topology: CoreTopologyDefinition) -> void:
	_clear_all_visuals()
	topology = p_topology
	if topology == null:
		return

	var pad_size := topology.slot_pitch * 0.85
	_shared_base_mesh = BoxMesh.new()
	_shared_base_mesh.size = Vector3(pad_size, 0.075, pad_size)

	_shared_socket_rim_mesh = BoxMesh.new()
	_shared_socket_rim_mesh.size = Vector3(pad_size * 0.96, 0.04, pad_size * 0.96)

	_shared_frame_mesh = BoxMesh.new()
	_shared_frame_mesh.size = Vector3(pad_size * 1.07, 0.055, pad_size * 1.07)

	_shared_bar_mesh = BoxMesh.new()
	_shared_bar_mesh.size = Vector3(pad_size * 0.64, 1.0, pad_size * 0.64)

	_shared_empty_slot_shape = BoxShape3D.new()
	_shared_empty_slot_shape.size = Vector3(pad_size, 0.08, pad_size)

	_shared_occupied_slot_shape = BoxShape3D.new()
	_shared_occupied_slot_shape.size = Vector3(0.30, 1.28, 0.30)

	_shared_highlight_mat = StandardMaterial3D.new()
	_shared_highlight_mat.albedo_color = Color(0.20, 0.96, 1.0, 1.0)
	_shared_highlight_mat.emission_enabled = true
	_shared_highlight_mat.emission = Color(0.18, 0.92, 1.0, 1.0)
	_shared_highlight_mat.emission_energy_multiplier = 1.45

	_shared_selected_mat = StandardMaterial3D.new()
	_shared_selected_mat.albedo_color = Color(1.0, 0.84, 0.24, 1.0)
	_shared_selected_mat.emission_enabled = true
	_shared_selected_mat.emission = Color(0.95, 0.74, 0.16, 1.0)
	_shared_selected_mat.emission_energy_multiplier = 0.95

	_shared_rim_mat = StandardMaterial3D.new()
	_shared_rim_mat.albedo_color = Color(0.28, 0.35, 0.44, 1.0)
	_shared_rim_mat.metallic = 0.52
	_shared_rim_mat.roughness = 0.36

	_build_core_barrel_and_baffle()

	for coord in topology.get_valid_coords():
		_create_slot_visual(coord)


func _build_core_barrel_and_baffle() -> void:
	## Solid machined lower core plate & perimeter baffle blocks so the 37-slot core has razor-sharp contrast.
	var max_dim := float(maxi(topology.cols, topology.rows)) * topology.slot_pitch
	var plate_radius := max_dim * 0.565

	var plate_mat := StandardMaterial3D.new()
	plate_mat.albedo_color = Color(0.14, 0.18, 0.24, 1.0)
	plate_mat.metallic = 0.50
	plate_mat.roughness = 0.42

	var baffle_mat := StandardMaterial3D.new()
	baffle_mat.albedo_color = Color(0.24, 0.30, 0.38, 1.0)
	baffle_mat.metallic = 0.55
	baffle_mat.roughness = 0.35

	var pin_mat := StandardMaterial3D.new()
	pin_mat.albedo_color = Color(0.46, 0.54, 0.62, 1.0)
	pin_mat.metallic = 0.60
	pin_mat.roughness = 0.30

	var core_plate := MeshInstance3D.new()
	core_plate.name = "LowerCorePlate"
	var cp_mesh := CylinderMesh.new()
	cp_mesh.top_radius = plate_radius
	cp_mesh.bottom_radius = plate_radius
	cp_mesh.height = 0.12
	cp_mesh.radial_segments = 48
	core_plate.mesh = cp_mesh
	core_plate.material_override = plate_mat
	core_plate.position = Vector3(0.0, -0.075, 0.0)
	add_child(core_plate)

	# Inner stainless core barrel shroud wall
	var shroud := MeshInstance3D.new()
	var sh_mesh := TorusMesh.new()
	sh_mesh.inner_radius = plate_radius - 0.09
	sh_mesh.outer_radius = plate_radius + 0.04
	sh_mesh.rings = 44
	sh_mesh.ring_segments = 16
	shroud.mesh = sh_mesh
	shroud.material_override = baffle_mat
	shroud.position = Vector3(0.0, 0.06, 0.0)
	add_child(shroud)

	# Machined PWR Core Baffle Former blocks in masked perimeter cells inside the barrel
	var b_size := topology.slot_pitch * 0.90
	var baffle_box := BoxMesh.new()
	baffle_box.size = Vector3(b_size, 0.18, b_size)

	var bolt_cyl := CylinderMesh.new()
	bolt_cyl.top_radius = 0.032
	bolt_cyl.bottom_radius = 0.032
	bolt_cyl.height = 0.05
	bolt_cyl.radial_segments = 10

	for r in range(topology.rows):
		for c in range(topology.cols):
			var coord := Vector2i(c, r)
			if topology.is_valid_slot(coord):
				continue
			var lpos := topology.coord_to_local_position(coord, 0.05)
			if Vector2(lpos.x, lpos.z).length() <= plate_radius * 0.93:
				var blk := MeshInstance3D.new()
				blk.mesh = baffle_box
				blk.material_override = baffle_mat
				blk.position = lpos
				add_child(blk)

				var pin := MeshInstance3D.new()
				pin.mesh = bolt_cyl
				pin.material_override = pin_mat
				pin.position = lpos + Vector3(0.0, 0.10, 0.0)
				add_child(pin)


func sync_slot_visual(coord: Vector2i, record: FuelAssemblyRecord, fuel_def: FuelDefinition, animate_drop: bool = true) -> void:
	if _assembly_visuals.has(coord):
		var old_vis := _assembly_visuals[coord] as FuelAssembly
		if is_instance_valid(old_vis):
			old_vis.queue_free()
		_assembly_visuals.erase(coord)

	if record != null and fuel_def != null and topology != null:
		var vis := FuelAssembly.new()
		vis.name = "Loaded_%s" % record.assembly_id
		vis.setup(record.assembly_id, fuel_def)
		add_child(vis)
		var local_pos := topology.coord_to_local_position(coord, 0.04)
		if animate_drop:
			vis.play_lower_into_slot(local_pos)
		else:
			vis.position = local_pos
		_assembly_visuals[coord] = vis

	_refresh_slot_base_color(coord, record != null)


func apply_visualization(
	result: SimulationResult,
	mode: HeatmapRenderer.DisplayMode,
	scale: HeatmapRenderer.ColorScale,
	fixed_scale: bool,
	thermal_model: ThermalModel = null
) -> void:
	_last_result = result
	_vis_mode = mode
	_color_scale = scale
	_fixed_scale = fixed_scale

	var has_valid := result != null and result.is_valid()

	# Determine scale bounds
	var min_v := 0.0
	var max_v := 2.0 if fixed_scale else 1.0
	if mode == HeatmapRenderer.DisplayMode.TEMPERATURE:
		min_v = ThermalModel.AMBIENT_TEMP
		max_v = 1.65
	elif has_valid and not fixed_scale:
		var source_dict: Dictionary = result.relative_flux if mode == HeatmapRenderer.DisplayMode.RELATIVE_FLUX else result.relative_power
		max_v = 0.01
		for v in source_dict.values():
			if float(v) > max_v:
				max_v = float(v)

	for coord in _slot_nodes.keys():
		var entry: Dictionary = _slot_nodes[coord]
		var base_mat := entry["base_mat"] as StandardMaterial3D
		var bar := entry["bar"] as MeshInstance3D
		var bar_mat := entry["bar_mat"] as StandardMaterial3D
		var lbl := entry["label"] as Label3D
		var has_asm := _assembly_visuals.has(coord)
		var asm: FuelAssembly = _assembly_visuals.get(coord, null) as FuelAssembly

		bar.visible = false
		base_mat.emission_enabled = false

		if mode == HeatmapRenderer.DisplayMode.FUEL_TYPE or (not has_valid and mode != HeatmapRenderer.DisplayMode.TEMPERATURE):
			if is_instance_valid(asm):
				asm.clear_heatmap_color()
			_refresh_slot_base_color(coord, has_asm)
			continue

		if mode == HeatmapRenderer.DisplayMode.TEMPERATURE:
			var pwr := float(result.relative_power.get(coord, 0.0)) if has_valid else 0.0
			var temp_val := thermal_model.get_slot_temperature_proxy(pwr) if thermal_model != null else ThermalModel.AMBIENT_TEMP
			var t := HeatmapRenderer.normalize_value(temp_val, min_v, max_v)
			var col := HeatmapRenderer.sample_color(t, scale)
			if is_instance_valid(asm):
				asm.set_heatmap_color(col, 0.28)
			base_mat.albedo_color = col
			base_mat.emission_enabled = true
			base_mat.emission = col
			base_mat.emission_energy_multiplier = 0.22
			lbl.position.y = 1.44 if has_asm else EMPTY_LABEL_Y
		elif mode == HeatmapRenderer.DisplayMode.RELATIVE_FLUX:
			var flux := float(result.relative_flux.get(coord, 0.0))
			var t := HeatmapRenderer.normalize_value(flux, 0.0, 1.0 if fixed_scale else max_v)
			var col := HeatmapRenderer.sample_color(t, scale)
			if is_instance_valid(asm):
				asm.set_heatmap_color(col, 0.3)
			base_mat.albedo_color = col
			base_mat.emission_enabled = true
			base_mat.emission = col
			base_mat.emission_energy_multiplier = 0.25 if has_asm else 0.16
			lbl.position.y = 1.44 if has_asm else EMPTY_LABEL_Y
		elif mode == HeatmapRenderer.DisplayMode.RELATIVE_POWER:
			var pwr := float(result.relative_power.get(coord, 0.0))
			if pwr > 1e-6:
				var t := HeatmapRenderer.normalize_value(pwr, min_v, max_v)
				var col := HeatmapRenderer.sample_color(t, scale)
				if is_instance_valid(asm):
					asm.set_heatmap_color(col, 0.35)
				base_mat.albedo_color = col
				base_mat.emission_enabled = true
				base_mat.emission = col
				base_mat.emission_energy_multiplier = 0.3
			else:
				if is_instance_valid(asm):
					asm.set_heatmap_color(Color(0.42, 0.46, 0.52, 1.0), 0.0)
				base_mat.albedo_color = Color(0.14, 0.42, 0.58, 1.0) # Water moderator empty slot
			lbl.position.y = 1.44 if has_asm else EMPTY_LABEL_Y
		elif mode == HeatmapRenderer.DisplayMode.POWER_BARS_3D:
			var pwr := float(result.relative_power.get(coord, 0.0))
			if pwr > 1e-6:
				var t := HeatmapRenderer.normalize_value(pwr, min_v, max_v)
				var col := HeatmapRenderer.sample_color(t, scale)
				if is_instance_valid(asm):
					asm.set_heatmap_color(col, 0.22)
				var bar_h := clampf(pwr * 1.15, 0.2, 2.8)
				bar.visible = true
				bar.scale = Vector3(1.0, bar_h, 1.0)
				bar.position.y = 1.32 + bar_h * 0.5
				bar_mat.albedo_color = col
				bar_mat.emission_enabled = true
				bar_mat.emission = col
				bar_mat.emission_energy_multiplier = 0.45
				lbl.position.y = 1.42 + bar_h
			else:
				if is_instance_valid(asm):
					asm.set_heatmap_color(Color(0.42, 0.46, 0.52, 1.0), 0.0)
				base_mat.albedo_color = Color(0.14, 0.42, 0.58, 1.0)
				lbl.position.y = 1.44 if has_asm else EMPTY_LABEL_Y


func set_highlighted_slot(coord: Vector2i) -> void:
	if _highlighted_coord == coord:
		return
	var prev := _highlighted_coord
	_highlighted_coord = coord
	_update_slot_highlight_visual(prev)
	_update_slot_highlight_visual(_highlighted_coord)


func set_selected_slot(coord: Vector2i) -> void:
	var old := _selected_coord
	_selected_coord = coord
	_update_slot_highlight_visual(old)
	_update_slot_highlight_visual(_selected_coord)


func _update_slot_highlight_visual(coord: Vector2i) -> void:
	if not _slot_nodes.has(coord):
		return
	var hl := _slot_nodes[coord]["highlight"] as MeshInstance3D
	if not is_instance_valid(hl):
		return
	if coord == _highlighted_coord:
		hl.material_override = _shared_highlight_mat
		hl.visible = true
	elif coord == _selected_coord:
		hl.material_override = _shared_selected_mat
		hl.visible = true
	else:
		hl.visible = false


func set_labels_visible(show_labels: bool) -> void:
	_labels_visible = show_labels
	for entry in _slot_nodes.values():
		var lbl := entry["label"] as Label3D
		if is_instance_valid(lbl):
			lbl.visible = show_labels


func find_nearest_slot_to_world_pos(world_pos: Vector3, max_dist: float = 4.5, prefer_empty: bool = false, core_state: CoreState = null) -> Vector2i:
	var best_coord := Vector2i(-1, -1)
	var best_dist := max_dist
	for coord in _slot_nodes.keys():
		if prefer_empty and core_state != null and core_state.is_slot_occupied(coord):
			continue
		var slot_root := _slot_nodes[coord]["root"] as Node3D
		var d := slot_root.global_position.distance_to(world_pos)
		if d < best_dist:
			best_dist = d
			best_coord = coord
	return best_coord


func get_slot_world_position(coord: Vector2i) -> Vector3:
	if _slot_nodes.has(coord):
		return (_slot_nodes[coord]["root"] as Node3D).global_position
	return global_position


func pick_slot_from_ray(ray_origin: Vector3, ray_dir: Vector3) -> Vector2i:
	## Exact analytical ray intersection against the CoreGrid slot top plane (local y = SLOT_TOP_Y).
	## Eliminates oblique-camera parallax caused by tall empty-slot collision volumes.
	if topology == null or topology.slot_pitch <= 0.0:
		return Vector2i(-1, -1)
	var xform := global_transform if is_inside_tree() else transform
	var inv_xform := xform.affine_inverse()
	var local_origin := inv_xform * ray_origin
	var local_dir := (inv_xform.basis * ray_dir).normalized()
	if absf(local_dir.y) < 1e-5:
		return Vector2i(-1, -1)
	var t := (SLOT_TOP_Y - local_origin.y) / local_dir.y
	if t <= 0.0:
		return Vector2i(-1, -1)
	var hit_local := local_origin + local_dir * t
	var half_x := (float(topology.cols) - 1.0) * 0.5
	var half_z := (float(topology.rows) - 1.0) * 0.5
	var fx := hit_local.x / topology.slot_pitch + half_x
	var fz := hit_local.z / topology.slot_pitch + half_z
	var col := int(round(fx))
	var row := int(round(fz))
	if absf(fx - float(col)) > 0.5 or absf(fz - float(row)) > 0.5:
		return Vector2i(-1, -1)
	var coord := Vector2i(col, row)
	if topology.is_valid_slot(coord):
		return coord
	return Vector2i(-1, -1)


func _create_slot_visual(coord: Vector2i) -> void:
	var slot_root := Node3D.new()
	slot_root.name = "Slot_%s" % topology.get_slot_label(coord)
	slot_root.position = topology.coord_to_local_position(coord, 0.0)
	add_child(slot_root)

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.14, 0.44, 0.62, 1.0)
	base_mat.roughness = 0.34
	base_mat.metallic = 0.12

	var base_mesh := MeshInstance3D.new()
	base_mesh.mesh = _shared_base_mesh
	base_mesh.material_override = base_mat
	slot_root.add_child(base_mesh)

	var socket_rim := MeshInstance3D.new()
	socket_rim.mesh = _shared_socket_rim_mesh
	socket_rim.material_override = _shared_rim_mat
	socket_rim.position = Vector3(0.0, -0.025, 0.0)
	slot_root.add_child(socket_rim)

	var highlight := MeshInstance3D.new()
	highlight.mesh = _shared_frame_mesh
	highlight.material_override = _shared_highlight_mat
	highlight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	highlight.position = Vector3(0.0, 0.05, 0.0)
	highlight.visible = false
	slot_root.add_child(highlight)

	# 3D Power Column Bar (hidden unless POWER_BARS_3D mode active)
	var bar_mat := StandardMaterial3D.new()
	bar_mat.roughness = 0.25
	var bar := MeshInstance3D.new()
	bar.mesh = _shared_bar_mesh
	bar.material_override = bar_mat
	bar.visible = false
	slot_root.add_child(bar)

	var lbl := Label3D.new()
	lbl.font = GameManager.get_bold_font()
	lbl.text = topology.get_slot_label(coord)
	lbl.pixel_size = 0.0040
	lbl.font_size = 32
	lbl.outline_size = 7
	lbl.modulate = Color(0.97, 0.99, 1.0, 1.0)
	lbl.outline_modulate = Color(0.05, 0.10, 0.18, 1.0)
	lbl.shaded = false
	lbl.render_priority = 2
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, EMPTY_LABEL_Y, 0.0)
	lbl.visible = _labels_visible
	slot_root.add_child(lbl)

	# Raycast pickable area (Layer 4 -> bit 8); starts thin for empty slot, expands only when fuel is loaded
	var area := Area3D.new()
	area.name = "PickArea"
	area.collision_layer = 8
	area.collision_mask = 0
	area.set_meta("slot_coord", coord)
	area.set_meta("core_grid", self)
	var col := CollisionShape3D.new()
	col.shape = _shared_empty_slot_shape
	col.position = Vector3(0.0, 0.0, 0.0)
	area.add_child(col)
	slot_root.add_child(area)

	_slot_nodes[coord] = {
		"root": slot_root,
		"base_mat": base_mat,
		"highlight": highlight,
		"bar": bar,
		"bar_mat": bar_mat,
		"label": lbl,
		"area": area,
		"col": col,
	}


func _refresh_slot_base_color(coord: Vector2i, occupied: bool) -> void:
	if not _slot_nodes.has(coord):
		return
	var mat := _slot_nodes[coord]["base_mat"] as StandardMaterial3D
	if mat != null:
		mat.albedo_color = Color(0.14, 0.28, 0.38, 1.0) if occupied else Color(0.15, 0.45, 0.62, 1.0)
	var col := _slot_nodes[coord].get("col", null) as CollisionShape3D
	if is_instance_valid(col):
		if occupied:
			col.shape = _shared_occupied_slot_shape
			col.position = Vector3(0.0, 0.66, 0.0)
		else:
			col.shape = _shared_empty_slot_shape
			col.position = Vector3(0.0, 0.0, 0.0)
	var lbl := _slot_nodes[coord]["label"] as Label3D
	if is_instance_valid(lbl):
		lbl.position.y = 1.44 if occupied else EMPTY_LABEL_Y


func _clear_all_visuals() -> void:
	for c in get_children():
		c.queue_free()
	_slot_nodes.clear()
	_assembly_visuals.clear()
	_highlighted_coord = Vector2i(-1, -1)
	_selected_coord = Vector2i(-1, -1)
