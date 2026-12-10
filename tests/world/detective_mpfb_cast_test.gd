extends SceneTree
## Headless: verify the MPFB detective hero GLB through the production loader.
## It carries the MPFB built-in mixamo rig (52 Mixamo bones) plus eye / jaw bones and six 4-bone
## `hem_` coat chains (sidecar detective_mpfb.extra_bones.json), FaceExpression blend shapes on the
## face, lashes and brows, and a static `idle` only (production clips not migrated yet).
const Body := preload("res://gameplay/crossing/ProductionCast.gd")
const HERO_ID := "detective_mpfb"
const CLIPS := [&"idle"]
const PARTS := ["Body", "Eye_L", "Eye_R", "Brows", "Lashes", "Glasses", "Coat", "Waistcoat", "Shirt", "Trousers", "Boots"]
const MIXAMO_BONES := 52
const EXTRA_BONES := ["mixamorig:LeftEye", "mixamorig:RightEye", "jaw"]
const HEM_CHAINS := ["hem_front_l", "hem_front_r", "hem_side_l", "hem_side_r", "hem_back_l", "hem_back_r"]
const SHAPES := ["blink_l", "blink_r", "squint_l", "squint_r", "eye_look_down_lid_l", "eye_look_down_lid_r",
	"brow_up", "brow_down", "brow_lower", "brow_inner_up", "smile", "duchenne_smile", "smirk_l", "smirk_r",
	"lip_press", "mouth_open", "jaw_open"]
const SIDECAR := "res://assets/characters/heroes/detective_mpfb.extra_bones.json"

func _initialize() -> void:
	run.call_deferred()

func _find_bone(skeleton: Skeleton3D, names: Array) -> int:
	for name: String in names:
		var idx := skeleton.find_bone(name)
		if idx >= 0:
			return idx
	return -1

func _fail(message: String) -> void:
	printerr(message)
	quit(1)

