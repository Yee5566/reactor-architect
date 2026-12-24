class_name PowerPlantWorld
extends Node3D
## Refined Q-style Industrial Nuclear Plant environment with balanced GL Compatibility lighting,
## beveled cleanroom tile & wall panel textures, H-beam steel columns, overhead dual-girder gantry crane,
## stainless-lined reactor pool with underwater lights, multi-stage turbine-generator hall, and high-contrast signboards.

var storage_racks: Dictionary = {} ## fuel_type_id (StringName) -> FuelStorageRack
var control_console: ControlConsole
var reactor_mount: Node3D
var player_spawn: Marker3D

var _zone_labels: Array[Dictionary] = []


func _ready() -> void:
	_build_environment_and_lights()
	_build_floor_and_zones()
	_build_perimeter_walls_and_windows()
	_build_fuel_handling_crane_and_props()
	_build_reactor_pool_surround()
	_build_control_room_enclosure()

	reactor_mount = Node3D.new()
	reactor_mount.name = "ReactorMount"
	reactor_mount.position = Vector3(3.2, 0.0, 0.0)
	add_child(reactor_mount)

	player_spawn = Marker3D.new()
	player_spawn.name = "PlayerSpawn"
	player_spawn.position = Vector3(-4.2, 0.1, 3.2)
	add_child(player_spawn)

	control_console = ControlConsole.new()
	control_console.name = "ControlConsole"
	control_console.position = Vector3(10.0, 0.0, -5.8)
	control_console.rotation.y = deg_to_rad(-28.0)
	add_child(control_console)


func build_storage_racks(fuel_defs: Array[FuelDefinition]) -> void:
	for r in storage_racks.values():
		if is_instance_valid(r):
			r.queue_free()
	storage_racks.clear()

	var count := fuel_defs.size()
	var spacing := 2.52
	var start_z := -((float(count) - 1.0) * spacing) * 0.5
	for i in range(count):
		var fdef := fuel_defs[i]
		var rack := FuelStorageRack.new()
		rack.name = "Rack_%s" % String(fdef.fuel_type_id)
		rack.position = Vector3(-10.2, 0.0, start_z + float(i) * spacing)
		rack.rotation.y = deg_to_rad(90.0)
		add_child(rack)
		rack.setup(fdef)
		storage_racks[fdef.fuel_type_id] = rack


func refresh_locale() -> void:
	var bold_font := GameManager.get_bold_font()
	for entry in _zone_labels:
		var lbl := entry["label"] as Label3D
		if is_instance_valid(lbl):
			lbl.font = bold_font
			lbl.text = tr(entry["key"])
	for r in storage_racks.values():
		var rack := r as FuelStorageRack
		if is_instance_valid(rack):
			rack.refresh_label()
	if is_instance_valid(control_console):
		control_console.refresh_locale()


func _build_environment_and_lights() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.26, 0.44, 1.0)
	sky_mat.sky_horizon_color = Color(0.38, 0.58, 0.72, 1.0)
	sky_mat.ground_horizon_color = Color(0.24, 0.34, 0.42, 1.0)
	sky_mat.ground_bottom_color = Color(0.10, 0.16, 0.22, 1.0)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.56, 0.70, 1.0)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	# Cherenkov-lab grade: emissive pool / guides / beacons actually bloom
	# (Compatibility uses its simplified glow; levels/strength are unavailable there).
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.82
	# Gentle depth haze so the far wall recedes instead of reading as a flat backdrop.
	env.fog_enabled = true
	env.fog_light_color = Color(0.30, 0.44, 0.56, 1.0)
	env.fog_density = 0.006
	env.fog_sky_affect = 0.35
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.14
	world_env.environment = env
	add_child(world_env)

	# Calibrated primary directional key light (prevents GL Compatibility highlight clipping)
	var sun := DirectionalLight3D.new()
	sun.name = "KeySunLight"
	sun.light_color = Color(1.0, 0.96, 0.90, 1.0)
	sun.light_energy = 0.74
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	add_child(sun)

	# Cool sky rim fill light (no shadow cost)
	var fill := DirectionalLight3D.new()
	fill.name = "RimFillLight"
	fill.light_color = Color(0.68, 0.82, 0.98, 1.0)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-30.0, 144.0, 0.0)
	add_child(fill)

	# Subtle underwater aqua pool light + warm Control Room interior accent light (shadow-free for 60 FPS WebGL)
	var pool_light := OmniLight3D.new()
	pool_light.name = "PoolUnderwaterAccent"
	pool_light.light_color = Color(0.16, 0.72, 0.96, 1.0)
	pool_light.light_energy = 0.95
	pool_light.omni_range = 5.4
	pool_light.shadow_enabled = false
	pool_light.position = Vector3(3.2, 0.42, 0.0)
	add_child(pool_light)

	var ctrl_light := OmniLight3D.new()
	ctrl_light.name = "ControlRoomAccent"
	ctrl_light.light_color = Color(1.0, 0.92, 0.78, 1.0)
	ctrl_light.light_energy = 0.55
	ctrl_light.omni_range = 5.8
	ctrl_light.shadow_enabled = false
	ctrl_light.position = Vector3(10.2, 2.8, -6.2)
	add_child(ctrl_light)


