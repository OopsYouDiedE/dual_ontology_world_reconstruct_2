class_name MakimaAnimationUpgrader
extends RefCounted
## Godot 4.8 Modified Akima (Makima) interpolation upgrader.
## Upgrades sparse or cubic mechanism, door, camera, and light tracks to
## Animation.INTERPOLATION_MAKIMA / INTERPOLATION_MAKIMA_ANGLE for smooth, overshoot-free
## motion while preserving linear interpolation on dense 52-bone skeletal tracks.

const SKELETAL_SKIP_KEYWORDS := ["Skeleton3D:", "Armature", "mixamorig"]


static func is_skeletal_track(anim: Animation, track_idx: int) -> bool:
	var ttype := anim.track_get_type(track_idx)
	if ttype == Animation.TYPE_POSITION_3D or ttype == Animation.TYPE_ROTATION_3D or ttype == Animation.TYPE_SCALE_3D:
		var path_str := str(anim.track_get_path(track_idx))
		for kw in SKELETAL_SKIP_KEYWORDS:
			if path_str.contains(kw):
				return true
		if anim.track_get_key_count(track_idx) > 24:
			return true
	return false


static func _is_numeric_value(val: Variant) -> bool:
	var t := typeof(val)
	return t == TYPE_FLOAT or t == TYPE_VECTOR2 or t == TYPE_VECTOR3 or t == TYPE_VECTOR4 or t == TYPE_COLOR or t == TYPE_QUATERNION


static func _is_eligible_track_type(anim: Animation, track_idx: int) -> bool:
	var ttype := anim.track_get_type(track_idx)
	match ttype:
		Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D, Animation.TYPE_BLEND_SHAPE:
			return true
		Animation.TYPE_VALUE:
			if anim.value_track_get_update_mode(track_idx) == Animation.UPDATE_DISCRETE:
				return false
			if anim.track_get_key_count(track_idx) <= 0:
				return false
			return _is_numeric_value(anim.track_get_key_value(track_idx, 0))
		_:
			return false


## Upgrade eligible tracks inside a single Animation to Makima interpolation.
## Returns the number of tracks upgraded.
static func upgrade_animation(anim: Animation, include_sparse_linear: bool = false) -> int:
	if anim == null:
		return 0
	var upgraded := 0
	for i in anim.get_track_count():
		if not _is_eligible_track_type(anim, i):
			continue
		if is_skeletal_track(anim, i):
			continue
		var key_count := anim.track_get_key_count(i)
		if key_count < 3:
			continue
		var ttype := anim.track_get_type(i)
		var is_rot := (ttype == Animation.TYPE_ROTATION_3D)
		var interp := anim.track_get_interpolation_type(i)
		if interp == Animation.INTERPOLATION_CUBIC:
			anim.track_set_interpolation_type(i, Animation.INTERPOLATION_MAKIMA_ANGLE if is_rot else Animation.INTERPOLATION_MAKIMA)
			upgraded += 1
		elif interp == Animation.INTERPOLATION_CUBIC_ANGLE:
			anim.track_set_interpolation_type(i, Animation.INTERPOLATION_MAKIMA_ANGLE)
			upgraded += 1
		elif include_sparse_linear and key_count <= 16:
			if interp == Animation.INTERPOLATION_LINEAR:
				anim.track_set_interpolation_type(i, Animation.INTERPOLATION_MAKIMA_ANGLE if is_rot else Animation.INTERPOLATION_MAKIMA)
				upgraded += 1
			elif interp == Animation.INTERPOLATION_LINEAR_ANGLE:
				anim.track_set_interpolation_type(i, Animation.INTERPOLATION_MAKIMA_ANGLE)
				upgraded += 1
	return upgraded


## Upgrade all eligible tracks across every AnimationLibrary in an AnimationPlayer.
static func upgrade_player(player: AnimationPlayer, include_sparse_linear: bool = false) -> int:
	if player == null:
		return 0
	var total := 0
	for lib_name in player.get_animation_library_list():
		var lib := player.get_animation_library(lib_name)
		if lib == null:
			continue
		for anim_name in lib.get_animation_list():
			total += upgrade_animation(lib.get_animation(anim_name), include_sparse_linear)
	return total
