extends RefCounted
## Opt-in assembly of cloud review candidates. Leaves normal launch and formal story untouched.
const P := "res://assets/architecture/prologue/cloud_review/"
const Bases := preload("res://levels/prologue_imperial_tower/BaileyBuildingBases.gd")
const Granite := preload("res://levels/prologue_imperial_tower/BaileyCarriage.gdshader")

static func mount(parent: Node3D, asset: String, label: String) -> Node3D:
	if parent == null:
		return null
	var res := load(P + asset + ".glb") as PackedScene
	if res == null:
		push_error("Prologue review asset unavailable: " + asset)
		return null
	var inst := res.instantiate()
	if not (inst is Node3D):
		if inst != null:
			inst.free()
		return null
	var part := inst as Node3D
	part.name = label
	parent.add_child(part)
	return part

static func replace(arch: Node3D, label: String, asset: String, revised: String) -> Node3D:
	var old := arch.get_node_or_null(label) as Node3D
	if old == null:
		print("[CloudPrologueReview] Skipping legacy replacement (node absent in active stage): %s" % label)
		return null
	var placement := old.transform
	arch.remove_child(old)
	old.queue_free()
	var part := mount(arch, asset, revised)
	if part == null:
		return null
	part.transform = placement
	return part

static func solid(root: Node) -> void:
	if root is MeshInstance3D:
		(root as MeshInstance3D).create_trimesh_collision()
	for child in root.get_children():
		solid(child)

static func apply(stage: Node3D) -> void:
	if stage.has_meta("cloud_review"):
		return
	var arch := stage.get_node_or_null("Architecture") as Node3D
	if arch == null:
		print("[CloudPrologueReview] Skipping apply (Architecture container missing).")
		return
	var alley := arch.get_node_or_null("SteppedAlleyKit")
	if alley != null:
		for label in ["Alley_Walkway_Stairs","Alley_Parapet_Walls","Alley_Coping_Trim","Alley_Iron_Handrails"]:
			var old := alley.find_child(label, true, false)
			if old != null:
				old.get_parent().remove_child(old)
				old.queue_free()
	var road := mount(stage, "HillAlleyRecovery", "BaileyReviewRoad")
	var road_surfaces := 0
	if road != null:
		solid(road)
		var granite := ShaderMaterial.new()
		granite.shader = Granite
		for mesh in road.find_children("road_*","MeshInstance3D",true,false):
			mesh.material_override = granite
			road_surfaces += 1
	stage.set_meta("cloud_road_surfaces", road_surfaces)
	mount(stage, "BaileyDrainVisual", "BaileyReviewDrains")
	mount(stage, "WestQuoinReturns", "BaileyReviewWestStone")
	for end in ["Lower", "Upper"]:
		var red: String = "RedBrickTealBuilding_" + end
		var east := replace(arch, red, "RedBrickTealArcade", red + "_RecessTrial")
		if east != null:
			solid(east)
			mount(east, "EastDoorJoinery", "ReviewEastJoinery")
		var timber: String = "TimberInn_" + end
		var west := replace(arch, timber, "TimberInnTerraced", timber)
		if west != null:
			stage.call("_create_trimesh_collisions_recursive", west)
	if arch.get_node_or_null("RedBrickTealBuilding_Lower_RecessTrial") != null:
		Bases.apply(stage, false)
	for group in [["BaileyCoursedFoundation","Backing"],["BaileyHighArchReturns","WingBacking"]]:
		var wall := mount(stage, group[0], group[0])
		if wall != null:
			for child in wall.get_children():
				if String(child.name).begins_with(group[1]):
					solid(child)
	var gate := replace(arch, "ArchwayGate", "ArchwayWedge", "ArchwayGate")
	if gate != null:
		stage.call("_create_trimesh_collisions_recursive", gate)
	var avenue := replace(arch, "ImperialAvenueKit", "ImperialAvenueV3", "ImperialAvenueKit")
	if avenue != null:
		stage.call("_create_trimesh_collisions_recursive", avenue)
		mount(avenue, "North02RetailSigns", "North02RetailSigns")
	stage.set_meta("cloud_review", true)
