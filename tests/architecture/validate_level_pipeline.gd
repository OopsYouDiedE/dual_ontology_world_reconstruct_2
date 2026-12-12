extends SceneTree
## Verifies surviving sandbox scenes and scripts load cleanly.

const RESOURCES := [
	"res://levels/sandbox/test_controller_showcase/test_controller_showcase.tscn",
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
