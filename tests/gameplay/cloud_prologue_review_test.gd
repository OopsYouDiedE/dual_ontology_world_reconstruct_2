extends SceneTree
const Stage := preload("res://levels/prologue_imperial_tower/PrologueImperialTower.tscn")
const Review := preload("res://levels/prologue_imperial_tower/CloudPrologueReview.gd")
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var stage := Stage.instantiate() as Node3D
	root.add_child(stage)
	await physics_frame
	await physics_frame
	if not stage.has_meta("cloud_review"):
		Review.apply(stage)
	for i in range(3):
		await physics_frame
	var colliders_before := stage.find_children("*","CollisionObject3D",true,false).size()
	Review.apply(stage)
	var ok := colliders_before == stage.find_children("*","CollisionObject3D",true,false).size()
	ok = ok and stage.get_meta("cloud_road_surfaces", 0) == 6
	var avenue := stage.get_node("Architecture/ImperialAvenueKit")
	var signs := avenue.get_node("North02RetailSigns")
	ok = ok and signs.find_children("*","MeshInstance3D",true,false).size() == 20
	ok = ok and signs.find_children("*","CollisionObject3D",true,false).is_empty()
	var physics := stage.get_world_3d().direct_space_state
	for point: Vector2 in [Vector2(1.5375,12),Vector2(2.05,23),Vector2(1.37,30),Vector2(0.24,40)]:
		var hit := physics.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(point.x,7.0,-point.y),Vector3(point.x,-1.0,-point.y),1))
		ok = ok and not hit.is_empty()
		if not hit.is_empty():
			print("CLOUD ROAD PROBE ",hit.position," ",hit.collider.get_parent().name)
	print("CLOUD REVIEW ", "PASS" if ok else "FAIL", ": surfaces=",stage.get_meta("cloud_road_surfaces",0), " sign meshes=", signs.find_children("*","MeshInstance3D",true,false).size(), " colliders=",colliders_before)
	quit(0 if ok else 1)
