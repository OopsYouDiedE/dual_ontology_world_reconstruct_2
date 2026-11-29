extends CharacterBody3D
## The demo gallery's teammate (hall 4): Hale with his production model. He is selected and
## ordered like any object: a TeammateInteractable group in the interaction HUD whose hotspots
## are the orders below (Q calls him up from anywhere). Orders:
##   follow   – walk behind the visitor          hold    – stop where he is (also cancels)
##   go_here  – walk to the floor point the visitor is looking at
##   operate  – walk to the lever, announce it, pull it after a ≥3 s wind-up (opens the gate)
##   mistake  – the AI-rule demo: he starts a wrong move with a 4 s visible wind-up; ordering
##              hold before it ends stops him, otherwise the mistake happens (lamp flares red)
## Every risky action shows its wind-up (countdown over his head) for at least
## MIN_FORESHADOW seconds, the same floor AcademyLevelAudit enforces on AI routes.

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")
const TeammateUi := preload("res://framework/interaction/TeammateInteractable.gd")
const MIN_FORESHADOW := 3.0
const WALK := 2.4
const RUN := 4.2

enum State { HOLD, FOLLOW, GOTO, OPERATE, MISTAKE }

var level: Node  # GalleryLevel (say / toast)
var lever: Node3D  # GallerySample3D LEVER
var gate: Node  # LevelMover3D
var hazard_lamp: OmniLight3D
var state := State.HOLD
var goal := Vector3.ZERO
var telegraph := 0.0  # seconds left of the current wind-up (0 = none)
var telegraph_total := 0.0
var _after_walk := ""  # "operate" / "mistake": what to start on arrival
var _anim: AnimationPlayer
var _tag: Label3D
var _lamp_rest := Color.WHITE

func _ready() -> void:
	add_to_group(&"gallery_teammate")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.875
	add_child(shape)
	collision_layer = 2  # the visitor walks through him; walls still stop him
	collision_mask = 1
	var body := Node3D.new()
	body.name = "Model"
	add_child(body)
	if Cast.attach_hero(body, "hale"):
		_anim = body.get_meta("animation_player")
	_tag = Label3D.new()
	_tag.name = "Telegraph"
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.pixel_size = 0.004
	_tag.font_size = 44
	_tag.outline_size = 10
	_tag.position.y = 2.25
	_tag.modulate = Color(1.0, 0.62, 0.28)
	add_child(_tag)
	var ui := TeammateUi.new()
	ui.name = "TeammateInteractable"
	ui.interactable_id = "hale"
	ui.title_zh = "霍铎"
	ui.title_en = "Hale"
	add_child(ui)
	goal = global_position
	if hazard_lamp:
		_lamp_rest = hazard_lamp.light_color

func say(text: String) -> void:
	if level and level.has_method("hale_say"):
		level.hale_say(text)

## Orders that can run right now (TeammateInteractable hotspots).
func teammate_orders() -> Array:
	if telegraph > 0.0:
		return [{"id": "hold", "verb_zh": "停下！", "verb_en": "Stop!", "part": "hand", "urgent": true}]
	var out: Array = []
	if state in [State.FOLLOW, State.GOTO]:
		out.append({"id": "hold", "verb_zh": "原地等待", "verb_en": "Hold here", "part": "shoulder"})
	else:
		out.append({"id": "follow", "verb_zh": "跟随我", "verb_en": "Follow me", "part": "shoulder"})
	out.append({"id": "go_here", "verb_zh": "去那里", "verb_en": "Go there", "part": "body", "needs_point": true})
	if lever != null:
		out.append({"id": "operate", "verb_zh": "拉闸", "verb_en": "Pull the lever", "part": "hand"})
	if hazard_lamp != null:
		out.append({"id": "mistake", "verb_zh": "检查那盏灯", "verb_en": "Check that lamp", "part": "hand"})
	out.append({"id": "advise", "verb_zh": "听取建议", "verb_en": "Ask him", "part": "head"})
	return out

func on_teammate_order(id: String, ctx: Dictionary) -> void:
	if id == "advise":
		if level and level.has_method("advise"):
			level.advise()
		return
	order(id, ctx.get("point", global_position))

