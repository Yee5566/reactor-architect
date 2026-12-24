extends RefCounted
## Unit tests for data-driven CoreTopologyDefinition and NuScale 37-slot circular-masked core.


func test_nuscale_37_slot_topology_loads() -> Array:
	var errors: Array = []
	var def := load("res://data/reactors/nuscale_smr.tres") as ReactorDefinition
	if def == null:
		errors.append("Failed to load nuscale_smr.tres")
		return errors
	if def.topology == null:
		errors.append("ReactorDefinition.topology is null")
		return errors

	var topo := def.topology
	if topo.rows != 7 or topo.cols != 7:
		errors.append("Expected 7x7 bounds, got %dx%d" % [topo.rows, topo.cols])
	if topo.get_valid_slot_count() != 37:
		errors.append("Expected 37 valid slots for NuScale SMR core, got %d" % topo.get_valid_slot_count())

	# Masked corner cells must be invalid
	for invalid_coord in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(6, 0), Vector2i(0, 6), Vector2i(6, 6)]:
		if topo.is_valid_slot(invalid_coord):
			errors.append("Corner coord %s should be INVALID" % str(invalid_coord))

	# Center D4 must be valid with 4 orthogonal neighbors
	var center := Vector2i(3, 3)
	if not topo.is_valid_slot(center):
		errors.append("Center coord (3,3) must be VALID")
	if topo.get_slot_label(center) != "D4":
		errors.append("Expected label D4 for (3,3), got %s" % topo.get_slot_label(center))
	if topo.get_orthogonal_neighbors(center).size() != 4:
		errors.append("Expected 4 orthogonal neighbors at D4")
	return errors


func test_arbitrary_custom_topology_supported() -> Array:
	var errors: Array = []
	var custom := CoreTopologyDefinition.new()
	custom.rows = 3
	custom.cols = 4
	custom.cell_mask = PackedInt32Array([
		0, 1, 1, 0,
		1, 1, 1, 1,
		0, 1, 1, 0,
	])
	if custom.get_valid_slot_count() != 8:
		errors.append("Expected 8 valid slots for non-square 3x4 custom mask, got %d" % custom.get_valid_slot_count())
	if custom.is_valid_slot(Vector2i(0, 0)):
		errors.append("(0,0) should be invalid in custom mask")
	if not custom.is_valid_slot(Vector2i(2, 1)):
		errors.append("(2,1) should be valid in custom mask")
	if custom.get_slot_label(Vector2i(2, 1)) != "B3":
		errors.append("Expected B3 label, got %s" % custom.get_slot_label(Vector2i(2, 1)))
	return errors
