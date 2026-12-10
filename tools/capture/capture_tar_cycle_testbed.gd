extends SceneTree

## 实机关键帧截图验证脚本（Godot 4.7.2）
## 运行示例：
## xvfb-run -a /home/spark/.local/bin/godot472 --path /home/spark/dual_ontology_world_reconstruct_2 --resolution 1280x720 -s res://tools/capture/capture_tar_cycle_testbed.gd

const OUT_DIR := "res://.runtime/tar_cycle_keyframes"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var level := TestGlobalTarCycleLevel.new()
	level.name = "TestGlobalTarCycleLevel"
	root.add_child(level)
	_run_shots(level)

func _run_shots(level: TestGlobalTarCycleLevel) -> void:
	await process_frame
	await process_frame
	level.tar_system.discover_scene_nodes()
	level.tar_system.time_scale = 0.0

	var shots := [
		{
			"file": "01_14m55_clean_whitebox.png",
			"sec": 895.0,
			"mode": TarCycleConfig.TarMode.MODE_B_FALSE_CALM,
			"cam_pos": Vector3(0.0, 1.85, 1.35),
			"cam_target": Vector3(0.0, 1.05, -14.0),
			"spawn_reflection": false,
		},
		{
			"file": "02_16m30_silent_seep.png",
			"sec": 990.0,
			"mode": TarCycleConfig.TarMode.MODE_B_FALSE_CALM,
			"cam_pos": Vector3(0.0, 1.65, -2.5),
			"cam_target": Vector3(0.8, 0.45, -13.0),
			"spawn_reflection": false,
		},
		{
			"file": "03_17m30_flicker_strands.png",
			"sec": 1052.0,
			"mode": TarCycleConfig.TarMode.MODE_B_FALSE_CALM,
			"cam_pos": Vector3(-0.6, 1.75, -3.2),
			"cam_target": Vector3(0.6, 0.85, -14.0),
			"spawn_reflection": false,
		},
		{
			"file": "04_18m30_ankle_false_calm.png",
			"sec": 1110.0,
			"mode": TarCycleConfig.TarMode.MODE_B_FALSE_CALM,
			"cam_pos": Vector3(-1.4, 1.75, -3.0),
			"cam_target": Vector3(2.4, 0.55, -12.5),
			"spawn_reflection": false,
		},
		{
			"file": "05_19m50_surge_shelter_cutout.png",
			"sec": 1190.0,
			"mode": TarCycleConfig.TarMode.MODE_B_FALSE_CALM,
			"cam_pos": Vector3(0.0, 1.55, 1.35),
			"cam_target": Vector3(0.0, 0.85, -6.0),
			"spawn_reflection": false,
		},
		{
			"file": "06_silver_halide_reflection.png",
			"sec": 895.0,
			"mode": TarCycleConfig.TarMode.MODE_A_CONTINUOUS,
			"cam_pos": Vector3(0.6, 1.55, -2.5),
			"cam_target": Vector3(0.0, 0.95, -6.5),
			"spawn_reflection": true,
		},
	]

	for shot in shots:
		level.tar_system.active_mode = shot["mode"]
		level.tar_system.elapsed_sec = shot["sec"]
		level.tar_system.apply_state_for_current_time()
		level.camera.position = shot["cam_pos"]
		level.camera.look_at(shot["cam_target"])

		if shot["spawn_reflection"]:
			level.player_dummy.global_position = Vector3(0.0, 0.0, -6.2)
			level.tar_system.trigger_timeout_death([&"ceramic_fuse", &"brass_valve", &"blueprint_fragment", &"key_card"])

		level.sync_visuals()
		# 给粒子和渲染管线数帧稳定
		for _f in range(6):
			await process_frame

		var img := root.get_texture().get_image()
		var full_path := ProjectSettings.globalize_path(OUT_DIR.path_join(shot["file"]))
		img.save_png(full_path)
		print("SHOT ", full_path, " ", img.get_width(), "x", img.get_height())

	quit(0)
