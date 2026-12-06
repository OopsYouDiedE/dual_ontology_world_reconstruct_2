extends SceneTree
## 12-viewpoint visual screenshot capture for the expanded CitadelV2Level.
## Saves 12 crisp 960x540 PNGs to .runtime/citadel_v2_audit/v01_*.png .. v12_*.png.

const LEVEL_SCRIPT_PATH := "res://levels/opening_15m_citadel_v2/CitadelV2Level.gd"

const TARGET_W := 960
const TARGET_H := 540
const DEFAULT_FOV := 74.0
const CAMERA_NEAR := 0.08
const CAMERA_FAR := 420.0
const CELL_SIZE := 6.0

const FLOOR_B1 := -4.5
const FLOOR_F1 := 0.0
const FLOOR_F15 := 1.5
const FLOOR_F2 := 4.5
const FLOOR_F25 := 7.5

var out_dir := ""
var run_seed := 1900


static func _cell_center(cx: int, cz: int, floor_y: float) -> Vector3:
	return Vector3((float(cx) + 0.5) * CELL_SIZE, floor_y, (float(cz) + 0.5) * CELL_SIZE)


func _build_fallback_viewpoints() -> Array[Dictionary]:
	return [
		{"name": "v01_f2_room302_hearth", "pos": _cell_center(0, 0, FLOOR_F2) + Vector3(-1.95, 1.65, 2.25), "target": _cell_center(0, 0, FLOOR_F2) + Vector3(0.35, 1.05, -2.0), "fov": DEFAULT_FOV, "desc": "F2 Room 302 Hearth"},
		{"name": "v02_f2_room304_cyan", "pos": _cell_center(2, 0, FLOOR_F2) + Vector3(-1.55, 1.55, 2.35), "target": _cell_center(2, 0, FLOOR_F2) + Vector3(0.55, 1.20, -1.60), "fov": DEFAULT_FOV, "desc": "F2 Room 304 Cyan & Hale"},
		{"name": "v03_f2_atrium_overlook", "pos": Vector3(15.2, 6.25, 10.6), "target": Vector3(18.6, 3.2, 19.2), "fov": DEFAULT_FOV, "desc": "F2 Atrium Overlook"},
		{"name": "v04_dark_stairwell_portal", "pos": Vector3(7.25, 3.25, 7.05), "target": Vector3(8.55, 5.65, 11.95), "fov": DEFAULT_FOV, "desc": "Dark Stairwell Portal"},
		{"name": "v05_f1_gatehouse_overhang", "pos": Vector3(15.0, 1.45, 1.2), "target": Vector3(16.6, 2.65, 9.5), "fov": DEFAULT_FOV, "desc": "F1 Gatehouse Overhang"},
		{"name": "v06_f1_liftside_hub", "pos": _cell_center(4, 3, FLOOR_F1) + Vector3(-1.8, 1.6, 1.8), "target": _cell_center(4, 3, FLOOR_F1) + Vector3(0.6, 1.45, -2.4), "fov": DEFAULT_FOV, "desc": "F1 Liftside Safe Hub"},
		{"name": "v07_f15_dining_terrace", "pos": Vector3(2.0, 3.2, 6.2), "target": Vector3(3.8, 2.25, 13.5), "fov": DEFAULT_FOV, "desc": "F1.5 Dining Terrace"},
		{"name": "v08_f25_lgap_drop", "pos": Vector3(11.2, 9.5, 12.9), "target": Vector3(8.0, 4.6, 16.4), "fov": 78.0, "desc": "F2.5 L-Gap Drop"},
		{"name": "v09_b1_pipe_maze", "pos": _cell_center(3, 2, FLOOR_B1) + Vector3(-2.4, 1.75, 2.35), "target": _cell_center(3, 2, FLOOR_B1) + Vector3(2.2, 1.15, -1.2), "fov": DEFAULT_FOV, "desc": "B1 Boiler Pipe Maze"},
		{"name": "v10_courtyard_exterior", "pos": Vector3(-24.0, 14.0, 56.0), "target": Vector3(18.0, 6.0, 18.0), "fov": 56.0, "desc": "Citadel Courtyard Exterior"},
		{"name": "v11_birdseye_cutaway", "pos": Vector3(-12.0, 32.0, 52.0), "target": Vector3(18.0, 1.0, 18.0), "fov": 48.0, "cutaway": true, "desc": "Citadel Bird's-Eye Cutaway"},
		{"name": "v12_city_exterior_panorama", "pos": Vector3(-55.0, 58.0, 88.0), "target": Vector3(18.0, 4.0, 18.0), "fov": 52.0, "desc": "120m Full-City Exterior Bird's-Eye"},
	]


