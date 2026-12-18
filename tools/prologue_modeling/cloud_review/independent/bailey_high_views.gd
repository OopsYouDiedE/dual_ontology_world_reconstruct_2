extends RefCounted
const SHOTS=[
	{"key":"high-climb","s":37.4,"x":0.70,"target":Vector3(0,5.58,-42.0),"fov":74.0},
	{"key":"high-return","s":43.15,"x":0.0,"target":Vector3(0.62,5.20,-37.6),"fov":74.0},
]
static func sample(camera:Camera3D,key:String,world:PhysicsDirectSpaceState3D)->bool:
	var spec:Dictionary={}
	for c in SHOTS:
		if c.key==key:spec=c
	if spec.is_empty():return false
	var x:float=spec.x
	var ss:float=spec.s
	var r:=world.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,6.7,-ss),Vector3(x,4.6,-ss)))
	if r.is_empty():return false
	camera.fov=spec.fov
	camera.global_position=r.position+Vector3.UP*1.58
	camera.look_at(spec.target,Vector3.UP)
	return true
static func framing(cam:Camera3D,keys:Array)->void:
	var rect:=cam.get_viewport().get_visible_rect()
	for v:Vector3 in keys:
		var px:=cam.unproject_position(v)
		print("VIEW_KEY point=",v," pixel=",px," in_rect=",rect.has_point(px) and not cam.is_position_behind(v))