func _build_floor_and_zones() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "PlantFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	add_child(floor_body)

	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(28.0, 0.4, 20.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_col)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = ProceduralTextures.get_floor_tile_texture(
		Color(0.42, 0.47, 0.54, 1.0),
		Color(0.28, 0.33, 0.39, 1.0)
	)
	floor_mat.uv1_scale = Vector3(14.0, 10.0, 1.0)
	floor_mat.roughness = 0.72

	var floor_mesh_inst := MeshInstance3D.new()
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(28.0, 0.4, 20.0)
	floor_mesh_inst.mesh = floor_mesh
	floor_mesh_inst.material_override = floor_mat
	floor_mesh_inst.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_mesh_inst)

	# Grounded industrial epoxy zone pads (rich contrast, zero highlight washout)
	_add_tiled_pad(Vector3(-9.2, 0.015, 0.0), Vector3(6.2, 0.03, 14.8), Color(0.24, 0.40, 0.38, 1.0), Vector3(4, 9, 1))
	_add_tiled_pad(Vector3(-3.8, 0.015, 0.0), Vector3(4.2, 0.03, 14.8), Color(0.42, 0.38, 0.29, 1.0), Vector3(3, 9, 1))
	_add_tiled_pad(Vector3(3.2, 0.015, 0.0), Vector3(9.4, 0.03, 14.8), Color(0.25, 0.37, 0.48, 1.0), Vector3(6, 9, 1))
	_add_tiled_pad(Vector3(10.2, 0.015, -5.5), Vector3(5.2, 0.03, 6.4), Color(0.28, 0.33, 0.46, 1.0), Vector3(4, 4, 1))

	# Recessed metallic trim borders framing zones
	var trim_mat := _make_mat(Color(0.22, 0.27, 0.33, 1.0), 0.45, 0.4)
	_add_visual_box(Vector3(-9.2, 0.022, -7.42), Vector3(6.3, 0.02, 0.12), trim_mat, false)
	_add_visual_box(Vector3(-9.2, 0.022, 7.42), Vector3(6.3, 0.02, 0.12), trim_mat, false)

	# Hazard safety border strips separating Fuel Handling lane & Reactor Pool perimeter
	var hazard_mat := StandardMaterial3D.new()
	hazard_mat.albedo_texture = ProceduralTextures.get_hazard_stripe_texture()
	hazard_mat.uv1_scale = Vector3(1.0, 18.0, 1.0)
	hazard_mat.roughness = 0.55
	_add_visual_box(Vector3(-6.05, 0.025, 0.0), Vector3(0.30, 0.02, 14.8), hazard_mat, false)
	_add_visual_box(Vector3(-1.65, 0.025, 0.0), Vector3(0.30, 0.02, 14.8), hazard_mat, false)

	# Glowing floor guide chevrons leading Storage -> Refueling Bridge -> Control Room
	var guide_mat := StandardMaterial3D.new()
	guide_mat.albedo_color = Color(0.18, 0.76, 0.96, 1.0)
	guide_mat.emission_enabled = true
	guide_mat.emission = Color(0.12, 0.64, 0.88, 1.0)
	guide_mat.emission_energy_multiplier = 1.25
	for gx: float in [-7.2, -5.0, -2.8, -0.7]:
		_add_visual_box(Vector3(gx, 0.028, 0.0), Vector3(0.46, 0.016, 0.14), guide_mat, false)
	for gz: float in [-1.4, -3.0, -4.5]:
		_add_visual_box(Vector3(6.2, 0.028, gz), Vector3(0.14, 0.016, 0.46), guide_mat, false)

	# High-contrast framed zone signboards
	_add_zone_sign(Vector3(-9.2, 3.85, -7.8), "ZONE_FUEL_STORAGE", Color(0.16, 0.58, 0.34, 1.0))
	_add_zone_sign(Vector3(-3.8, 3.85, -7.8), "ZONE_FUEL_HANDLING", Color(0.84, 0.58, 0.12, 1.0))
	_add_zone_sign(Vector3(3.2, 4.45, -7.8), "ZONE_REACTOR_HALL", Color(0.14, 0.48, 0.80, 1.0))
	_add_zone_sign(Vector3(10.2, 3.75, -8.3), "ZONE_CONTROL_ROOM", Color(0.36, 0.42, 0.84, 1.0))


