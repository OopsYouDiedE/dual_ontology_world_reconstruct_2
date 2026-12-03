extends SceneTree
## Verifies the procedural Notre-Dame de Paris cathedral recipe decomposition
## (11 RecipeCathedral* pieces registered in catalog.json) and its assembled
## LevelStructure3D scene (levels/_shared/structures/notre_dame_cathedral.tscn).

const ComponentFactory := preload("res://world/building/recipes/Shared/ComponentFactory.gd")
const SCENE_PATH := "res://levels/_shared/structures/notre_dame_cathedral.tscn"

const EXPECTED_IDS := [
	"RecipeCathedralPortalBay",
	"RecipeCathedralKingsGallery",
	"RecipeCathedralWestRoseTier",
	"RecipeCathedralGrandGallery",
	"RecipeCathedralBellTower",
	"RecipeCathedralNaveBay",
	"RecipeCathedralCrossingBay",
	"RecipeCathedralTranseptFacade",
	"RecipeCathedralCrossingSpire",
	"RecipeCathedralApseChevet",
	"RecipeCathedralFlyingButtress",
	"RecipeCathedralGrandOrgan",
]

var failed := 0

func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		failed += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var catalog := ComponentFactory.load_catalog()
	var by_id := {}
	for entry in catalog.get("items", []):
		if entry is Dictionary and entry.has("id"):
			by_id[str(entry.id)] = entry

	for id in EXPECTED_IDS:
		var has_entry := by_id.has(id)
		check(has_entry, "catalog.json registers %s" % id)
		if not has_entry:
			continue
		var node := ComponentFactory.create_entry(by_id[id])
		check(node != null, "ComponentFactory instantiates %s" % id)
		if node != null:
			root.add_child(node)
			await process_frame
			var meshes := node.find_children("*", "MeshInstance3D", true, false)
			check(meshes.size() > 0, "%s generates non-empty meshes (%d)" % [id, meshes.size()])
			root.remove_child(node)
			node.queue_free()

	check(ResourceLoader.exists(SCENE_PATH), "assembled cathedral scene exists at %s" % SCENE_PATH)
	if ResourceLoader.exists(SCENE_PATH):
		var scene := (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
		root.add_child(scene)
		await process_frame
		await process_frame
		check(scene is LevelStructure3D, "root node is LevelStructure3D")
		for sub in ["WestFacadeAssembly", "NaveAssembly", "TranseptSpireAssembly", "ChoirApseButtressAssembly"]:
			var asm := scene.get_node_or_null(sub)
			check(asm is StructureAssembly3D, "contains StructureAssembly3D sub-assembly %s" % sub)
		var all_meshes := scene.find_children("*", "MeshInstance3D", true, false)
		check(all_meshes.size() >= 200, "assembled cathedral builds complete modular meshes (%d)" % all_meshes.size())
		scene.queue_free()

	quit(1 if failed > 0 else 0)