func order(id: String, point := Vector3.ZERO) -> void:
	if telegraph > 0.0 and id != "hold":
		say("等一下，我手上这件事还没完——要叫停就选「停下」。")
		return
	match id:
		"follow":
			state = State.FOLLOW
			say("跟着你。")
		"hold":
			if telegraph > 0.0:
				_cancel_telegraph()
				return
			state = State.HOLD
			goal = global_position
			say("我在这儿等。")
		"go_here":
			state = State.GOTO
			goal = point
			_after_walk = ""
			say("去那儿。")
		"operate":
			if lever == null:
				return
			state = State.GOTO
			goal = lever.global_position + lever.global_transform.basis.z * 0.9
			_after_walk = "operate"
			say("我去拉闸。")
		"mistake":
			if hazard_lamp == null:
				return
			state = State.GOTO
			goal = hazard_lamp.global_position * Vector3(1, 0, 1) + Vector3(0, 0, -1.2)
			_after_walk = "mistake"
			say("那盏灯好像不对劲，我去看看。")

func _cancel_telegraph() -> void:
	telegraph = 0.0
	_after_walk = ""
	state = State.HOLD
	goal = global_position
	_tag.text = ""
	say("好，不动它。幸亏你叫住我。")
	if level and level.has_method("toast"):
		level.toast("已喊停：前摇期间下令「停下」可以拦住队友。")

func _start_telegraph(kind: String) -> void:
	telegraph_total = MIN_FORESHADOW + (1.0 if kind == "mistake" else 0.2)
	telegraph = telegraph_total
	state = State.OPERATE if kind == "operate" else State.MISTAKE
	if kind == "operate":
		say("我数三下就拉闸。")
	else:
		say("这灯芯烧得发白……我把它拧大一点看看。")
	face(lever.global_position if kind == "operate" else hazard_lamp.global_position)

func _finish_telegraph() -> void:
	_tag.text = ""
	if state == State.OPERATE:
		if gate and gate.has_method("toggle"):
			gate.toggle()
		lever.set("variant", 1 if gate and gate.is_open else 1 - int(lever.get("variant")))
		say("闸拉好了。")
		_play(&"gate_effort")
	elif state == State.MISTAKE:
		hazard_lamp.light_color = Color(1.0, 0.25, 0.15)
		hazard_lamp.light_energy = 9.0
		say("糟了！……下次看我要犯错，提前喊停。")
		if level and level.has_method("toast"):
			level.toast("失误发生：前摇 %.1f 秒内没有喊停。灯 6 秒后复原。" % telegraph_total)
		get_tree().create_timer(6.0).timeout.connect(func():
			if is_instance_valid(hazard_lamp):
				hazard_lamp.light_color = _lamp_rest
				hazard_lamp.light_energy = 1.2)
	state = State.HOLD
	goal = global_position

func face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		rotation.y = atan2(d.x, d.z)

func _physics_process(delta: float) -> void:
	if telegraph > 0.0:
		telegraph = maxf(0.0, telegraph - delta)
		_tag.text = "%s %.1f s" % ["拉闸" if state == State.OPERATE else "前摇 · 可喊停", telegraph]
		velocity = Vector3.ZERO
		_play(&"idle")
		if telegraph == 0.0:
			_finish_telegraph()
		return
	var target := goal
	var speed := WALK
	if state == State.FOLLOW:
		var players := get_tree().get_nodes_in_group(&"player")
		if not players.is_empty():
			var p: Node3D = players[0]
			var behind := p.global_position + p.global_transform.basis.z * 1.6
			target = behind
			if global_position.distance_to(p.global_position) > 6.0:
				speed = RUN
	var to := target - global_position
	to.y = 0.0
	var arrive := 0.35 if state != State.FOLLOW else 0.9
	if to.length() > arrive and state != State.HOLD:
		var dir := to.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 8.0))
		_play(&"run" if speed > WALK else &"walk")
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_play(&"idle")
		if state == State.GOTO:
			state = State.HOLD
			goal = global_position
			if _after_walk != "":
				var next := _after_walk
				_after_walk = ""
				_start_telegraph(next)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()

func _play(clip: StringName) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _anim.current_animation == clip:
		return
	if _anim.current_animation == &"gate_effort" and _anim.is_playing():
		return
	_anim.play(clip, 0.2)
