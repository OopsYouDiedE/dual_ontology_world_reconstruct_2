extends SceneTree
## Face expression layer on CharacterAnimator: presets with timed fades, raw FACS shapes, legacy
## fallbacks, auto blink, look-down lid follow below -25 deg head pitch, missing shapes ignored.
## <godot> --headless --path . -s res://tests/character_expression_test.gd

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const Fx := preload("res://tests/fixtures/rig/RigFixtures.gd")
const FACS := ["blink_l", "blink_r", "brow_up", "brow_down", "smile", "mouth_open", "duchenne_smile",
	"smirk_l", "smirk_r", "brow_inner_up", "brow_lower", "eye_look_down_lid_l", "eye_look_down_lid_r",
	"squint_l", "squint_r", "jaw_open", "lip_press"]

var failed := 0
var passed := 0
var errors_before := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)

func _initialize() -> void:
	_run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await process_frame

func wait_seconds(t: float) -> void:
	var until := Time.get_ticks_msec() + int(t * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame

func spawn(features := {}) -> Node3D:
	var holder := Node3D.new()
	root.add_child(holder)
	Cast.attach_hero(holder, "detective", features)
	return holder

func w(anim: CharacterAnimator, shape: String) -> float:
	return anim.get_expression_weight(StringName(shape))

## Pitch the head (deg, negative = down) on the held pose, about the body's right axis.
func pitch_head(holder: Node3D, deg: float) -> void:
	var skel: Skeleton3D = holder.get_meta("skeleton")
	var head := skel.find_bone("mixamorig_Head")
	var parent := skel.get_bone_parent(head)
	var player: AnimationPlayer = holder.get_meta("animation_player")
	player.stop()
	player.active = false
	for i in skel.get_bone_count():
		skel.reset_bone_pose(i)
	var g := skel.get_bone_global_pose(head).basis.orthonormalized()
	var want := Basis(Vector3.RIGHT, deg_to_rad(-deg)) * g
	var pb := skel.get_bone_global_pose(parent).basis.orthonormalized()
	skel.set_bone_pose_rotation(head, (pb.inverse() * want).get_rotation_quaternion())

func _run() -> void:
	# --- legacy hero face: six shapes, fallbacks for the new FACS presets -------------------
	var legacy := spawn({"blink": false})
	var anim: CharacterAnimator = legacy.get_meta("character_animator")
	check(anim.face().has_shape("smile") and not anim.face().has_shape("duchenne_smile"), "Detective head exposes the legacy six shapes only")
	check(anim.set_expression(&"duchenne", 1.0, 0.0), "duchenne on a legacy face is accepted")
	await frames(2)
	check(absf(w(anim, "smile") - 1.0) < 0.001 and w(anim, "duchenne_smile") == 0.0, "duchenne falls back to smile 1.0 (smile %.2f)" % w(anim, "smile"))
	var mesh: MeshInstance3D = null
	for m in legacy.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).find_blend_shape_by_name(&"smile") >= 0:
			mesh = m
	check(mesh != null and absf(mesh.get_blend_shape_value(mesh.find_blend_shape_by_name(&"smile")) - 1.0) < 0.001, "Weight is written to the head mesh found by shape name (%s)" % (mesh.name if mesh else "none"))
	anim.set_expression(&"neutral", 1.0, 0.0)
	await frames(2)
	check(w(anim, "smile") == 0.0, "neutral clears the expression layer")
	check(not anim.set_expression(&"no_such_shape", 1.0), "Unknown shape name returns false without error")
	check(anim.set_expression(&"jaw_open", 0.5, 0.0), "jaw_open falls back to mouth_open on a legacy face")
	await frames(2)
	check(absf(w(anim, "mouth_open") - 0.5) < 0.001, "jaw_open 0.5 -> mouth_open %.2f" % w(anim, "mouth_open"))
	# Look-down lids are missing here: following must be silent.
	pitch_head(legacy, -40.0)
	await frames(4)
	check(anim.head_pitch_degrees() < -30.0 and w(anim, "eye_look_down_lid_l") == 0.0, "Legacy face: head down %.0f deg, no lid shape, no error" % anim.head_pitch_degrees())
	legacy.queue_free()
	await frames(1)

	# --- full FACS fixture face ----------------------------------------------------------
	var holder := spawn({"blink": false})
	anim = holder.get_meta("character_animator")
	var face := Fx.blend_mesh("FacsProbe", FACS)
	(holder.get_child(0) as Node3D).add_child(face)
	anim.rebuild_rig()
	check(anim.face().has_shape("duchenne_smile") and anim.face().has_shape("eye_look_down_lid_r"), "rebuild_rig() binds a new face mesh by shape names")
	anim.set_expression(&"duchenne", 1.0, 0.0)
	await frames(2)
	check(absf(w(anim, "duchenne_smile") - 1.0) < 0.001 and absf(w(anim, "squint_l") - 0.45) < 0.001 and w(anim, "smile") == 0.0,
		"duchenne preset: duchenne_smile 1.0, squint 0.45, no legacy smile")
	anim.set_expression(&"smirk", 1.0, 0.0)
	await frames(2)
	check(absf(w(anim, "smirk_l") - 0.85) < 0.001 and w(anim, "smirk_r") == 0.0 and w(anim, "duchenne_smile") == 0.0,
		"smirk preset replaces duchenne (smirk_l %.2f, duchenne %.2f)" % [w(anim, "smirk_l"), w(anim, "duchenne_smile")])
	anim.set_expression(&"focused", 0.5, 0.0)
	await frames(2)
	check(absf(w(anim, "brow_lower") - 0.3) < 0.001 and absf(w(anim, "lip_press") - 0.15) < 0.001, "Preset weight scales the preset (focused x0.5: brow_lower %.2f)" % w(anim, "brow_lower"))
	# Timed fade.
	anim.set_expression(&"sad", 1.0, 0.4)
	await wait_seconds(0.18)
	var mid := w(anim, "brow_inner_up")
	await wait_seconds(0.45)
	var end := w(anim, "brow_inner_up")
	print("      sad fade: brow_inner_up %.3f, brow_lower %.3f after ~0.63 s" % [end, w(anim, "brow_lower")])
	check(mid > 0.15 and mid < 0.7 and absf(end - 0.85) < 0.001 and w(anim, "brow_lower") == 0.0,
		"sad over 0.4 s: brow_inner_up %.2f mid-fade -> %.2f, focused faded out" % [mid, end])
	# Raw shape on top of a preset.
	anim.set_expression(&"jaw_open", 0.6, 0.0)
	await frames(2)
	check(absf(w(anim, "jaw_open") - 0.6) < 0.001 and absf(w(anim, "brow_inner_up") - 0.85) < 0.001, "Raw shape adds to the current preset")
	check(anim.current_expression() == &"sad", "current_expression() reports the last preset")

	# Look-down lid follow.
	pitch_head(holder, -10.0)
	await wait_seconds(0.3)
	var lid_up := w(anim, "eye_look_down_lid_l")
	var pitch_up := anim.head_pitch_degrees()
	pitch_head(holder, -40.0)
	await wait_seconds(0.5)
	var lid_down := w(anim, "eye_look_down_lid_l")
	var pitch_down := anim.head_pitch_degrees()
	check(absf(pitch_up + 10.0) < 2.0 and absf(pitch_down + 40.0) < 2.0, "Head pitch measured on the final pose (%.1f / %.1f deg)" % [pitch_up, pitch_down])
	check(lid_up < 0.31 and lid_down > 0.5 and absf(w(anim, "eye_look_down_lid_r") - lid_down) < 0.001,
		"Lids follow below -25 deg (head -10: %.2f [sad preset 0.30], head -40: %.2f)" % [lid_up, lid_down])
	anim.set_expression(&"neutral", 1.0, 0.0)
	pitch_head(holder, 0.0)
	await wait_seconds(0.5)
	check(w(anim, "eye_look_down_lid_l") < 0.01, "Lids return when the head comes up (%.3f)" % w(anim, "eye_look_down_lid_l"))

	# Blink: manual and automatic.
	anim.face().blink_now()
	var peak := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400:
		await process_frame
		peak = maxf(peak, w(anim, "blink_l"))
	check(peak > 0.95 and w(anim, "blink_l") < 0.01, "blink_now(): lids close (%.2f) and reopen" % peak)
	anim.set_feature_enabled(&"blink", true)
	var blinks := 0
	var closed := false
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6500:
		await process_frame
		var bl := w(anim, "blink_l")
		if bl > 0.5 and not closed:
			blinks += 1
		closed = bl > 0.5
	check(blinks >= 1 and blinks <= 5, "Auto blink fires at a natural rate (%d blinks in 6.5 s)" % blinks)

	# Per-character switch.
	anim.set_expression(&"smirk", 1.0, 0.0)
	await frames(2)
	anim.set_feature_enabled(&"expression", false)
	await frames(2)
	check(not anim.set_expression(&"duchenne") and w(anim, "smirk_l") == 0.0, "expression switch off: shapes cleared, set_expression refused")
	holder.queue_free()
	await frames(1)

	var off := spawn({"expression": false})
	anim = off.get_meta("character_animator")
	check(not anim.set_expression(&"duchenne") and w(anim, "smile") == 0.0, "expression=false at attach: no face changes")
	off.queue_free()
	await frames(1)

	print("EXPRESSION_SUMMARY passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)
