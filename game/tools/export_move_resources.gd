extends SceneTree

func _initialize() -> void:
	var exported := MoveLibrary.export_all_to_disk()
	print("EXPORTED_MOVE_RESOURCES:", exported)
	quit(0 if exported == MoveLibrary.EXPECTED_MOVE_COUNT else 1)