func _build_perimeter_walls_and_windows() -> void:
	var north_wall_mat := StandardMaterial3D.new()
	north_wall_mat.albedo_texture = ProceduralTextures.get_wall_panel_texture()
	north_wall_mat.uv1_scale = Vector3(7.0, 1.0, 1.0)
	north_wall_mat.roughness = 0.62

	var west_wall_mat := StandardMaterial3D.new()
	west_wall_mat.albedo_texture = ProceduralTextures.get_wall_panel_texture()
	west_wall_mat.uv1_scale = Vector3(5.0, 1.0, 1.0)
	west_wall_mat.roughness = 0.62

	var curb_mat := _make_mat(Color(0.52, 0.58, 0.65, 1.0), 0.62)
	var steel_col_mat := _make_mat(Color(0.28, 0.34, 0.42, 1.0), 0.42, 0.45)
	var dark_trim := _make_mat(Color(0.18, 0.22, 0.28, 1.0), 0.48, 0.35)

	var window_mat := StandardMaterial3D.new()
	window_mat.albedo_color = Color(0.66, 0.86, 0.98, 1.0)
	window_mat.emission_enabled = true
	window_mat.emission = Color(0.54, 0.78, 0.96, 1.0)
	window_mat.emission_energy_multiplier = 0.85

	# North & West paneled cleanroom walls + top cornice beams
	_add_static_box(Vector3(0.0, 2.5, -9.8), Vector3(28.0, 5.0, 0.4), north_wall_mat)
	_add_visual_box(Vector3(0.0, 5.05, -9.65), Vector3(28.2, 0.24, 0.62), steel_col_mat)
	_add_static_box(Vector3(-13.8, 2.5, 0.0), Vector3(0.4, 5.0, 20.0), west_wall_mat)
	_add_visual_box(Vector3(-13.65, 5.05, 0.0), Vector3(0.62, 0.24, 20.2), steel_col_mat)

	# Architectural H-beam steel columns along North & West walls
	for x_col: float in [-12.2, -6.1, 0.0, 6.1, 12.2]:
		_add_h_beam_column(Vector3(x_col, 0.0, -9.42), 5.0, steel_col_mat, dark_trim)
	for z_col: float in [-6.5, 0.0, 6.5]:
		_add_h_beam_column(Vector3(-13.42, 0.0, z_col), 5.0, steel_col_mat, dark_trim, true)

	# Mullioned industrial clerestory windows along North wall
	for x_win: float in [-9.15, -3.05, 3.05]:
		_add_visual_box(Vector3(x_win, 3.45, -9.56), Vector3(4.36, 1.42, 0.14), dark_trim)
		_add_visual_box(Vector3(x_win, 3.45, -9.51), Vector3(4.14, 1.22, 0.08), window_mat, false)
		for mx: float in [-1.38, 0.0, 1.38]:
			_add_visual_box(Vector3(x_win + mx, 3.45, -9.47), Vector3(0.08, 1.26, 0.06), dark_trim, false)

	# North-wall industrial color-coded process piping & valve station (Primary Water + Steam + Cable Tray)
	var water_pipe_mat := _make_mat(Color(0.18, 0.54, 0.82, 1.0), 0.34, 0.45)
	var steam_pipe_mat := _make_mat(Color(0.82, 0.56, 0.26, 1.0), 0.32, 0.55)
	var valve_red_mat := _make_mat(Color(0.86, 0.22, 0.20, 1.0), 0.38, 0.25)

	_add_horizontal_pipe(Vector3(-3.0, 1.55, -9.38), 16.5, 0.09, water_pipe_mat, true)
	_add_horizontal_pipe(Vector3(-3.0, 1.88, -9.38), 16.5, 0.075, steam_pipe_mat, true)
	for vx: float in [-7.5, -1.5, 4.2]:
		_add_visual_box(Vector3(vx, 1.72, -9.44), Vector3(0.10, 0.68, 0.16), dark_trim, false)
		var wheel := MeshInstance3D.new()
		var w_torus := TorusMesh.new()
		w_torus.inner_radius = 0.09
		w_torus.outer_radius = 0.13
		wheel.mesh = w_torus
		wheel.material_override = valve_red_mat
		wheel.rotation.x = deg_to_rad(90.0)
		wheel.position = Vector3(vx, 1.55, -9.24)
		add_child(wheel)

	# Low perimeter safety curbs with dark cap rails on South & East (keeps isometric view completely open)
	_add_static_box(Vector3(0.0, 0.38, 9.8), Vector3(28.0, 0.76, 0.36), curb_mat)
	_add_visual_box(Vector3(0.0, 0.79, 9.8), Vector3(28.08, 0.08, 0.42), dark_trim)
	_add_static_box(Vector3(13.8, 0.38, 0.0), Vector3(0.36, 0.76, 20.0), curb_mat)
	_add_visual_box(Vector3(13.8, 0.79, 0.0), Vector3(0.42, 0.08, 20.08), dark_trim)


