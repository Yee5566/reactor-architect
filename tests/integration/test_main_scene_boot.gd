extends RefCounted
## Integration test verifying Main.tscn instantiates all Stage 1 systems cleanly.


func test_main_scene_instantiates_cleanly() -> Array:
	var errors: Array = []
	var packed := load("res://scenes/main/Main.tscn") as PackedScene
	if packed == null:
		errors.append("Failed to load res://scenes/main/Main.tscn")
		return errors

	var main_node := packed.instantiate()
	if main_node == null:
		errors.append("Failed to instantiate Main.tscn")
		return errors

	# Attach temporarily to current SceneTree so _ready() runs identically to live runtime
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		main_node.free()
		errors.append("SceneTree root unavailable in integration test")
		return errors

	tree.root.add_child(main_node)

	var ctrl := main_node.get_node_or_null("ReactorController") as ReactorController
	var world := main_node.get_node_or_null("PowerPlantWorld") as PowerPlantWorld
	var player := main_node.get_node_or_null("PlayerEngineer") as PlayerController
	var hud := main_node.get_node_or_null("MainHUD") as MainHUD

	if ctrl == null or ctrl.reactor_definition == null:
		errors.append("ReactorController failed to load default NuScale definition")
	if world == null or world.storage_racks.size() != 5:
		errors.append("Expected 5 FuelStorageRacks in PowerPlantWorld, got %d" % (world.storage_racks.size() if world != null else -1))
	if player == null or player.active_avatar == null:
		errors.append("PlayerEngineer or default cute avatar failed to initialize")
	if hud == null:
		errors.append("MainHUD failed to initialize")

	var reactor_vis: NuScaleReactor3D = main_node.get("active_reactor_visual") as NuScaleReactor3D
	if reactor_vis == null or reactor_vis.core_grid == null:
		errors.append("NuScaleReactor3D or CoreGrid failed to mount")
	else:
		reactor_vis.set_view_mode(NuScaleReactor3D.ViewMode.NORMAL)
		reactor_vis.cycle_view_mode()
		if reactor_vis.current_view_mode != NuScaleReactor3D.ViewMode.CUTAWAY:
			errors.append("Expected CUTAWAY mode after cycling from NORMAL")
		reactor_vis.cycle_view_mode()
		if reactor_vis.current_view_mode != NuScaleReactor3D.ViewMode.ANALYSIS:
			errors.append("Expected ANALYSIS mode after cycling from CUTAWAY")

	tree.root.remove_child(main_node)
	main_node.free()
	return errors
