@tool
class_name Level0TrofferGrid3D
extends Node3D
## Configurable @tool composite entity that arrays atomic `fluorescent_troffer.tscn`
## ceiling fixtures in a rows x cols grid with deterministic off/flicker ratios.

const GENERATED_CONTAINER_NAME := "_GeneratedTrofferGrid"
const DEFAULT_PART_SCENE_PATH := "res://levels/backrooms/level_0/parts/fluorescent_troffer.tscn"

@export var part_scene: PackedScene = preload("res://levels/backrooms/level_0/parts/fluorescent_troffer.tscn"):
	set(v):
		part_scene = v
		_schedule_rebuild()

@export_range(1, 16, 1) var rows: int = 3:
	set(v):
		var clamped := maxi(1, v)
		if rows == clamped:
			return
		rows = clamped
		_schedule_rebuild()

@export_range(1, 16, 1) var cols: int = 3:
	set(v):
		var clamped := maxi(1, v)
		if cols == clamped:
			return
		cols = clamped
		_schedule_rebuild()

@export var spacing: Vector2 = Vector2(3.6, 3.6):
	set(v):
		var clamped := Vector2(maxf(0.8, v.x), maxf(0.8, v.y))
		if spacing.is_equal_approx(clamped):
			return
		spacing = clamped
		_schedule_rebuild()

@export_range(0.0, 1.0, 0.05) var off_ratio: float = 0.12:
	set(v):
		var clamped := clampf(v, 0.0, 1.0)
		if is_equal_approx(off_ratio, clamped):
			return
		off_ratio = clamped
		_schedule_rebuild()

@export_range(0.0, 1.0, 0.05) var flicker_ratio: float = 0.25:
	set(v):
		var clamped := clampf(v, 0.0, 1.0)
		if is_equal_approx(flicker_ratio, clamped):
			return
		flicker_ratio = clamped
		_schedule_rebuild()

@export var rng_seed: int = 4096:
	set(v):
		if rng_seed == v:
			return
		rng_seed = v
		_schedule_rebuild()

@export_group("Lighting & Layout")
@export_range(0.0, 4.0, 0.05) var light_energy: float = 1.15:
	set(v):
		var clamped := maxf(0.0, v)
		if is_equal_approx(light_energy, clamped):
			return
		light_energy = clamped
		_schedule_rebuild()

@export var light_color: Color = Color(1.0, 0.955, 0.81):
	set(v):
		if light_color.is_equal_approx(v):
			return
		light_color = v
		_schedule_rebuild()

@export_range(2.0, 16.0, 0.25) var omni_range: float = 8.0:
	set(v):
		var clamped := clampf(v, 2.0, 16.0)
		if is_equal_approx(omni_range, clamped):
			return
		omni_range = clamped
		_schedule_rebuild()

@export var alternate_yaw_90: bool = false:
	set(v):
		if alternate_yaw_90 == v:
			return
		alternate_yaw_90 = v
		_schedule_rebuild()

@export_tool_button("Rebuild") var rebuild_btn := rebuild

var _rebuild_queued: bool = false


func _ready() -> void:
	rebuild()


func _schedule_rebuild() -> void:
	if not is_inside_tree():
		return
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_run_queued_rebuild.call_deferred()


func _run_queued_rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	rebuild()


func clear_grid() -> void:
	var existing := get_node_or_null(GENERATED_CONTAINER_NAME)
	if existing != null:
		remove_child(existing)
		existing.queue_free()


func rebuild() -> void:
	clear_grid()

	var scene_to_use := part_scene
	if scene_to_use == null:
		scene_to_use = ResourceLoader.load(DEFAULT_PART_SCENE_PATH) as PackedScene
	if scene_to_use == null:
		return

	var container := Node3D.new()
	container.name = GENERATED_CONTAINER_NAME
	container.set_meta(&"_structure_generated", true)
	add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed

	var half_x := float(cols - 1) * 0.5
	var half_z := float(rows - 1) * 0.5
	var total := rows * cols
	var off_count := 0
	var flicker_count := 0

	for r in rows:
		for c in cols:
			var inst := scene_to_use.instantiate() as Node3D
			if inst == null:
				continue
			inst.name = "Troffer_r%d_c%d" % [r, c]
			inst.position = Vector3(
				(float(c) - half_x) * spacing.x,
				0.0,
				(float(r) - half_z) * spacing.y
			)
			if alternate_yaw_90 and ((r + c) % 2 == 1):
				inst.rotation.y = PI * 0.5
			inst.set_meta(&"_structure_generated", true)
			container.add_child(inst)

			var roll := rng.randf()
			var powered := roll >= off_ratio
			var flickering := powered and (roll < minf(1.0, off_ratio + flicker_ratio))
			if not powered:
				off_count += 1
			elif flickering:
				flicker_count += 1

			# Ensure at least one fixture remains lit when off_ratio < 1.0
			if not powered and off_count >= total and off_ratio < 1.0:
				powered = true
				off_count -= 1

			if "light_color" in inst:
				inst.set("light_color", light_color)
			if "light_energy" in inst:
				inst.set("light_energy", light_energy)
			if "flicker_enabled" in inst:
				inst.set("flicker_enabled", flickering)
			if "flicker_seed" in inst:
				inst.set("flicker_seed", rng.randf_range(0.0, 24.0))
			if "flicker_speed" in inst:
				inst.set("flicker_speed", rng.randf_range(8.5, 13.5))
			if "is_on" in inst:
				inst.set("is_on", powered)

			var omni := inst.get_node_or_null("TrofferLight") as OmniLight3D
			if omni != null:
				omni.omni_range = omni_range
				omni.omni_attenuation = 1.35