func _build_fuel_handling_crane_and_props() -> void:
	var crane_yellow := _make_mat(Color(0.92, 0.70, 0.14, 1.0), 0.36, 0.18)
	var steel_mat := _make_mat(Color(0.30, 0.36, 0.44, 1.0), 0.44, 0.48)
	var dark_steel := _make_mat(Color(0.18, 0.22, 0.28, 1.0), 0.48, 0.40)
	var cone_mat := _make_mat(Color(0.94, 0.40, 0.12, 1.0), 0.40)
	var white_mat := _make_mat(Color(0.92, 0.94, 0.97, 1.0), 0.42)
	var beacon_amber := StandardMaterial3D.new()
	beacon_amber.albedo_color = Color(1.0, 0.68, 0.12, 1.0)
	beacon_amber.emission_enabled = true
	beacon_amber.emission = Color(1.0, 0.62, 0.08, 1.0)
	beacon_amber.emission_energy_multiplier = 1.4

	# Heavy crane support columns with base anchor shoes & knee braces
	for z_pos: float in [-7.6, 7.6]:
		for x_leg: float in [-4.2, 6.8]:
			_add_static_box(Vector3(x_leg, 2.65, z_pos), Vector3(0.38, 5.3, 0.38), steel_mat)
			_add_visual_box(Vector3(x_leg, 0.12, z_pos), Vector3(0.64, 0.24, 0.64), dark_steel)

	# Overhead crane runway rails
	_add_visual_box(Vector3(1.3, 5.30, -7.6), Vector3(11.8, 0.36, 0.38), steel_mat)
	_add_visual_box(Vector3(1.3, 5.30, 7.6), Vector3(11.8, 0.36, 0.38), steel_mat)

	# Dual-girder yellow bridge crane + end-truck carriages + hoist trolley + twin cables + spreader grapple
	var bridge_x := -1.35
	_add_visual_box(Vector3(bridge_x - 0.34, 5.64, 0.0), Vector3(0.32, 0.44, 15.6), crane_yellow)
	_add_visual_box(Vector3(bridge_x + 0.34, 5.64, 0.0), Vector3(0.32, 0.44, 15.6), crane_yellow)
	for z_truck: float in [-7.6, 7.6]:
		_add_visual_box(Vector3(bridge_x, 5.60, z_truck), Vector3(1.42, 0.34, 0.56), dark_steel)

	# Motorized trolley carriage & drum
	var trolley_z := -1.8
	_add_visual_box(Vector3(bridge_x, 5.92, trolley_z), Vector3(1.16, 0.28, 1.12), dark_steel)
	var drum := MeshInstance3D.new()
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.20
	drum_mesh.bottom_radius = 0.20
	drum_mesh.height = 0.72
	drum.mesh = drum_mesh
	drum.material_override = steel_mat
	drum.rotation.z = deg_to_rad(90.0)
	drum.position = Vector3(bridge_x, 5.56, trolley_z)
	add_child(drum)

	var cable_mesh := CylinderMesh.new()
	cable_mesh.top_radius = 0.025
	cable_mesh.bottom_radius = 0.025
	cable_mesh.height = 1.95
	for cx_off: float in [-0.16, 0.16]:
		var cable := MeshInstance3D.new()
		cable.mesh = cable_mesh
		cable.material_override = dark_steel
		cable.position = Vector3(bridge_x + cx_off, 4.42, trolley_z)
		add_child(cable)

	# Refueling mast grapple head + amber warning beacon
	_add_visual_box(Vector3(bridge_x, 3.36, trolley_z), Vector3(0.62, 0.28, 0.62), crane_yellow)
	var grapple := MeshInstance3D.new()
	var grap_mesh := CylinderMesh.new()
	grap_mesh.top_radius = 0.20
	grap_mesh.bottom_radius = 0.26
	grap_mesh.height = 0.34
	grap_mesh.radial_segments = 20
	grapple.mesh = grap_mesh
	grapple.material_override = dark_steel
	grapple.position = Vector3(bridge_x, 3.06, trolley_z)
	add_child(grapple)

	var beacon := MeshInstance3D.new()
	var b_mesh := SphereMesh.new()
	b_mesh.radius = 0.09
	b_mesh.height = 0.18
	beacon.mesh = b_mesh
	beacon.material_override = beacon_amber
	beacon.position = Vector3(bridge_x, 3.56, trolley_z)
	add_child(beacon)

	# Detailed Fuel Inspection & Tool Workbench in Fuel Handling Zone
	_add_static_box(Vector3(-4.0, 0.44, -5.2), Vector3(2.2, 0.88, 1.15), _make_mat(Color(0.26, 0.34, 0.44, 1.0), 0.48, 0.3))
	_add_visual_box(Vector3(-4.0, 0.91, -5.2), Vector3(2.34, 0.08, 1.28), steel_mat)
	# Drawer fronts + tabletop diagnostic laptop/monitor prop
	for dx: float in [-0.62, 0.0, 0.62]:
		_add_visual_box(Vector3(-4.0 + dx, 0.52, -4.60), Vector3(0.52, 0.54, 0.04), crane_yellow)
	_add_visual_box(Vector3(-4.45, 1.08, -5.25), Vector3(0.52, 0.32, 0.06), dark_steel)

	# Safety cones near handling bay
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.04
	cone_mesh.bottom_radius = 0.18
	cone_mesh.height = 0.48
	cone_mesh.radial_segments = 16
	for cpos in [Vector3(-5.5, 0.24, 5.8), Vector3(-2.1, 0.24, 5.8), Vector3(-5.5, 0.24, -6.3)]:
		_add_visual_box(cpos - Vector3(0.0, 0.21, 0.0), Vector3(0.40, 0.05, 0.40), dark_steel, false)
		var cone := MeshInstance3D.new()
		cone.mesh = cone_mesh
		cone.material_override = cone_mat
		cone.position = cpos
		add_child(cone)
		var ring := MeshInstance3D.new()
		var rmesh := CylinderMesh.new()
		rmesh.top_radius = 0.115
		rmesh.bottom_radius = 0.14
		rmesh.height = 0.10
		rmesh.radial_segments = 16
		ring.mesh = rmesh
		ring.material_override = white_mat
		ring.position = cpos + Vector3(0.0, 0.03, 0.0)
		add_child(ring)


