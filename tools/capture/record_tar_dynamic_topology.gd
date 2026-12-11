extends SceneTree

## Forward+ 30fps Complex Terrain & Dynamic Topology Black Tar Test Recorder
## Run on Windows PC:
##   Godot_v4.8-stable_mono_win64_console.exe --rendering-method forward_plus --resolution 1280x720 --fixed-fps 30
##     --write-movie ".runtime/mp4_review/_tmp_tar_topology.avi" --path . -s res://tools/capture/record_tar_dynamic_topology.gd

const TEST_SCRIPT := preload("res://levels/sandbox/test_tar_dynamic_topology/TarDynamicTopologyTestLevel.gd")
const TOTAL_FRAMES := 1080 # 36.0 seconds @ 30fps

var _frame_count: int = 0
var _level: Node3D


func _initialize() -> void:
	_level = TEST_SCRIPT.new()
	_level.name = "TarDynamicTopologyTestLevel"
	root.add_child(_level)


func _process(_delta: float) -> bool:
	_frame_count += 1
	if _frame_count >= TOTAL_FRAMES:
		print("TAR_DYNAMIC_TOPOLOGY_COMPLETE frames=%d sim_time=%.2f" % [_frame_count, float(_level.get("sim_time"))])
		quit(0)
		return true
	return false
