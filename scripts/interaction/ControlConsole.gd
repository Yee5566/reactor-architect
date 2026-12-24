class_name ControlConsole
extends StaticBody3D
## Interactive Control Room terminal allowing players to open Core Analysis / Control Panel.

var _highlight_ring: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _label_3d: Label3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build_visuals()


func set_highlighted(active: bool) -> void:
	if _highlight_ring != null:
		_highlight_ring.visible = active


func set_alert_color(color: Color) -> void:
	if _beacon_mat != null:
		_beacon_mat.albedo_color = color
		_beacon_mat.emission = color


func refresh_locale() -> void:
	if _label_3d != null:
		_label_3d.font = GameManager.get_bold_font()
		_label_3d.text = tr("ZONE_CONTROL_ROOM")


func get_interactable_kind() -> StringName:
	return &"CONTROL_CONSOLE"


func _build_visuals() -> void:
	var desk_mat := StandardMaterial3D.new()
	desk_mat.albedo_color = Color(0.64, 0.70, 0.77, 1.0)
	desk_mat.roughness = 0.42
	desk_mat.metallic = 0.25

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.22, 0.28, 0.36, 1.0)
	trim_mat.roughness = 0.55

	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color(0.9, 0.98, 1.0, 1.0)
	screen_mat.albedo_texture = ProceduralTextures.get_console_screen_texture()
	screen_mat.emission_enabled = true
	screen_mat.emission_texture = ProceduralTextures.get_console_screen_texture()
	screen_mat.emission_energy_multiplier = 1.15

	var scram_mat := StandardMaterial3D.new()
	scram_mat.albedo_color = Color(0.92, 0.2, 0.2, 1.0)
	scram_mat.roughness = 0.3

	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(0.28, 0.85, 0.45, 1.0)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(0.28, 0.85, 0.45, 1.0)
	_beacon_mat.emission_energy_multiplier = 1.1

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.8, 1.35, 1.1)
	col.shape = shape
	col.position = Vector3(0.0, 0.675, 0.0)
	add_child(col)

	# Console base desk + ergonomic wrap-around side wings + swivel operator chair
	var desk := MeshInstance3D.new()
	var desk_mesh := BoxMesh.new()
	desk_mesh.size = Vector3(2.8, 0.92, 1.05)
	desk.mesh = desk_mesh
	desk.material_override = desk_mat
	desk.position = Vector3(0.0, 0.46, 0.0)
	add_child(desk)

	for wing_s: float in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(0.65, 0.90, 0.85)
		wing.mesh = wmesh
		wing.material_override = desk_mat
		wing.position = Vector3(wing_s * 1.48, 0.45, 0.32)
		wing.rotation.y = deg_to_rad(-wing_s * 26.0)
		add_child(wing)

	# Ergonomic Q-style swivel chair
	var chair_seat := MeshInstance3D.new()
	var cseat_mesh := CylinderMesh.new()
	cseat_mesh.top_radius = 0.28
	cseat_mesh.bottom_radius = 0.26
	cseat_mesh.height = 0.10
	chair_seat.mesh = cseat_mesh
	chair_seat.material_override = trim_mat
	chair_seat.position = Vector3(0.0, 0.52, 1.02)
	add_child(chair_seat)

	var chair_ped := MeshInstance3D.new()
	var cped_mesh := CylinderMesh.new()
	cped_mesh.top_radius = 0.05
	cped_mesh.bottom_radius = 0.22
	cped_mesh.height = 0.48
	chair_ped.mesh = cped_mesh
	chair_ped.material_override = trim_mat
	chair_ped.position = Vector3(0.0, 0.24, 1.02)
	add_child(chair_ped)

	var chair_back := MeshInstance3D.new()
	var cback_mesh := BoxMesh.new()
	cback_mesh.size = Vector3(0.46, 0.44, 0.09)
	chair_back.mesh = cback_mesh
	chair_back.material_override = trim_mat
	chair_back.position = Vector3(0.0, 0.80, 1.24)
	chair_back.rotation.x = deg_to_rad(10.0)
	add_child(chair_back)

	# Three angled display monitors
	for offset_x in [-0.82, 0.0, 0.82]:
		var bezel := MeshInstance3D.new()
		var bezel_mesh := BoxMesh.new()
		bezel_mesh.size = Vector3(0.72, 0.46, 0.07)
		bezel.mesh = bezel_mesh
		bezel.material_override = trim_mat
		bezel.position = Vector3(offset_x, 1.18, -0.22)
		bezel.rotation.x = deg_to_rad(-16.0)
		add_child(bezel)

		var screen := MeshInstance3D.new()
		var screen_mesh := BoxMesh.new()
		screen_mesh.size = Vector3(0.64, 0.38, 0.02)
		screen.mesh = screen_mesh
		screen.material_override = screen_mat
		screen.position = Vector3(offset_x, 1.18, -0.18)
		screen.rotation.x = deg_to_rad(-16.0)
		add_child(screen)

	# Big red SCRAM button prop on desk
	var scram_btn := MeshInstance3D.new()
	var scram_mesh := CylinderMesh.new()
	scram_mesh.top_radius = 0.09
	scram_mesh.bottom_radius = 0.1
	scram_mesh.height = 0.08
	scram_btn.mesh = scram_mesh
	scram_btn.material_override = scram_mat
	scram_btn.position = Vector3(1.05, 0.96, 0.25)
	add_child(scram_btn)

	# Status beacon light
	var beacon := MeshInstance3D.new()
	var beacon_mesh := SphereMesh.new()
	beacon_mesh.radius = 0.12
	beacon_mesh.height = 0.24
	beacon.mesh = beacon_mesh
	beacon.material_override = _beacon_mat
	beacon.position = Vector3(-1.18, 1.08, -0.3)
	add_child(beacon)

	# 3D label
	_label_3d = Label3D.new()
	_label_3d.font = GameManager.get_bold_font()
	_label_3d.text = tr("ZONE_CONTROL_ROOM")
	_label_3d.pixel_size = 0.0085
	_label_3d.font_size = 34
	_label_3d.outline_size = 6
	_label_3d.shaded = false
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.position = Vector3(0.0, 2.05, 0.0)
	add_child(_label_3d)

	# Highlight ring
	_highlight_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.25
	ring_mesh.outer_radius = 1.38
	_highlight_ring.mesh = ring_mesh
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.25, 0.95, 0.72, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.25, 0.95, 0.72, 1.0)
	ring_mat.emission_energy_multiplier = 1.2
	_highlight_ring.material_override = ring_mat
	_highlight_ring.position = Vector3(0.0, 0.04, 0.55)
	_highlight_ring.visible = false
	add_child(_highlight_ring)

	# Interaction trigger (Layer 3 -> bit 4)
	var area := Area3D.new()
	area.name = "InteractTrigger"
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("interactable_owner", self)
	var area_col := CollisionShape3D.new()
	var area_shape := BoxShape3D.new()
	area_shape.size = Vector3(3.2, 1.8, 2.2)
	area_col.shape = area_shape
	area_col.position = Vector3(0.0, 0.9, 0.6)
	area.add_child(area_col)
	add_child(area)