func _build_reactor_pool_surround() -> void:
	var concrete_mat := _make_mat(Color(0.50, 0.56, 0.63, 1.0), 0.62)
	var dark_coping_mat := _make_mat(Color(0.22, 0.27, 0.34, 1.0), 0.45, 0.35)
	var stainless_liner_mat := _make_mat(Color(0.36, 0.46, 0.56, 1.0), 0.32, 0.55)
	var rail_mat := _make_mat(Color(0.92, 0.70, 0.14, 1.0), 0.34, 0.15)

	var pool_floor_mat := StandardMaterial3D.new()
	pool_floor_mat.albedo_texture = ProceduralTextures.get_floor_tile_texture(
		Color(0.11, 0.32, 0.46, 1.0),
		Color(0.18, 0.44, 0.60, 1.0)
	)
	pool_floor_mat.uv1_scale = Vector3(7.0, 7.0, 1.0)
	pool_floor_mat.roughness = 0.42

	var tread_mat := StandardMaterial3D.new()
	tread_mat.albedo_texture = ProceduralTextures.get_metal_tread_texture()
	tread_mat.uv1_scale = Vector3(2.0, 4.0, 1.0)
	tread_mat.roughness = 0.40
	tread_mat.metallic = 0.48

	var pool_lamp_mat := StandardMaterial3D.new()
	pool_lamp_mat.albedo_color = Color(0.45, 0.92, 1.0, 1.0)
	pool_lamp_mat.emission_enabled = true
	pool_lamp_mat.emission = Color(0.24, 0.84, 1.0, 1.0)
	pool_lamp_mat.emission_energy_multiplier = 1.25

	var cx := 3.2
	var cz := 0.0

	# Pool coping curb + dark steel inner edge trim + stainless inner liner walls
	_add_static_box(Vector3(cx, 0.30, cz - 3.65), Vector3(7.6, 0.60, 0.48), concrete_mat)
	_add_static_box(Vector3(cx, 0.30, cz + 3.65), Vector3(7.6, 0.60, 0.48), concrete_mat)
	_add_static_box(Vector3(cx + 3.65, 0.30, cz), Vector3(0.48, 0.60, 6.84), concrete_mat)
	_add_static_box(Vector3(cx - 3.65, 0.30, cz - 2.45), Vector3(0.48, 0.60, 2.2), concrete_mat)
	_add_static_box(Vector3(cx - 3.65, 0.30, cz + 2.45), Vector3(0.48, 0.60, 2.2), concrete_mat)

	# Dark inner coping rim & stainless pool liner walls
	_add_visual_box(Vector3(cx, 0.61, cz - 3.45), Vector3(7.0, 0.04, 0.12), dark_coping_mat, false)
	_add_visual_box(Vector3(cx, 0.61, cz + 3.45), Vector3(7.0, 0.04, 0.12), dark_coping_mat, false)
	_add_visual_box(Vector3(cx + 3.45, 0.61, cz), Vector3(0.12, 0.04, 6.8), dark_coping_mat, false)
	_add_visual_box(Vector3(cx, 0.28, cz - 3.39), Vector3(6.8, 0.56, 0.05), stainless_liner_mat, false)
	_add_visual_box(Vector3(cx, 0.28, cz + 3.39), Vector3(6.8, 0.56, 0.05), stainless_liner_mat, false)
	_add_visual_box(Vector3(cx + 3.39, 0.28, cz), Vector3(0.05, 0.56, 6.8), stainless_liner_mat, false)

	# Glowing underwater pool illumination strips
	for lx: float in [cx - 1.8, cx + 1.8]:
		_add_visual_box(Vector3(lx, 0.14, cz - 3.35), Vector3(0.65, 0.10, 0.04), pool_lamp_mat, false)
		_add_visual_box(Vector3(lx, 0.14, cz + 3.35), Vector3(0.65, 0.10, 0.04), pool_lamp_mat, false)

	# Diamond-plate Refueling Bridge + access stair steps + dark side kickplates on West edge
	_add_static_box(Vector3(cx - 2.95, 0.15, cz), Vector3(1.64, 0.30, 2.96), tread_mat)
	_add_visual_box(Vector3(cx - 3.92, 0.08, cz), Vector3(0.42, 0.16, 2.72), tread_mat)
	_add_visual_box(Vector3(cx - 2.95, 0.32, cz - 1.44), Vector3(1.64, 0.08, 0.08), rail_mat)
	_add_visual_box(Vector3(cx - 2.95, 0.32, cz + 1.44), Vector3(1.64, 0.08, 0.08), rail_mat)

	# Two-tier safety railings (top rail + mid rail + vertical stanchions)
	for ry: float in [0.80, 1.12]:
		_add_static_box(Vector3(cx, ry, cz - 3.72), Vector3(7.48, 0.065, 0.065), rail_mat)
		_add_static_box(Vector3(cx, ry, cz + 3.72), Vector3(7.48, 0.065, 0.065), rail_mat)
		_add_static_box(Vector3(cx + 3.72, ry, cz), Vector3(0.065, 0.065, 7.40), rail_mat)
	for px: float in [cx - 3.68, cx - 1.84, cx, cx + 1.84, cx + 3.68]:
		_add_visual_box(Vector3(px, 0.86, cz - 3.72), Vector3(0.075, 0.56, 0.075), rail_mat)
		_add_visual_box(Vector3(px, 0.86, cz + 3.72), Vector3(0.075, 0.56, 0.075), rail_mat)
	for pz: float in [cz - 1.84, cz, cz + 1.84]:
		_add_visual_box(Vector3(cx + 3.72, 0.86, pz), Vector3(0.075, 0.56, 0.075), rail_mat)

	# Cute safety life-preserver ring mounted on South pool railing + radiation monitor kiosk!
	var buoy := MeshInstance3D.new()
	var buoy_mesh := TorusMesh.new()
	buoy_mesh.inner_radius = 0.16
	buoy_mesh.outer_radius = 0.27
	buoy_mesh.rings = 24
	buoy_mesh.ring_segments = 12
	buoy.mesh = buoy_mesh
	buoy.material_override = _make_mat(Color(0.90, 0.24, 0.18, 1.0), 0.38)
	buoy.rotation.x = deg_to_rad(90.0)
	buoy.position = Vector3(cx - 0.9, 0.95, cz + 3.80)
	add_child(buoy)

	# Poolside water-chemistry & radiation monitor pedestal near refueling bridge
	_add_static_box(Vector3(cx - 3.25, 0.58, cz - 2.15), Vector3(0.38, 1.16, 0.34), dark_coping_mat)
	var mon_ok_mat := StandardMaterial3D.new()
	mon_ok_mat.albedo_color = Color(0.22, 0.94, 0.52, 1.0)
	mon_ok_mat.emission_enabled = true
	mon_ok_mat.emission = Color(0.18, 0.86, 0.46, 1.0)
	mon_ok_mat.emission_energy_multiplier = 1.1
	_add_visual_box(Vector3(cx - 3.45, 0.92, cz - 2.15), Vector3(0.04, 0.24, 0.22), mon_ok_mat, false)

	# Submerged ceramic tiled pool bed + animated rippling shader water surface
	_add_visual_box(Vector3(cx, 0.03, cz), Vector3(6.8, 0.04, 6.8), pool_floor_mat, false)
	var water_shader_mat := VisualShaders.get_reactor_pool_water_material()
	_add_visual_box(Vector3(cx, 0.20, cz), Vector3(6.8, 0.06, 6.8), water_shader_mat, false)

	# Detailed Multi-Stage Secondary Turbine-Generator Skid in East Hall
	var steam_pipe_mat := _make_mat(Color(0.84, 0.58, 0.26, 1.0), 0.30, 0.58)
	var turb_casing_mat := _make_mat(Color(0.20, 0.48, 0.72, 1.0), 0.34, 0.42)
	var turb_base_mat := _make_mat(Color(0.28, 0.33, 0.40, 1.0), 0.52, 0.35)
	var gen_mat := _make_mat(Color(0.22, 0.62, 0.48, 1.0), 0.36, 0.30)

	_add_static_box(Vector3(10.6, 0.35, 3.6), Vector3(3.6, 0.70, 6.2), turb_base_mat)
	_add_visual_box(Vector3(10.6, 0.72, 3.6), Vector3(3.2, 0.06, 5.8), stainless_liner_mat)

	# High-Pressure (HP) + Low-Pressure (LP) Turbine stages + coupling shaft
	var hp_cyl := MeshInstance3D.new()
	var hp_mesh := CylinderMesh.new()
	hp_mesh.top_radius = 0.62
	hp_mesh.bottom_radius = 0.72
	hp_mesh.height = 1.15
	hp_mesh.radial_segments = 28
	hp_cyl.mesh = hp_mesh
	hp_cyl.material_override = turb_casing_mat
	hp_cyl.rotation.x = deg_to_rad(90.0)
	hp_cyl.position = Vector3(10.6, 1.32, 1.45)
	add_child(hp_cyl)

	var lp_cyl := MeshInstance3D.new()
	var lp_mesh := CylinderMesh.new()
	lp_mesh.top_radius = 0.92
	lp_mesh.bottom_radius = 1.06
	lp_mesh.height = 1.75
	lp_mesh.radial_segments = 28
	lp_cyl.mesh = lp_mesh
	lp_cyl.material_override = turb_casing_mat
	lp_cyl.rotation.x = deg_to_rad(90.0)
	lp_cyl.position = Vector3(10.6, 1.40, 3.10)
	add_child(lp_cyl)

	# Ribbed Synchronous Generator + Exciter end cap
	_add_visual_box(Vector3(10.6, 1.38, 5.05), Vector3(1.74, 1.36, 1.80), gen_mat)
	for gz_rib: float in [4.45, 4.85, 5.25, 5.65]:
		_add_visual_box(Vector3(10.6, 1.38, gz_rib), Vector3(1.82, 1.42, 0.08), turb_base_mat)

	# Dual steam supply & return headers with flange rings connecting Reactor Pool to Turbine Deck
	_add_horizontal_pipe(Vector3(7.9, 1.28, 1.45), 3.9, 0.14, steam_pipe_mat, true)
	_add_horizontal_pipe(Vector3(7.9, 1.02, 2.45), 3.9, 0.11, stainless_liner_mat, true)