func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://").path_join(".runtime/citadel_v2_audit")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			run_seed = int(a.trim_prefix("--seed="))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _normalize_viewpoint(raw: Variant, idx: int, fallback: Dictionary) -> Dictionary:
	var vp: Dictionary = fallback.duplicate()
	vp["zone"] = String(fallback.get("zone", "")) if fallback.get("zone", "") != null else ""
	if not (raw is Dictionary):
		return vp
	var d: Dictionary = raw
	if d.has("name"):
		vp["name"] = String(d["name"]).trim_suffix(".png")
	elif d.has("filename"):
		vp["name"] = String(d["filename"]).trim_suffix(".png")
	elif d.has("id"):
		vp["name"] = String(d["id"]).trim_suffix(".png")
	else:
		vp["name"] = String(fallback.get("name", "v%02d_view" % (idx + 1)))

	if d.has("pos") and d["pos"] is Vector3:
		vp["pos"] = d["pos"]
	elif d.has("position") and d["position"] is Vector3:
		vp["pos"] = d["position"]

	if d.has("target") and d["target"] is Vector3:
		vp["target"] = d["target"]
	elif d.has("look_at") and d["look_at"] is Vector3:
		vp["target"] = d["look_at"]
	elif d.has("look") and d["look"] is Vector3:
		vp["target"] = d["look"]

	if d.has("fov"):
		vp["fov"] = float(d["fov"])
	if d.has("desc"):
		vp["desc"] = String(d["desc"])
	elif d.has("description"):
		vp["desc"] = String(d["description"])
	elif d.has("label"):
		vp["desc"] = String(d["label"])

	if d.has("zone"):
		vp["zone"] = String(d["zone"]) if d["zone"] != null else ""

	var view_name_lower := String(vp["name"]).to_lower()
	if d.has("cutaway"):
		vp["cutaway"] = bool(d["cutaway"])
	else:
		vp["cutaway"] = view_name_lower.contains("cutaway")

	if d.has("exterior"):
		vp["exterior"] = bool(d["exterior"])
	else:
		vp["exterior"] = view_name_lower.contains("exterior")
	return vp


func _resolve_viewpoints(lvl: Node) -> Array[Dictionary]:
	var fallbacks := _build_fallback_viewpoints()
	if lvl.has_method("get_audit_viewpoints"):
		var provided: Variant = lvl.call("get_audit_viewpoints")
		if provided is Array and not (provided as Array).is_empty():
			var resolved: Array[Dictionary] = []
			var arr: Array = provided
			for i in range(arr.size()):
				var fb: Dictionary = fallbacks[i] if i < fallbacks.size() else {
					"name": "v%02d_view" % (i + 1),
					"pos": Vector3(18.0, 6.0, 18.0),
					"target": Vector3(18.0, 2.0, 12.0),
					"fov": DEFAULT_FOV,
					"desc": "Citadel V2 audit view %d" % (i + 1),
				}
				resolved.append(_normalize_viewpoint(arr[i], i, fb))
			print("CITADEL_V2_VIEWPOINTS source=level count=", resolved.size())
			return resolved
	print("CITADEL_V2_VIEWPOINTS source=fallback count=", fallbacks.size())
	return fallbacks


