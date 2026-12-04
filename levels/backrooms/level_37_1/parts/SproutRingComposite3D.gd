@tool
class_name Level37_1SproutRing3D
extends Node3D

## Parametric @tool composite entity for Backrooms Level 37.1 ("The Sanguine Reservoir").
## Instantiates `glowing_red_sprout.tscn` clusters in a ring, double-row, or dual-concentric
## arrangement while strictly preserving the tuned deep-crimson low-spill OmniLight3D profile.

const DEFAULT_SPROUT_SCENE_PATH := "res://levels/backrooms/level_37_1/parts/glowing_red_sprout.tscn"
const GENERATED_META: StringName = &"_l371_sprout_ring_item"

const TUNED_LIGHT_COLOR := Color(0.72, 0.078, 0.11, 1.0)
const TUNED_LIGHT_ENERGY := 1.05
const TUNED_LIGHT_RANGE := 4.8
const TUNED_LIGHT_ATTENUATION := 1.65

enum RingMode {
	RING = 0,
	DOUBLE_ROW = 1,
	DUAL_RING = 2,
}

@export var preview_in_editor := true:
	set(value):
		if preview_in_editor == value:
			return
		preview_in_editor = value
		_schedule_rebuild()

@export_range(1, 32) var sprout_count := 8:
	set(value):
		var clamped := clampi(value, 1, 32)
		if sprout_count == clamped:
			return
		sprout_count = clamped
		_schedule_rebuild()

@export_range(0.5, 16.0, 0.05) var radius := 3.4:
	set(value):
		var clamped := clampf(value, 0.5, 16.0)
		if is_equal_approx(radius, clamped):
			return
		radius = clamped
		_schedule_rebuild()

@export_enum("Ring:0", "DoubleRow:1", "DualRing:2") var ring_mode := 0:
	set(value):
		var clamped := clampi(value, 0, 2)
		if ring_mode == clamped:
			return
		ring_mode = clamped
		_schedule_rebuild()

@export var seed := 37101:
	set(value):
		if seed == value:
			return
		seed = value
		_schedule_rebuild()

@export var sprout_scene: PackedScene:
	set(value):
		if sprout_scene == value:
			return
		sprout_scene = value
		_schedule_rebuild()

@export_range(0.5, 16.0, 0.05) var outer_radius := 5.65:
	set(value):
		var clamped := clampf(value, 0.5, 16.0)
		if is_equal_approx(outer_radius, clamped):
			return
		outer_radius = clamped
		_schedule_rebuild()

@export_range(-2.0, 2.0, 0.02) var outer_y_offset := 0.22:
	set(value):
		var clamped := clampf(value, -2.0, 2.0)
		if is_equal_approx(outer_y_offset, clamped):
			return
		outer_y_offset = clamped
		_schedule_rebuild()

@export_range(1.0, 24.0, 0.1) var row_length := 9.0:
	set(value):
		var clamped := clampf(value, 1.0, 24.0)
		if is_equal_approx(row_length, clamped):
			return
		row_length = clamped
		_schedule_rebuild()

@export_range(0.0, 360.0, 1.0) var angle_offset_deg := 45.0:
	set(value):
		var wrapped := fposmod(value, 360.0)
		if is_equal_approx(angle_offset_deg, wrapped):
			return
		angle_offset_deg = wrapped
		_schedule_rebuild()

@export_range(0.4, 2.0, 0.02) var scale_min := 0.94:
	set(value):
		var clamped := clampf(value, 0.4, 2.0)
		if is_equal_approx(scale_min, clamped):
			return
		scale_min = clamped
		_schedule_rebuild()

@export_range(0.4, 2.0, 0.02) var scale_max := 1.20:
	set(value):
		var clamped := clampf(value, 0.4, 2.0)
		if is_equal_approx(scale_max, clamped):
			return
		scale_max = clamped
		_schedule_rebuild()

@export_range(0.0, 1.5, 0.05) var light_energy_scale := 1.0:
	set(value):
		var clamped := clampf(value, 0.0, 1.5)
		if is_equal_approx(light_energy_scale, clamped):
			return
		light_energy_scale = clamped
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_button := rebuild

var _rebuild_queued := false
var _generated_count := 0


func _ready() -> void:
	if preview_in_editor or not Engine.is_editor_hint():
		rebuild()
	else:
		clear_generated()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if Engine.is_editor_hint() and not preview_in_editor:
		clear_generated()
		return
	rebuild()