func _build_control_room_enclosure() -> void:
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.62, 0.86, 0.98, 0.24)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08

	var frame_mat := _make_mat(Color(0.22, 0.28, 0.36, 1.0), 0.44, 0.36)
	_add_static_box(Vector3(7.65, 1.22, -6.8), Vector3(0.12, 2.44, 3.6), glass_mat)
	_add_static_box(Vector3(7.65, 2.48, -6.8), Vector3(0.24, 0.18, 3.76), frame_mat)
	_add_static_box(Vector3(7.65, 0.22, -6.8), Vector3(0.24, 0.44, 3.76), frame_mat)
	for gz_post: float in [-8.6, -6.8, -5.0]:
		_add_visual_box(Vector3(7.65, 1.25, gz_post), Vector3(0.20, 2.4, 0.14), frame_mat)

	# Server/Instrumentation rack cabinet beside Mimic Board inside Control Room
	_add_static_box(Vector3(12.6, 1.15, -8.85), Vector3(1.15, 2.30, 0.78), frame_mat)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.24, 0.92, 0.62, 1.0)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.20, 0.88, 0.58, 1.0)
	led_mat.emission_energy_multiplier = 1.1
	for ly: float in [0.85, 1.25, 1.65, 1.95]:
		_add_visual_box(Vector3(12.6, ly, -8.44), Vector3(0.76, 0.06, 0.03), led_mat, false)

	# Glowing Wall-Mounted Nuclear Plant System Mimic Schematic Board inside Control Room
	var mimic_mat := StandardMaterial3D.new()
	mimic_mat.albedo_texture = ProceduralTextures.get_mimic_board_texture()
	mimic_mat.emission_enabled = true
	mimic_mat.emission_texture = ProceduralTextures.get_mimic_board_texture()
	mimic_mat.emission_energy_multiplier = 1.05
	_add_visual_box(Vector3(10.1, 2.42, -9.46), Vector3(3.5, 1.62, 0.12), frame_mat)
	_add_visual_box(Vector3(10.1, 2.42, -9.38), Vector3(3.28, 1.44, 0.03), mimic_mat, false)


