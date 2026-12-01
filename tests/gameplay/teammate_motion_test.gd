extends SceneTree
## A staged teammate acts what he does: walk / run clips matched to real movement, a human
## turn rate, the acted wind-up of a blind spot, a held route beat, and collapse / recovery.
## <godot> --headless --path . -s res://tests/gameplay/teammate_motion_test.gd

const Teammate := preload("res://gameplay/crew/StagedTeammate3D.gd")
const Route := preload("res://world/actors/ActorRoute3D.gd")
const Beat := preload("res://world/actors/ActorBeat3D.gd")

var failed := 0
var passed := 0
var world: Node3D
var hale: CharacterBody3D
var mistakes: Array = []

class Level extends Node:
	var said: Array = []
	func actor_say(_actor: Node, text: String) -> void:
		said.append(text)

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("PASS  ", what)
	else:
		failed += 1
		print("FAIL  ", what)

func _initialize() -> void:
	_run.call_deferred()

func seconds(t: float) -> void:
	var frames := int(ceil(t * Engine.physics_ticks_per_second))
	for i in frames:
		await physics_frame

func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	world.add_child(ground)
	var route := Route.new()
	route.name = "Route"
	world.add_child(route)
	var beats := [
		["Look", Vector3(0, 0, 3), false, "", 1.2, "watch_plate"],
		["Watch", Vector3(3, 0, 3), true, "Rule-08", 0.0, ""],
		["End", Vector3(3, 0, 6), false, "", 0.0, ""],
	]
	for b in beats:
		var beat := Beat.new()
		beat.name = b[0]
		beat.position = b[1]
		beat.is_rule_mistake = b[2]
		beat.rule_tag = b[3]
		beat.foreshadow_sec = 3.0 if b[2] else 0.0
		beat.hold_sec = b[4]
		beat.pose = b[5]
		route.add_child(beat)
		beat.owner = world  # unowned children of a structure piece count as generated and are rebuilt away
	hale = Teammate.new()
	hale.name = "Hale"
	world.add_child(hale)
	hale.route_path = hale.get_path_to(route)
	var level := Level.new()
	world.add_child(level)
	hale.level = level
	hale.mistake_happened.connect(func(rid): mistakes.append(rid))
	await seconds(0.3)

	check(hale.current_clip() == &"idle", "standing still he idles (clip %s)" % hale.current_clip())

	# Walking: the walk clip plays while he really moves, and he turns instead of snapping.
	hale.on_teammate_order("go_here", {"point": Vector3(-4, 0, 0)})
	await seconds(0.05)
	var yaw_after_first_frames := absf(angle_difference(hale.rotation.y, atan2(-4.0, 0.0)))
	check(yaw_after_first_frames > 0.5, "he turns towards a new heading over time (%.2f rad still to go after 0.05 s)" % yaw_after_first_frames)
	await seconds(1.0)
	var v := hale.get_real_velocity()
	check(hale.current_clip() == &"walk" and Vector2(v.x, v.z).length() > 1.0, "walking: clip %s at %.2f m/s" % [hale.current_clip(), Vector2(v.x, v.z).length()])
	check(absf(angle_difference(hale.rotation.y, atan2(-4.0, 0.0))) < 0.2, "he faces where he walks")
	await seconds(4.0)
	check(hale.state == hale.State.HOLD and hale.global_position.distance_to(Vector3(-4, 0, 0)) < 0.6 and hale.current_clip() == &"idle",
		"he arrives, stops and idles (%.2f m off, clip %s)" % [hale.global_position.distance_to(Vector3(-4, 0, 0)), hale.current_clip()])

	# Far away he runs, and the run clip plays.
	hale.on_teammate_order("go_here", {"point": Vector3(14, 0, 0)})
	await seconds(1.5)
	v = hale.get_real_velocity()
	check(hale.current_clip() == &"run" and Vector2(v.x, v.z).length() > 3.5, "far goal: clip %s at %.2f m/s" % [hale.current_clip(), Vector2(v.x, v.z).length()])
	await seconds(5.0)
	check(hale.state == hale.State.HOLD and hale.current_clip() == &"idle", "he slows to a stop at the far goal")

	# Route: a held beat is acted in its pose, then he walks on; a mistake beat is acted too.
	hale.global_position = Vector3(0, 0, 0.5)
	hale.reset_staging()
	hale.start_patrol()
	await seconds(2.4)
	check(hale.state == hale.State.PATROL and hale.current_clip() == &"watch_plate" and hale.global_position.distance_to(Vector3(0, 0, 3)) < 0.6,
		"route beat with hold_sec: he stands at it in its pose (clip %s)" % hale.current_clip())
	await seconds(1.6)
	check(hale.current_clip() == &"walk", "after the hold he walks on (clip %s)" % hale.current_clip())
	var waited := 0.0
	while hale.state != hale.State.WINDUP and waited < 6.0:
		await seconds(0.1)
		waited += 0.1
	await seconds(0.4)
	check(hale.state == hale.State.WINDUP and hale.current_clip() == &"signal" and hale.telegraph >= 2.0,
		"blind spot 08 wind-up is acted (state %d, clip %s, %.1f s left)" % [hale.state, hale.current_clip(), hale.telegraph])
	check(hale.global_position.distance_to(Vector3(3, 0, 3)) < 0.6, "he stands at the beat while he winds up")
	hale.on_teammate_order("stop", {})
	await seconds(0.8)
	check(hale.state == hale.State.PATROL and hale.current_clip() == &"walk", "stopped in time he walks on along the route (clip %s)" % hale.current_clip())
	await seconds(3.0)
	check(mistakes.is_empty() and hale.global_position.distance_to(Vector3(3, 0, 6)) < 0.8, "he finishes the route without the mistake")

	# Collapse: stagger, down on his knees, up again, walks back by himself.
	hale.global_position = Vector3(0, 0, 0)
	hale.reset_staging()
	hale.on_teammate_order("hold", {})
	await seconds(0.2)
	var got_back := [false]
	hale.recovered.connect(func(): got_back[0] = true)
	hale.collapse(Vector3(0, 0, -3), 1.5)
	await seconds(0.3)
	check(hale.is_down and hale.state == hale.State.DOWN and hale.current_clip() == &"ward", "collapse: he staggers first (clip %s)" % hale.current_clip())
	var head_before := _head_height()
	await seconds(1.6)
	var head_down := _head_height()
	check(hale.is_down and hale.current_clip() == &"repair" and head_down < head_before - 0.4,
		"he is down on his knees: head %.2f m -> %.2f m (clip %s)" % [head_before, head_down, hale.current_clip()])
	check(hale.global_position.distance_to(Vector3.ZERO) < 0.3 and hale.teammate_orders().size() == 1, "he stays where he fell and takes no orders but a word")
	await seconds(1.6)
	check(not hale.is_down and hale.state == hale.State.RETURN and _head_height() > head_before - 0.2, "he gets back on his feet (head %.2f m)" % _head_height())
	await seconds(0.6)
	check(hale.current_clip() == &"walk", "and walks back by himself (clip %s)" % hale.current_clip())
	await seconds(3.0)
	check(got_back[0] and hale.state == hale.State.HOLD and hale.global_position.distance_to(Vector3(0, 0, -3)) < 0.6, "recovered where he was sent")

	print("teammate_motion_test: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)

func _head_height() -> float:
	var model := hale.get_node("Model")
	var skel: Skeleton3D = model.get_meta("skeleton")
	for i in skel.get_bone_count():
		if skel.get_bone_name(i).to_lower().ends_with("head"):
			return (skel.global_transform * skel.get_bone_global_pose(i)).origin.y
	return 0.0
