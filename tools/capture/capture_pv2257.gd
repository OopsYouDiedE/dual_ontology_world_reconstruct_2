extends SceneTree
## Automated input for the four continuous prototype takes. See docs/trailer/README.md.
const OUT := "res://.runtime/pv2257"
var level: Node
var player: ShoulderPlayer3D
var failed := false
var frames := 0
var sample := false
var replica: Node

class TestPlayer extends ShoulderPlayer3D:
	func _is_window_focused() -> bool:
		return true

func _initialize() -> void:
	run.call_deferred()

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)

func click() -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	root.push_input(e, true)
	e.pressed = false
	root.push_input(e, true)

func verify(ok: bool, label: String) -> void:
	print("CHECK ", label, " ", ok, " ", player.global_position)
	if not ok:
		failed = true

func run() -> void:
	root.get_node("WindowFocusMouseGuard").disable_mouse_capture()
	sample = "--sample" in OS.get_cmdline_user_args()
	root.size = Vector2i(1280,720)
	for id in ["passage_camera", "umbrella", "grapple_rope", "water_seesaw"]:
		var folder: String = OUT + "/" + id
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
		level = load("res://interactables/props/%s/test_%s.tscn" % [id,id]).instantiate()
		player = level.get_node("Player")
		player.set_script(TestPlayer)
		root.add_child(level)
		current_scene = level
		for j in 24:
			await process_frame
		var length: int = {"passage_camera": 420, "umbrella": 180, "grapple_rope": 165, "water_seesaw": 165}[id]
		print("RECORD ",id)
		for i in length:
			match id:
				"passage_camera": photo(i)
				"umbrella": glide(i)
				"grapple_rope": hook(i)
				"water_seesaw": water(i)
			if i%30==0:
				print("FRAME ",i," ", player.global_position)
			await RenderingServer.frame_post_draw
			if not sample or i%15==0:
				var err := root.get_texture().get_image().save_jpg(folder+"/%04d.jpg" % i,0.96)
				if err != OK:
					push_error(error_string(err))
					quit(1)
					return
				frames += 1
			await process_frame
		verify(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "cursor free")
		level.queue_free()
		await process_frame
		await process_frame
	print("SAVED ", frames, " failed=",failed)
	quit(1 if failed else 0)

func photo(i: int) -> void:
	var cam: Node = level.get_node("PassageCamera")
	if i==18: key(KEY_E)
	if i==54: click()
	if i==75: verify(cam.negative != null and cam._image != null, "photograph")
	if i>=78 and i<=127:
		player.yaw = PI*smoothstep(78.0,127.0,i)
	if i==129: player.set_ai_input(Vector3.BACK)
	if i>129 and i<193 and player.position.z>6.0: player.clear_ai_input()
	if i==193:
		player.clear_ai_input()
		verify(cam.preview.visible,"wall preview")
	if i==207: click()
	if i==219:
		replica = cam.room.get_node_or_null("Ball") if cam.room else null
		verify(replica != null,"develop")
	if i==220: player.set_ai_input(Vector3.BACK)
	if i>220 and i<303 and player.position.z>10.85: player.clear_ai_input()
	if i==303:
		player.clear_ai_input()
		verify(player.position.z>10.8 and player.is_on_floor(),"enter")
		level.runtime.refresh_interactions()
		key(KEY_E)
	if i==321: verify(replica != null and player.held_two_handed==replica,"pick up replica")
	if i>=327 and i<=369: player.yaw = PI*(1.0-smoothstep(327.0,369.0,i))
	if i==360: player.set_ai_input(Vector3.FORWARD)
	if i==415:
		player.clear_ai_input()
		verify(replica != null and player.held_two_handed==replica and player.position.z<9.9,"bring it out")

func glide(i: int) -> void:
	if i==12: key(KEY_E)
	if i==32: player.set_ai_input(Vector3.FORWARD)
	if i==52: key(KEY_SPACE)
	if i==69: click()
	if i==84: verify(level.get_node("Umbrella").opened and not player.is_on_floor(),"glide")
	if i==112: player.clear_ai_input()
	if i==125: click()
	if i==148: verify(player.is_on_floor() and player.position.y>1.4, "land on platform")

func hook(i: int) -> void:
	if i==16: key(KEY_E)
	if i>=32 and i<=60: player.pitch = lerpf(-0.1,0.39,smoothstep(32.0,60.0,i))
	if i==74:
		click()
		player.set_ai_input(Vector3.FORWARD)
	if i==87: verify(level.get_node("GrappleRope").attached and player.position.y>0.8,"swing")
	if i==98: key(KEY_SPACE)
	if i>=92 and i<=124: player.pitch = lerpf(0.39,-0.3,smoothstep(92.0,124.0,i))
	if i==133: player.clear_ai_input()

func water(i: int) -> void:
	if i==15: key(KEY_E)
	if i==46: key(KEY_SPACE)
	if i==97:
		verify(player.water_release_ready(),"release")
		key(KEY_Q)
	if i>=98 and i<=128: player.pitch = lerpf(-0.36,0.55,smoothstep(98.0,128.0,i))
	if i==115: verify(level.get_node("Ball").position.y>1.0, "water lift")