func _add_h_beam_column(base_pos: Vector3, height: float, beam_mat: Material, trim_mat: Material, rotate_90: bool = false) -> void:
	var root := Node3D.new()
	root.position = base_pos
	if rotate_90:
		root.rotation.y = deg_to_rad(90.0)
	add_child(root)

	var flange_mesh := BoxMesh.new()
	flange_mesh.size = Vector3(0.42, height, 0.10)
	for fz: float in [-0.16, 0.16]:
		var fl := MeshInstance3D.new()
		fl.mesh = flange_mesh
		fl.material_override = beam_mat
		fl.position = Vector3(0.0, height * 0.5, fz)
		root.add_child(fl)

	var web := MeshInstance3D.new()
	var web_mesh := BoxMesh.new()
	web_mesh.size = Vector3(0.12, height, 0.26)
	web.mesh = web_mesh
	web.material_override = trim_mat
	web.position = Vector3(0.0, height * 0.5, 0.0)
	root.add_child(web)

	var shoe := MeshInstance3D.new()
	var shoe_mesh := BoxMesh.new()
	shoe_mesh.size = Vector3(0.56, 0.16, 0.52)
	shoe.mesh = shoe_mesh
	shoe.material_override = trim_mat
	shoe.position = Vector3(0.0, 0.08, 0.0)
	root.add_child(shoe)