func clear_generated() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META):
			remove_child(child)
			if is_inside_tree() and not Engine.is_editor_hint():
				child.queue_free()
			else:
				child.free()
	_generated_count = 0


func get_generated_count() -> int:
	return _generated_count


func _resolve_sprout_scene() -> PackedScene:
	if sprout_scene != null:
		return sprout_scene
	if ResourceLoader.exists(DEFAULT_SPROUT_SCENE_PATH):
		return ResourceLoader.load(DEFAULT_SPROUT_SCENE_PATH) as PackedScene
	return null


func rebuild() -> void:
	clear_generated()
	if Engine.is_editor_hint() and not preview_in_editor:
		return

	var packed := _resolve_sprout_scene()
	if packed == null:
		push_warning("Level37_1SproutRing3D: sprout_scene could not be loaded.")
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	var count := clampi(sprout_count, 1, 32)
	var s_min := minf(scale_min, scale_max)
	var s_max := maxf(scale_min, scale_max)
	var base_rad := deg_to_rad(angle_offset_deg)

	match ring_mode:
		RingMode.DOUBLE_ROW:
			var pairs := maxi(1, int(ceil(float(count) * 0.5)))
			var placed := 0
			for i in pairs:
				var t := 0.5 if pairs == 1 else float(i) / float(pairs - 1)
				var z_pos := lerpf(-row_length * 0.5, row_length * 0.5, t)
				for side in [-1.0, 1.0]:
					if placed >= count:
						break
					var jitter_z := rng.randf_range(-0.18, 0.18)
					var jitter_x := rng.randf_range(-0.10, 0.10)
					var pos := Vector3(side * radius + jitter_x, 0.0, z_pos + jitter_z)
					var yaw := (PI * 0.5 if side < 0.0 else -PI * 0.5) + rng.randf_range(-0.45, 0.45)
					var uni_scale := rng.randf_range(s_min, s_max)
					_spawn_sprout(packed, "SproutRow_%02d" % placed, pos, yaw, uni_scale)
					placed += 1
		RingMode.DUAL_RING:
			var inner_count := maxi(1, count / 2)
			var outer_count := maxi(0, count - inner_count)
			for i in inner_count:
				var ang := base_rad + (TAU * float(i) / float(inner_count))
				var r := radius + rng.randf_range(-0.08, 0.08)
				var pos := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
				var yaw := -ang + rng.randf_range(-0.35, 0.35)
				var uni_scale := rng.randf_range(maxf(s_min, 1.05), maxf(s_max, 1.15))
				_spawn_sprout(packed, "SproutInner_%02d" % i, pos, yaw, uni_scale)
			for j in outer_count:
				var ang := base_rad + (TAU * (float(j) + 0.5) / float(maxi(1, outer_count)))
				var r := outer_radius + rng.randf_range(-0.12, 0.12)
				var pos := Vector3(cos(ang) * r, outer_y_offset, sin(ang) * r)
				var yaw := -ang + rng.randf_range(-0.45, 0.45)
				var uni_scale := rng.randf_range(s_min, minf(s_max, 1.08))
				_spawn_sprout(packed, "SproutOuter_%02d" % j, pos, yaw, uni_scale)
		_:
			# RingMode.RING
			for i in count:
				var ang := base_rad + (TAU * float(i) / float(count))
				var r := radius + rng.randf_range(-0.12, 0.12)
				var pos := Vector3(cos(ang) * r, 0.0, sin(ang) * r)
				var yaw := -ang + rng.randf_range(-0.4, 0.4)
				var uni_scale := rng.randf_range(s_min, s_max)
				_spawn_sprout(packed, "SproutRing_%02d" % i, pos, yaw, uni_scale)


func _spawn_sprout(
	packed: PackedScene,
	node_name: String,
	pos: Vector3,
	yaw: float,
	uni_scale: float
) -> void:
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	inst.name = node_name
	inst.position = pos
	inst.rotation = Vector3(0.0, yaw, 0.0)
	inst.scale = Vector3.ONE * uni_scale
	inst.set_meta(GENERATED_META, true)

	# Strictly preserve tuned deep-crimson low-spill light profile
	var glow_light := inst.get_node_or_null("SproutGlowLight") as OmniLight3D
	if glow_light != null:
		glow_light.light_color = TUNED_LIGHT_COLOR
		glow_light.light_energy = TUNED_LIGHT_ENERGY * light_energy_scale
		glow_light.omni_range = TUNED_LIGHT_RANGE
		glow_light.omni_attenuation = TUNED_LIGHT_ATTENUATION

	add_child(inst)
	_generated_count += 1
