extends RefCounted
const DEFS: Array[Dictionary]=[
	{"name":"TimberInn_Lower", "lift":1.75, "x0":-11.10,"x1":-3.99,"z0":-17.85,"z1":-6.15,"base":-0.95,"cap":1.37,"s":12.0,"threshold":.42,"door":"entrance apron"},
	{"name":"TimberInn_Upper", "lift":1.75, "x0":-11.10,"x1":-3.99,"z0":-33.85,"z1":-22.15,"base":1.15,"cap":3.77,"s":28.0,"threshold":.42,"door":"entrance apron"},
	{"name":"RedBrickTealBuilding_Lower_RecessTrial","lift":2.10,"x0":5.31,"x1":11.17,"z0":-19.85,"z1":-8.15,"base":-0.95,"cap":2.00,"s":14.0,"threshold":.36,"door":"double-leaf threshold"},
	{"name":"RedBrickTealBuilding_Upper_RecessTrial","lift":2.10,"x0":5.31,"x1":11.17,"z0":-35.85,"z1":-24.15,"base":1.15,"cap":4.40,"s":30.0,"threshold":.36,"door":"double-leaf threshold"},
]
static func block(parent:Node3D,key:String,lo:Vector3,hi:Vector3,finish:StandardMaterial3D):
	var m:=MeshInstance3D.new()
	m.name=key
	var box:=BoxMesh.new()
	box.size=hi-lo
	m.mesh=box
	m.material_override=finish
	parent.add_child(m)
	m.global_position=(lo+hi)*.5
	m.create_trimesh_collision()
static func grade(s:float)->float:
	if s<=16.:return .24*(s-6.)
	if s<=24.:return 2.4
	return 2.4+.25*(s-24.)
static func apply(stage:Node3D, verify: bool = true):
	var stone:=StandardMaterial3D.new()
	stone.albedo_color=Color("#5d5a53")
	stone.roughness=.9
	var cap:=StandardMaterial3D.new()
	cap.albedo_color=Color("#827a68")
	cap.roughness=.79
	for d in DEFS:
		var n:=stage.find_child(d.name,true,false) as Node3D
		if not is_instance_valid(n):
			push_error("missing building "+d.name)
			continue
		var before:=n.global_position.y+float(d.threshold)
		var cap_datum:=n.global_position.y+float(d.lift)+(.92 if d.name.begins_with("RedBrick") else 1.50)
		n.global_position.y+=float(d.lift)
		var after:=n.global_position.y+float(d.threshold)
		var s:float=d.s
		var plinth:=Node3D.new()
		plinth.name="ElevatedFooting_"+d.name
		stage.add_child(plinth)
		block(plinth,"DeepBackedMasonry",Vector3(d.x0,d.base,d.z0),Vector3(d.x1,d.cap,d.z1),stone)
		block(plinth,"CapBand",Vector3(d.x0-.025,d.cap-.09,d.z0-.025),Vector3(d.x1+.025,d.cap,d.z1+.025),cap)
		if not verify: continue
		var world:=stage.get_world_3d().direct_space_state
		var x:=2.05*s/16. if s<16. else (2.05 if s<=24. else maxf(0.,2.05*(42.2-s)/18.2))
		var h:=world.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,6.7,-s),Vector3(x,-.5,-s)))
		var verified_road:float=h.position.y if h.has("position") else INF
		if absf(verified_road-grade(s))>.02: push_error("road sample mismatch "+str(h))
		print("ROAD_RAY ",d.name," road=",verified_road," collider=",h.collider.get_parent().name if h.has("collider") else "none")
		print("BUILDING_DATUM ",d.name," ",d.door," y_before=",before," y_after=",after," independent_original_building_plinth_cap=",cap_datum," designed_road_y=",grade(s)," above_road_before=",before-grade(s)," above_road_after=",after-grade(s))
