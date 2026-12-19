extends RefCounted
static func shift(s:float)->float:
	return 2.05*s/16. if s<16. else (2.05 if s<=24. else maxf(0.,2.05*(42.2-s)/18.2))
static func place(stage:Node3D,active:String)->bool:
	var lead_name:="DetectiveRig" if active=="detective" else "QuerRig"
	var extra_name:="QuerRig" if active=="detective" else "DetectiveRig"
	var cast:=stage.get_node_or_null("Characters")
	if cast==null:return false
	var lead:=cast.get_node_or_null(lead_name) as Node3D
	var extra:=cast.get_node_or_null(extra_name) as Node3D
	if lead==null or extra==null:return false
	var s:=19.15 if active=="detective" else 20.35
	var x:=shift(s)-3.08
	var world := stage.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var w := world.direct_space_state
	var h:=w.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,2.65,-s),Vector3(x,2.25,-s)))
	if h.is_empty() or not is_instance_valid(h.collider) or h.collider.get_parent() == null:
		return false
	if not String(h.collider.get_parent().name).begins_with("west_"): return false
	if not extra.find_children("*","CollisionObject3D",true,false).is_empty(): return false
	lead.hide()
	extra.global_position=h.position+Vector3.UP*.006
	extra.rotation.y=deg_to_rad(106 if active=="detective" else 116)
	extra.show()
	print("DRESS active=",active," hidden=",lead_name," staged=",extra_name," footprint=",extra.global_position," floor=",h.collider.get_parent().name)
	return true