func _rest_aabb(holder: Node3D, mesh: MeshInstance3D) -> AABB:
	return (holder.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()

func run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	if not Body.attach_hero(holder, HERO_ID) or holder.get_meta("model_source", "") != (Body.HERO_DIR % HERO_ID):
		_fail("detective_mpfb must load through ProductionCast.attach_hero from HERO_DIR"); return
	var skeletons := holder.find_children("*", "Skeleton3D", true, false)
	var want_bones := MIXAMO_BONES + EXTRA_BONES.size() + HEM_CHAINS.size() * 4
	if skeletons.size() != 1 or (skeletons[0] as Skeleton3D).get_bone_count() != want_bones:
		_fail("Expected exactly one %d-bone skeleton on detective_mpfb" % want_bones); return
	var skeleton := skeletons[0] as Skeleton3D
	var mixamo := 0
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).begins_with("mixamorig") and not skeleton.get_bone_name(i).ends_with("Eye"):
			mixamo += 1
	if mixamo != MIXAMO_BONES:
		_fail("Expected the 52 Mixamo bones, found %d" % mixamo); return
	for name: String in EXTRA_BONES:
		if _find_bone(skeleton, [name, name.replace(":", "_")]) < 0:
			_fail("Missing extra bone: " + name); return
	for chain: String in HEM_CHAINS:
		for k in 4:
			if skeleton.find_bone("%s_%02d" % [chain, k + 1]) < 0:
				_fail("Missing hem bone: %s_%02d" % [chain, k + 1]); return
	if not FileAccess.file_exists(SIDECAR):
		_fail("Missing spring sidecar: " + SIDECAR); return
	var sidecar: Variant = JSON.parse_string(FileAccess.get_file_as_string(SIDECAR))
	if not (sidecar is Dictionary) or (sidecar.get("chains", []) as Array).size() != HEM_CHAINS.size():
		_fail("Sidecar must list the six hem chains"); return
	var arm := _find_bone(skeleton, ["mixamorig_LeftArm", "mixamorig:LeftArm", "LeftArm"])
	var head := _find_bone(skeleton, ["mixamorig_Head", "mixamorig:Head", "Head"])
	var neck := _find_bone(skeleton, ["mixamorig_Neck", "mixamorig:Neck", "Neck"])
	if arm < 0 or head < 0 or neck < 0:
		_fail("Missing LeftArm / Head / Neck bone"); return
	var player := holder.get_meta("animation_player") as AnimationPlayer
	for clip: StringName in CLIPS:
		if player == null or not player.has_animation(clip):
			_fail("Missing clip: " + String(clip)); return
	player.play(&"idle")
	player.advance(0.1)
	if skeleton.get_bone_pose_rotation(arm).is_equal_approx(skeleton.get_bone_rest(arm).basis.get_rotation_quaternion()):
		_fail("idle must relax the arms out of the MPFB A-pose rest"); return
	player.stop()
	skeleton.reset_bone_poses()

	var meshes: Array[MeshInstance3D] = []
	for node in holder.find_children("*", "MeshInstance3D", true, false):
		meshes.append(node as MeshInstance3D)
	var cloth_textured := false
	var eye_wet := false
	for mesh in meshes:
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i) as ShaderMaterial
			if mat == null or mat.shader not in [Body.FINISH, Body.CLOTH] or not mat.get_shader_parameter("toon_on"):
				_fail("Missing shared Toon finish: %s surface %d" % [mesh.name, i]); return
			if mat.shader == Body.CLOTH and mat.get_shader_parameter("base_texture") != null:
				cloth_textured = true
			var source := mesh.mesh.surface_get_material(i)
			var is_eye := (source != null and source.resource_name.ends_with("_Eye")) or mesh.name.contains("Eye")
			if is_eye and mat.get_shader_parameter("eye_wet_on"):
				eye_wet = true
	if not cloth_textured:
		_fail("At least one cloth surface needs a base_texture"); return
	if not eye_wet:
		_fail("An _Eye material must have eye_wet_on true"); return
	# Zoned ink edge: skin (weighted by the `ink` vertex colour) and coat inked; shirt and eyes clean.
	# The head stays bald for now (user 2026-12-08: hair is not modelled in this pipeline).
	var inked := {}
	for mesh in meshes:
		for i in mesh.mesh.get_surface_count():
			var edge := (mesh.get_active_material(i) as ShaderMaterial).next_pass as ShaderMaterial
			if edge != null and edge.shader == Body.INK:
				inked[String(mesh.name)] = edge.get_shader_parameter("use_vertex_weight")
	for part: String in ["Body", "Coat"]:
		var hit := false
		for name: String in inked:
			if name.contains(part): hit = true
		if not hit:
			_fail("Missing zoned ink edge on: " + part); return
	for name: String in inked:
		if name.contains("Shirt") or name.contains("Eye") or name.contains("Glasses"):
			_fail("Ink edge must stay off: " + name); return
		if name.contains("Body") and not inked[name]:
			_fail("Body ink edge must read the per-vertex ink weights"); return

	# FaceExpression shapes on the face, lashes and brows (same names, driven together).
	for part: String in ["Body", "Lashes", "Brows"]:
		for mesh in meshes:
			if not String(mesh.name).contains(part):
				continue
			for shape: String in SHAPES:
				if mesh.find_blend_shape_by_name(StringName(shape)) < 0:
					_fail("%s is missing blend shape %s" % [mesh.name, shape]); return
	for part: String in PARTS:
		var found := false
		for mesh in meshes:
			if String(mesh.name).contains(part):
				found = true
				break
		if not found:
			_fail("Missing separate mesh instance containing: " + part); return

	var total := AABB()
	var first := true
	var eye_z := 0.0
	var eye_n := 0
	var coat_z := 0.0
	var coat_n := 0
	for mesh in meshes:
		var box := _rest_aabb(holder, mesh)
		total = box if first else total.merge(box)
		first = false
		var node_name := String(mesh.name)
		if node_name.contains("Eye_"):
			eye_z += box.get_center().z
			eye_n += 1
		if node_name.contains("Coat"):
			coat_z += box.get_center().z
			coat_n += 1
	if total.size.y < 1.74 or total.size.y > 1.84 or absf(total.position.y) > 0.03:
		_fail("Height %.3f m / min y %.3f out of range (1.74-1.84 with boots, 0 +-0.03)" % [total.size.y, total.position.y]); return
	if eye_n == 0 or coat_n == 0 or eye_z / eye_n <= coat_z / coat_n + 0.05:
		_fail("Character must face +Z (eyes in front of the coat's centre)"); return

	holder.free()
	print("PASS: detective_mpfb hero GLB: %d bones, %d meshes, height %.3f m" % [skeleton.get_bone_count(), meshes.size(), total.size.y])
	quit(0)