func _add_horizontal_pipe(center_pos: Vector3, length: float, radius: float, mat: Material, along_x: bool = true) -> void:
	var pipe := MeshInstance3D.new()
	var p_mesh := CylinderMesh.new()
	p_mesh.top_radius = radius
	p_mesh.bottom_radius = radius
	p_mesh.height = length
	p_mesh.radial_segments = 16
	pipe.mesh = p_mesh
	pipe.material_override = mat
	if along_x:
		pipe.rotation.z = deg_to_rad(90.0)
	else:
		pipe.rotation.x = deg_to_rad(90.0)
	pipe.position = center_pos
	add_child(pipe)


func _add_tiled_pad(pos: Vector3, sz: Vector3, col: Color, uv_scale: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ProceduralTextures.get_floor_tile_texture(col, col.darkened(0.22))
	mat.uv1_scale = uv_scale
	mat.roughness = 0.72
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	m.mesh = box
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = pos
	add_child(m)


func _add_zone_sign(pos: Vector3, key: String, accent_color: Color) -> void:
	var board := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.45, 0.72)
	board.mesh = quad
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tex := ProceduralTextures.get_signboard_plate_texture(accent_color)
	board.material_override = VisualShaders.create_signboard_plate_material(tex)
	board.position = pos
	add_child(board)

	var lbl := Label3D.new()
	lbl.font = GameManager.get_bold_font()
	lbl.text = tr(key)
	lbl.pixel_size = 0.0085
	lbl.font_size = 38
	lbl.modulate = Color(0.04, 0.07, 0.14, 1.0)
	lbl.outline_size = 2
	lbl.outline_modulate = Color(0.04, 0.07, 0.14, 1.0)
	lbl.shaded = false
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.offset = Vector2(0.0, -5.0)
	lbl.position = pos
	add_child(lbl)
	_zone_labels.append({"label": lbl, "key": key})


func _add_static_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)


func _add_visual_box(pos: Vector3, sz: Vector3, mat: Material, cast_shadows: bool = true) -> void:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	if not cast_shadows:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.position = pos
	add_child(mesh_inst)


func _make_mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
