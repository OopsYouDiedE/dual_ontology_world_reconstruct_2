extends SceneTree
const STAGE = preload("res://levels/prologue_imperial_tower/PrologueImperialTower.tscn")
const PLAYER = preload("res://gameplay/player/ShoulderPlayer3D.gd")
var checks := 0
var failed := 0
func _initialize(): run.call_deferred()
func check(ok:bool,label:String):
	checks+=1
	if not ok:failed+=1
	print("BOUNDARY ", "PASS " if ok else "FAIL ", label)
func run():
	check(str(ProjectSettings.get_setting("application/run/main_scene")).contains("/sandbox/"),"default remains sandbox; not formal launcher")
	var stage:=STAGE.instantiate()
	root.add_child(stage)
	current_scene=stage
	var objective_signals:= []
	for val in stage.get_script().get_script_signal_list(): objective_signals.append(val.name)
	check(not objective_signals.any(func(n):return str(n).contains("completed") or str(n).contains("objective")), "no exposed narrative completion signal")
	var beat_events:Array[String]=[]
	stage.prologue_beat_reached.connect(func(b:String):beat_events.append(b))
	var p:=PLAYER.new()
	p.hero_id="detective"
	stage.add_child(p)
	await physics_frame
	await physics_frame
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var h: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(151,20,-44),Vector3(151,4,-44),1,[p.get_rid()]))
	check(not h.is_empty(),"last beat has walkable floor")
	if h.is_empty():stage.free();quit(1);return
	p.spawn_at(h.position+Vector3.UP*.06,-PI/2.0)
	for _f in 12:await physics_frame
	check(beat_events==["beat_06_imperial_tower_gate"],"engine entered last location signal exactly once")
	check(current_scene==stage,"location event did not change the current scene")
	h=space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(170.0,20,-44),Vector3(170.0,4,-44),1,[p.get_rid()]))
	check(not h.is_empty(),"independent tower-door approach floor found")
	if h.is_empty():stage.free();quit(1);return
	p.spawn_at(h.position+Vector3.UP*.06,-PI/2.0)
	for _f in 12:await physics_frame
	p.set_ai_input(Vector3.RIGHT,-PI/2.0)
	for _f in 270:await physics_frame
	var halted:Vector3=p.global_position
	for _f in 30:await physics_frame
	var wall: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p.global_position+Vector3.UP*.75,Vector3(185,p.global_position.y+.75,-44),1,[p.get_rid()]))
	print("BOUNDARY GATE BLOCK CONTACT ",wall.get("position")," collider=",wall.get("collider")," sustained_input_movement=",p.global_position.distance_to(halted))
	p.clear_ai_input()
	print("BOUNDARY STOP feet=",p.global_position," scene=",current_scene.scene_file_path," events=",beat_events)
	check(p.global_position.distance_to(halted)<.02 and not wall.is_empty() and str(wall.collider.get_path()).contains("ImperialTower") and wall.position.x-p.global_position.x>0.0,"walk approaches but does not cross tower threshold")
	check(current_scene==stage and beat_events.size()==1,"door and last location did not trigger scene transition")
	print("BOUNDARY SUMMARY ",checks," checks ",failed," failing (negative contract guards only)")
	stage.free()
	quit(0 if failed==0 else 1)