func _capture_view(cam: Camera3D, vp: Dictionary, lvl: Node) -> void:
	var pos: Vector3 = vp["pos"]
	var target: Vector3 = vp["target"]
	var view_name: String = String(vp["name"]).trim_suffix(".png")
	var view_name_lower := view_name.to_lower()
	var desc: String = String(vp.get("desc", ""))
	var is_cutaway: bool = bool(vp.get("cutaway", false))
	var is_exterior: bool = bool(vp.get("exterior", false)) or view_name_lower.contains("exterior")

	if String(vp.get("zone", "")) != "" and lvl.has_method("activate_audit_zone"):
		lvl.call("activate_audit_zone", String(vp["zone"]))
		await _wait_frames(4)

	var mode_changed := false
	if lvl.has_method("set_birdseye_cutaway_mode"):
		if is_cutaway and not is_exterior:
			lvl.call("set_birdseye_cutaway_mode", true, false)
			mode_changed = true
		elif is_exterior and not is_cutaway:
			lvl.call("set_birdseye_cutaway_mode", false, true)
			mode_changed = true
		elif is_cutaway and is_exterior:
			lvl.call("set_birdseye_cutaway_mode", true, true)
			mode_changed = true

	cam.fov = float(vp.get("fov", DEFAULT_FOV))
	cam.global_position = pos

	var delta := target - pos
	if delta.length_squared() < 0.0001:
		target = pos + Vector3(0.0, 0.0, -1.0)
		delta = target - pos
	var up_vec := Vector3.UP
	if absf(delta.normalized().dot(Vector3.UP)) > 0.995:
		up_vec = Vector3.FORWARD
	cam.look_at(target, up_vec)

	await _wait_frames(5)
	await RenderingServer.frame_post_draw

	var tex := root.get_texture()
	if tex != null:
		var img := tex.get_image()
		if img != null:
			if img.get_width() != TARGET_W or img.get_height() != TARGET_H:
				img.resize(TARGET_W, TARGET_H, Image.INTERPOLATE_LANCZOS)
			var path := out_dir.path_join(view_name + ".png")
			var err := img.save_png(path)
			if err != OK:
				print("ERR save_png failed (", err, ") for ", path)
			else:
				print("SHOT ", path, " (", img.get_width(), "x", img.get_height(), ") — ", desc)

	if mode_changed and lvl.has_method("set_birdseye_cutaway_mode"):
		lvl.call("set_birdseye_cutaway_mode", false, false)


func _run() -> void:
	root.size = Vector2i(TARGET_W, TARGET_H)

	if not ResourceLoader.exists(LEVEL_SCRIPT_PATH):
		printerr("ERR CitadelV2Level script not found: ", LEVEL_SCRIPT_PATH)
		quit(1)
		return

	var level_script := load(LEVEL_SCRIPT_PATH) as Script
	if level_script == null:
		printerr("ERR Failed to load CitadelV2Level script: ", LEVEL_SCRIPT_PATH)
		quit(1)
		return

	var lvl: Node = level_script.new()
	if lvl == null:
		printerr("ERR Failed to instantiate CitadelV2Level")
		quit(1)
		return

	if "run_seed" in lvl:
		lvl.set("run_seed", run_seed)
	root.add_child(lvl)
	await _wait_frames(8)

	if "player" in lvl:
		var player_node: Variant = lvl.get("player")
		if player_node is Node and is_instance_valid(player_node):
			if player_node.has_method("set_controls_enabled"):
				player_node.call("set_controls_enabled", false)
			if player_node is Node3D:
				(player_node as Node3D).visible = false
	lvl.set_physics_process(false)

	# Hide all CanvasLayer HUDs so architectural audit frames are clean
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false

	var cam := Camera3D.new()
	cam.name = "CitadelV2AuditCamera"
	cam.fov = DEFAULT_FOV
	cam.near = CAMERA_NEAR
	cam.far = CAMERA_FAR
	lvl.add_child(cam)
	cam.current = true
	await _wait_frames(4)

	var viewpoints := _resolve_viewpoints(lvl)
	for vp in viewpoints:
		await _capture_view(cam, vp, lvl)

	lvl.queue_free()
	await _wait_frames(2)
	print("CITADEL_V2_AUDIT_CAPTURE_DONE count=", viewpoints.size())
	quit(0)
