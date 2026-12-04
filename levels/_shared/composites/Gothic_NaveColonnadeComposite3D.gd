@tool
class_name GothicNaveColonnadeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## Parametric composite entity for the Public Nave Gothic colonnade bays:
## clustered piers, pointed nave arcades, triforium gallery, clerestory windows,
## and hanging nave lanterns along both west and east aisles.

const PierScript := preload("res://world/hall/gothic/GothicPier3D.gd")
const ArcadeScript := preload("res://world/hall/gothic/GothicNaveArcade3D.gd")
const TriforiumScript := preload("res://world/hall/gothic/GothicTriforium3D.gd")
const ClerestoryScript := preload("res://world/hall/gothic/GothicClerestory3D.gd")
const LanternScript := preload("res://world/hall/props/HallLantern3D.gd")

@export_group("Array Layout")
@export_range(1, 24) var count: int = 5:
	set(v):
		count = maxi(1, v)
		shape_changed()
@export_range(1.5, 12.0, 0.05) var spacing: float = 4.0:
	set(v):
		spacing = maxf(1.5, v)
		shape_changed()
@export var seed: int = 42:
	set(v):
		seed = v
		mesh_changed()
@export var part_scene: PackedScene:
	set(v):
		part_scene = v
		mesh_changed()

@export_group("Hall Dimensions")
@export var west_x: float = 11.59:
	set(v):
		west_x = v
		shape_changed()
@export var east_x: float = 20.41:
	set(v):
		east_x = v
		shape_changed()
@export var start_z: float = 5.0:
	set(v):
		start_z = v
		shape_changed()
@export var triforium_y: float = 5.6:
	set(v):
		triforium_y = v
		mesh_changed()
@export var clerestory_y: float = 7.7:
	set(v):
		clerestory_y = v
		mesh_changed()
@export var lantern_y: float = 3.1:
	set(v):
		lantern_y = v
		mesh_changed()
@export var lantern_inset_x: float = 0.40:
	set(v):
		lantern_inset_x = v
		mesh_changed()

@export_group("Sub-Assembly Toggles")
@export var include_piers: bool = true:
	set(v):
		include_piers = v
		mesh_changed()
@export var include_arcades: bool = true:
	set(v):
		include_arcades = v
		mesh_changed()
@export var include_triforium: bool = true:
	set(v):
		include_triforium = v
		mesh_changed()
@export var include_clerestory: bool = true:
	set(v):
		include_clerestory = v
		mesh_changed()
@export var include_lanterns: bool = true:
	set(v):
		include_lanterns = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [count, spacing, west_x, east_x, start_z]

func plan_outline() -> PackedVector2Array:
	var z_end := start_z + float(count) * spacing
	return PackedVector2Array([
		to_plan(Vector3(west_x - 0.5, 0.0, start_z)),
		to_plan(Vector3(east_x + 0.5, 0.0, start_z)),
		to_plan(Vector3(east_x + 0.5, 0.0, z_end)),
		to_plan(Vector3(west_x - 0.5, 0.0, z_end)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed

	if include_piers:
		for i in count + 1:
			var z := start_z + float(i) * spacing
			var pw := _make_piece(PierScript, "PierW%d" % i, Vector3(west_x, 0.0, z), 1.0)
			var pe := _make_piece(PierScript, "PierE%d" % i, Vector3(east_x, 0.0, z), -1.0)
			add_child(pw)
			add_child(pe)

	if include_arcades:
		for i in count:
			var z := start_z + float(i) * spacing
			var aw := _make_piece(ArcadeScript, "ArcadeW%d" % i, Vector3(west_x, 0.0, z), 1.0)
			var ae := _make_piece(ArcadeScript, "ArcadeE%d" % i, Vector3(east_x, 0.0, z), -1.0)
			add_child(aw)
			add_child(ae)

	if include_triforium:
		for i in count:
			var z := start_z + (float(i) + 0.5) * spacing
			var tw := _make_piece(TriforiumScript, "TriforiumW%d" % i, Vector3(west_x, triforium_y, z), 1.0)
			var te := _make_piece(TriforiumScript, "TriforiumE%d" % i, Vector3(east_x, triforium_y, z), -1.0)
			add_child(tw)
			add_child(te)

	if include_clerestory:
		for i in count:
			var z := start_z + (float(i) + 0.5) * spacing
			var cw := _make_piece(ClerestoryScript, "ClerestoryW%d" % i, Vector3(west_x, clerestory_y, z), 1.0)
			var ce := _make_piece(ClerestoryScript, "ClerestoryE%d" % i, Vector3(east_x, clerestory_y, z), -1.0)
			if "variant" in cw:
				cw.set("variant", (i + abs(seed)) % 4)
			if "variant" in ce:
				ce.set("variant", (i + 2 + abs(seed) + rng.randi_range(0, 0)) % 4)
			add_child(cw)
			add_child(ce)

	if include_lanterns and count > 1:
		for i in range(1, count):
			var z := start_z + float(i) * spacing
			var lw := _make_piece(LanternScript, "LanternW%d" % (i - 1), Vector3(west_x + lantern_inset_x, lantern_y, z), 1.0)
			var le := _make_piece(LanternScript, "LanternE%d" % (i - 1), Vector3(east_x - lantern_inset_x, lantern_y, z), -1.0)
			add_child(lw)
			add_child(le)

func _make_piece(script_res: Script, node_name: String, pos: Vector3, inward_dir: float) -> Node3D:
	var inst: Node3D
	if part_scene != null and script_res == PierScript:
		var candidate := part_scene.instantiate()
		if candidate is Node3D:
			inst = candidate as Node3D
		else:
			if candidate != null:
				candidate.free()
			inst = script_res.new()
	else:
		inst = script_res.new()
	inst.set_meta(GENERATED_META, true)
	inst.name = node_name
	inst.position = pos
	if "inward" in inst:
		inst.set("inward", inward_dir)
	return inst
