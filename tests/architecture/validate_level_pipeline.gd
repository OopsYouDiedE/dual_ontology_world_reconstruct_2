extends SceneTree
## Verifies surviving sandbox scenes and scripts load cleanly.

const RESOURCES := [
	"res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn",
	"res://levels/sandbox/test_global_tar_cycle/test_global_tar_cycle.tscn",
	"res://levels/sandbox/test_tar_physics_showcase/TarPhysicsShowcaseLevel.gd",
	"res://levels/sandbox/test_tar_dynamic_topology/TarDynamicTopologyTestLevel.gd",
	"res://gameplay/room_puzzle/RoomPuzzleBoardController.gd",
]

func _initialize() -> void:
	var ok := true
	for p in RESOURCES:
		if not ResourceLoader.exists(p):
			push_error("Missing resource: " + p)
			ok = false
		else:
			var res := load(p)
			if res == null:
				push_error("Failed to load resource: " + p)
				ok = false
			else:
				print("PASS loaded ", p)
	quit(0 if ok else 1)
