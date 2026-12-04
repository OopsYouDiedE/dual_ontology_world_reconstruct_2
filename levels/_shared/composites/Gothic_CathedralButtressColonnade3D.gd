@tool
class_name GothicCathedralButtressColonnade3D
extends "res://world/structure/StructurePiece3D.gd"
## Parametric composite entity for Notre-Dame flying buttress arrays (nave paired bays,
## choir paired bays, and radial chevet apse buttresses).

const ButtressRecipe := preload("res://world/building/recipes/Cathedral/RecipeCathedralFlyingButtress.gd")

@export_group("Array Layout")
@export_range(0, 32) var count: int = 7:
	set(v):
		count = maxi(0, v)
		shape_changed()
@export_range(1.0, 24.0, 0.1) var spacing: float = 6.0:
	set(v):
		spacing = maxf(1.0, v)
		shape_changed()
@export var seed: int = 101:
	set(v):
		seed = v
		mesh_changed()
@export var part_scene: PackedScene:
	set(v):
		part_scene = v
		mesh_changed()

@export_group("Nave & Choir Rows")
@export var nave_start_x: float = -49.0:
	set(v):
		nave_start_x = v
		shape_changed()
@export_range(0, 24) var choir_count: int = 4:
	set(v):
		choir_count = maxi(0, v)
		shape_changed()
@export var choir_start_x: float = 13.0:
	set(v):
		choir_start_x = v
		shape_changed()
@export_range(2.0, 30.0, 0.1) var lateral_offset_z: float = 6.8:
	set(v):
		lateral_offset_z = maxf(2.0, v)
		shape_changed()

@export_group("Chevet Radial Ring")
@export_range(0, 16) var chevet_count: int = 5:
	set(v):
		chevet_count = maxi(0, v)
		shape_changed()
@export var chevet_center: Vector3 = Vector3(31.0, 0.0, 0.0):
	set(v):
		chevet_center = v
		shape_changed()
@export_range(2.0, 30.0, 0.1) var chevet_radius: float = 6.8:
	set(v):
		chevet_radius = maxf(2.0, v)
		shape_changed()
@export var chevet_start_deg: float = 18.0:
	set(v):
		chevet_start_deg = v
		shape_changed()
@export var chevet_step_deg: float = 36.0:
	set(v):
		chevet_step_deg = v
		shape_changed()

@export_group("Buttress Parameters")
@export var linear_span: float = 16.0:
	set(v):
		linear_span = maxf(2.0, v)
		mesh_changed()
@export var chevet_span: float = 15.2:
	set(v):
		chevet_span = maxf(2.0, v)
		mesh_changed()
@export var pier_height: float = 28.0:
	set(v):
		pier_height = maxf(4.0, v)
		mesh_changed()
@export var spring_height: float = 21.5:
	set(v):
		spring_height = maxf(2.0, v)
		mesh_changed()
@export var target_height: float = 31.8:
	set(v):
		target_height = maxf(4.0, v)
		mesh_changed()
@export var pinnacle_height: float = 8.0:
	set(v):
		pinnacle_height = maxf(0.0, v)
		mesh_changed()
@export var chevet_pinnacle_height: float = 8.5:
	set(v):
		chevet_pinnacle_height = maxf(0.0, v)
		mesh_changed()
@export var double_tier: bool = true:
	set(v):
		double_tier = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [
		count, spacing, nave_start_x, choir_count, choir_start_x,
		lateral_offset_z, chevet_count, chevet_center, chevet_radius,
		chevet_start_deg, chevet_step_deg,
	]

func plan_outline() -> PackedVector2Array:
	var min_x := nave_start_x - 2.0
	var max_x := chevet_center.x + chevet_radius + chevet_span
	var max_z := lateral_offset_z + linear_span
	return PackedVector2Array([
		to_plan(Vector3(min_x, 0.0, -max_z)),
		to_plan(Vector3(max_x, 0.0, -max_z)),
		to_plan(Vector3(max_x, 0.0, max_z)),
		to_plan(Vector3(min_x, 0.0, max_z)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	for i in chevet_count:
		var deg := chevet_start_deg + float(i) * chevet_step_deg
		var rad := deg_to_rad(deg)
		var pos := Vector3(
			chevet_center.x + sin(rad) * chevet_radius,
			chevet_center.y,
			chevet_center.z + cos(rad) * chevet_radius
		)
		var rot_y := deg_to_rad(deg - 90.0)
		var b := _spawn_buttress(
			"ChevetButtress_%d" % int(round(deg)),
			Transform3D(Basis(Vector3.UP, rot_y), pos),
			chevet_span,
			pier_height,
			22.0,
			32.0,
			false,
			chevet_pinnacle_height + rng.randf_range(-0.08, 0.08)
		)
		add_child(b)

	for i in count:
		var x := nave_start_x + float(i) * spacing
		var tag := int(round(100.0 + x))
		_add_linear_pair(x, tag, rng)

	for i in choir_count:
		var x := choir_start_x + float(i) * spacing
		var tag := int(round(100.0 + x))
		_add_linear_pair(x, tag, rng)

func _add_linear_pair(x: float, tag: int, rng: RandomNumberGenerator) -> void:
	var pin_jitter := rng.randf_range(-0.06, 0.06)
	var south := _spawn_buttress(
		"Buttress_S_%d" % tag,
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x, 0.0, lateral_offset_z)),
		linear_span,
		pier_height,
		spring_height,
		target_height,
		double_tier,
		pinnacle_height + pin_jitter
	)
	var north := _spawn_buttress(
		"Buttress_N_%d" % tag,
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 0.0, -lateral_offset_z)),
		linear_span,
		pier_height,
		spring_height,
		target_height,
		double_tier,
		pinnacle_height + pin_jitter
	)
	add_child(south)
	add_child(north)

func _spawn_buttress(
	node_name: String,
	xf: Transform3D,
	p_span: float,
	p_pier_h: float,
	p_spring_h: float,
	p_target_h: float,
	p_double_tier: bool,
	p_pinnacle_h: float
) -> Node3D:
	var inst: Node3D
	if part_scene != null:
		var candidate := part_scene.instantiate()
		if candidate is Node3D:
			inst = candidate as Node3D
		else:
			if candidate != null:
				candidate.free()
			inst = ButtressRecipe.new()
	else:
		inst = ButtressRecipe.new()
	inst.set_meta(GENERATED_META, true)
	inst.name = node_name
	inst.transform = xf
	if "recipe_parameters" in inst:
		inst.set("recipe_parameters", {
			"double_tier": p_double_tier,
			"pier_height": p_pier_h,
			"pinnacle_height": p_pinnacle_h,
			"span": p_span,
			"spring_height": p_spring_h,
			"target_height": p_target_h,
		})
	if "span" in inst:
		inst.set("span", p_span)
	if "pier_height" in inst:
		inst.set("pier_height", p_pier_h)
	if "spring_height" in inst:
		inst.set("spring_height", p_spring_h)
	if "target_height" in inst:
		inst.set("target_height", p_target_h)
	if "double_tier" in inst:
		inst.set("double_tier", p_double_tier)
	if "pinnacle_height" in inst:
		inst.set("pinnacle_height", p_pinnacle_h)
	return inst
