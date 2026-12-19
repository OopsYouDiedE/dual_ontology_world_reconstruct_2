@tool
class_name WaterSeesaw
extends InteractablePropBase
## Visuals for the recessed pool. WaterVolume3D owns all water behaviour.
const Water := preload("res://framework/interaction/WaterVolume3D.gd")
const Sounds := preload("res://framework/audio/WaterSounds.gd")
const Cues := preload("res://framework/audio/InteractionCues.gd")
const Current := preload("res://framework/interaction/PoolCurrent.gd")
const Cue := Sounds.Cue
const SIZE := Vector2(6.0, 5.0)
const DEPTH := 1.7
const MAX_RIPPLES := 8
const RIPPLE_LIFETIME := 2.2

var water: Water
var _surface := ShaderMaterial.new()
var _column: MeshInstance3D
var _crown: MeshInstance3D
var _inlet_ring: MeshInstance3D
var _landing_pad: MeshInstance3D
var _spray: Array[MeshInstance3D] = []
var _foam: StandardMaterial3D
var _crown_mat: StandardMaterial3D
var _center := Vector3.ZERO
var _time := 3.0
var _sim_time := 0.0
var _ripples: Array[Vector4] = []
var _ripple_cursor := 0
var _ripples_dirty := false
var _plunge_flash := 0.0
var _inlet_pulse := 0.0
var _strength := 0.0
var _is_jet := false
var _voices: Array[Array] = []
var _voice_cursor: Array[int] = []
var _cues := Cues.new()
var _wake_age := 3.0
var _trim: StandardMaterial3D
var _busy := false
var _water_profile: ObjectProfile
var _inlet_spring: FeelFeedback.SquashSpring3D
var _pad_spring: FeelFeedback.SquashSpring3D
var _last_plunge_feedback: Dictionary = {}
var _last_jet_feedback: Dictionary = {}


func _build_visuals() -> void:
	_ripples.clear()
	for i in MAX_RIPPLES:
		_ripples.append(Vector4.ZERO)
	_water_profile = ObjectProfile.new()
	_water_profile.material_id = &"water"
	_water_profile.mass_kg = 12.0
	_water_profile.acoustic_loudness = 0.78
	_inlet_spring = FeelFeedback.SquashSpring3D.new(Vector3.ONE, 5.4, 0.36, 1.35)
	_pad_spring = FeelFeedback.SquashSpring3D.new(Vector3.ONE, 6.0, 0.42, 1.2)

	var stone := _make_mat(Color("235066"))
	var tile := _make_mat(Color("459798"))
	var rim := _make_mat(Finish.porcelain)
	var stripe := _make_mat(Finish.focus)
	for side in [-1, 1]:
		_add_box(self, "Side", Vector3(0.1, DEPTH, SIZE.y), Vector3(side * 3.05, -0.79, 0), stone, true)
		_add_box(self, "End", Vector3(SIZE.x + 0.2, DEPTH, 0.1), Vector3(0, -0.79, 2.55 * side), stone, true)
		_add_box(self, "Coping", Vector3(0.2, 0.04, 5.0), Vector3(side * 3.1, 0.065, 0), rim)
		_add_box(self, "Coping", Vector3(6.4, 0.04, 0.2), Vector3(0, 0.065, side * 2.6), rim)
		for i in 11:
			_add_box(self, "Tile", Vector3(0.25, 0.012, 0.14), Vector3((i - 5) * 0.55, 0.09, side * 2.6), stripe if i == 5 else tile)
		for i in 9:
			_add_box(self, "Tile", Vector3(0.14, 0.012, 0.25), Vector3(side * 3.1, 0.09, (i - 4) * 0.55), tile)
	for i in 11:
		_add_box(self, "Seam", Vector3(0.025, 0.01, 5), Vector3((i - 5) * 0.5, -1.615, 0), tile)
	for i in 9:
		_add_box(self, "Seam", Vector3(6, 0.01, 0.025), Vector3(0, -1.615, (i - 4) * 0.5), tile)
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = SIZE
	plane.subdivide_width = 96
	plane.subdivide_depth = 80
	sheet.mesh = plane
	_surface.shader = preload("res://interactables/props/water_seesaw/Pool.gdshader")
	_surface.set_shader_parameter("ripples", _ripples)
	_surface.set_shader_parameter("sim_time", 0.0)
	_surface.set_shader_parameter("inlet_pulse", 0.0)
	_surface.set_shader_parameter("plunge_flash", 0.0)
	sheet.material_override = _surface
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.set_meta(&"whitebox_preserve", true)
	add_child(sheet)
	_build_return(tile, rim)
	if Engine.is_editor_hint():
		return
	water = Water.new()
	water.name = "WaterVolume"
	water.size_m = SIZE
	water.current = Current.new(water)
	add_child(water)
	water.current.stroke.connect(_stroke)
	water.current.skim.connect(_skim)
	water.current.lift.connect(_on_current_lift)
	water.current.delivered.connect(_delivered)
	_cues.setup(self)
	water.splash.connect(_splash)
	water.jet.connect(_emit_jet)
	if DisplayServer.get_name() != "headless":
		var sfx_bus := &"Sfx" if AudioServer.get_bus_index(&"Sfx") != -1 else &"Master"
		for cue in Cue.values():
			var pool: Array[AudioStreamPlayer3D] = []
			var voice_count := 3 if cue == Cue.IMPACT else 2
			for _v in voice_count:
				var speaker := Sounds.voice(cue)
				speaker.bus = sfx_bus
				add_child(speaker)
				pool.append(speaker)
			_voices.append(pool)
			_voice_cursor.append(0)
		water.dive_started.connect(func(point: Vector3): _play(Cue.TAKEOFF, point, -8.5, 1.06))
		water.surfaced.connect(func(point: Vector3): _play(Cue.BUBBLES, point, -4.5, 1.04))
	_foam = _make_mat(Color("9fe5eb"), 0.22, 0, 0.18)
	_foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_crown_mat = _make_mat(Color("d6f7fa"), 0.18, 0, 0.28)
	_crown_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_column = _add_cyl(self, "Jet", 0.09, 0.31, 1.0, Vector3.ZERO, _foam, 24)
	_column.hide()
	_crown = _add_torus(self, "SplashCrown", 0.24, 0.34, Vector3.ZERO, _crown_mat)
	_crown.hide()
	for i in 56:
		var drop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.011 + 0.006 * (i % 5)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		drop.mesh = sphere
		drop.material_override = _foam
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.set_meta(&"whitebox_preserve", true)
		drop.hide()
		add_child(drop)
		_spray.append(drop)


func _build_return(tile: Material, rim: Material) -> void:
	_trim = _make_mat(Finish.focus, 0.79)
	var center := Current.INLET
	_surface.set_shader_parameter("inlet", Vector2(center.x, center.z))
	_inlet_ring = _add_torus(self, "Inlet", Current.RADIUS - 0.05, Current.RADIUS, center + Vector3.UP * 0.021, _trim)
	_add_torus(self, "Grate", 0.38, 0.45, center + Vector3.DOWN * 1.59, rim)
	for i in 7:
		_add_box(self, "Drain", Vector3(0.029, 0.045, sqrt(0.16 - pow((i - 3) * 0.11, 2)) * 2.0), center + Vector3(0.11 * (i - 3), -1.59, 0), rim)
	for side in [-1, 1]:
		_add_box(self, "CradleSide", Vector3(0.05, 0.25, 1.24), Current.CRADLE + Vector3(side * 0.579, 0.125, 0), tile, true)
		_add_box(self, "CradleTrim", Vector3(0.056, 0.026, 1.24), Current.CRADLE + Vector3(side * 0.579, 0.253, 0), _trim)
		var h := 0.31 if side > 0 else 0.118
		_add_box(self, "CradleLip", Vector3(1.12, h, 0.05), Current.CRADLE + Vector3(0, h * 0.5, side * 0.59), tile, true)
	_landing_pad = _add_box(self, "LandingPad", Vector3(1.12, 0.02, 1.14), Current.CRADLE + Vector3.UP * 0.012, rim)
	var label := Label3D.new()
	label.text = "回流  /  空格"
	label.pixel_size = 0.0024
	label.font_size = 74
	label.rotation.x = -PI / 2
	label.modulate = Finish.iron
	label.position = center + Vector3(0, 0.117, -1.23)
	label.outline_size = 0
	add_child(label)


func _stroke(point: Vector3, dir: Vector3) -> void:
	_wake_age = 0.0
	var p := to_local(point)
	var d := global_basis.inverse() * dir
	_surface.set_shader_parameter("wave_origin", Vector2(p.x, p.z))
	_surface.set_shader_parameter("wave_dir", Vector2(d.x, d.z))
	_play(Cue.IMPACT, point, -13.0, 1.16)
	_push_ripple(p, 0.28)


func _skim(point: Vector3, count: int) -> void:
	_impact(point, clampf(0.28 + 0.08 * count, 0.28, 0.55), false)
	_cues.play(Cues.Cue.TOSS, point, 1.19 + 0.19 * count)


func _delivered() -> void:
	_cues.play(Cues.Cue.RING, to_global(Current.CRADLE))
	if _pad_spring != null:
		_pad_spring.impulse(-0.22, 1.8)
	FeelFeedback.latch(self, to_global(Current.CRADLE), &"ring", 0.55, Vector3.UP)


func _on_current_lift(point: Vector3) -> void:
	_emit_jet(point, 10.0)
	if _inlet_spring != null:
		_inlet_spring.impulse(0.24, 2.2)


func _play(cue: int, point: Vector3, db: float, pitch := 1.0) -> void:
	if _voices.is_empty() or cue < 0 or cue >= _voices.size():
		return
	var pool: Array = _voices[cue]
	if pool.is_empty():
		return
	var idx: int = _voice_cursor[cue] % pool.size()
	_voice_cursor[cue] = (idx + 1) % pool.size()
	var speaker: AudioStreamPlayer3D = pool[idx]
	if not is_instance_valid(speaker):
		return
	speaker.global_position = point
	speaker.volume_db = db
	speaker.pitch_scale = clampf(pitch, 0.65, 1.65)
	speaker.play()


func _splash(point: Vector3, strength: float) -> void:
	var s := clampf(strength, 0.08, 1.0)
	var pitch := lerpf(1.22, 0.80, s)
	_play(Cue.IMPACT, point, lerpf(-20.0, -5.0, s), pitch)
	_impact(point, s, false)
	var entry_speed := water._entry_speed if (water != null and water._entry_speed > 0.5) else lerpf(2.2, 11.0, s)
	# Velocity-scaled plunge feedback via unified GameFeelFeedback: WATER_PLUNGE cue,
	# downward micro-punch, optional hitstop on heavy dives, without extra FOV kick that
	# would fight WaterVolume3D's calibrated dive FOV curve.
	_last_plunge_feedback = FeelFeedback.impact(
		self,
		point,
		entry_speed,
		_water_profile,
		{
			"cue": &"water_plunge",
			"material_id": &"water",
			"normal": Vector3.DOWN,
			"trauma_mult": 0.25,
			"punch_mult": 0.042 * s,
			"fov_kick_deg": 0.0,
			"allow_hitstop": s >= 0.68,
			"ignore_cooldown": true,
		}
	)
	_plunge_flash = maxf(_plunge_flash, s)


func _push_ripple(local_pt: Vector3, strength: float) -> void:
	if _ripples.size() < MAX_RIPPLES:
		return
	_ripples[_ripple_cursor] = Vector4(local_pt.x, local_pt.z, _sim_time, clampf(strength, 0.05, 1.25))
	_ripple_cursor = (_ripple_cursor + 1) % MAX_RIPPLES
	_ripples_dirty = true


func _impact(point: Vector3, strength: float, jet: bool) -> void:
	_time = 0.0
	_center = to_local(point).slide(Vector3.UP)
	_is_jet = jet
	_strength = clampf(strength, 0.1, 1.25)
	_push_ripple(_center, _strength)
	_surface.set_shader_parameter("impact", Vector2(_center.x, _center.z))
	_surface.set_shader_parameter("force", _strength)


func _emit_jet(point: Vector3, speed: float) -> void:
	var norm_speed := clampf(speed / 16.0, 0.5, 1.4)
	_play(Cue.JET, point, -5.5, lerpf(0.92, 1.14, clampf(norm_speed - 0.5, 0.0, 1.0)))
	_impact(point, 1.0, true)
	_plunge_flash = 1.0
	var diver := water._diver if water != null else null
	_last_jet_feedback = FeelFeedback.launch(
		self,
		diver,
		Vector3.UP * maxf(speed, 8.0),
		&"water_plunge",
		{
			"boost_mult": 0.28,
			"mass_kg": 6.0,
			"allow_hitstop": false,
		}
	)


## Optional smooth anti-disorientation teleport back to the diving platform landing zone.
func teleport_diver_to_board(actor: Node, preserve_momentum := false) -> Dictionary:
	var out := {
		"teleported": false,
		"used_transition": false,
		"target_pos": Vector3.ZERO,
		"target_yaw": 0.0,
	}
	if not is_instance_valid(actor) or not (actor is Node3D):
		return out
	var target_pos := to_global(Current.LANDING)
	var look_dir := (global_position - target_pos).slide(Vector3.UP).normalized()
	var target_yaw := atan2(-look_dir.x, -look_dir.z) if look_dir.length_squared() > 0.0001 else 0.0
	out["target_pos"] = target_pos
	out["target_yaw"] = target_yaw
	if actor.has_method("teleport_with_transition"):
		actor.call(
			"teleport_with_transition",
			target_pos,
			target_yaw,
			-0.16,
			{
				"preserve_velocity": preserve_momentum,
				"fov_pulse_deg": 4.6,
				"trauma": 0.08,
			}
		)
		out["used_transition"] = true
	elif actor.has_method("fast_travel_to"):
		actor.call("fast_travel_to", target_pos, target_yaw, -0.16)
		FeelFeedback.emit_camera_feedback(actor, 0.08, 4.2, Vector3.UP * 0.025, 0.0)
	else:
		return out
	out["teleported"] = true
	_plunge_flash = 0.85
	_push_ripple(Current.INLET, 0.85)
	FeelFeedback.latch(self, target_pos, &"water_plunge", 0.5, Vector3.UP)
	return out


func get_active_ripple_count() -> int:
	var active := 0
	for slot in _ripples:
		if slot.w > 0.001 and (_sim_time - slot.z) <= RIPPLE_LIFETIME:
			active += 1
	return active


func get_last_plunge_feedback() -> Dictionary:
	return _last_plunge_feedback


func get_last_jet_feedback() -> Dictionary:
	return _last_jet_feedback


func _process(dt: float) -> void:
	if Engine.is_editor_hint() or not water:
		return
	_sim_time += dt
	if _ripples_dirty:
		_surface.set_shader_parameter("ripples", _ripples)
		_ripples_dirty = false
	_surface.set_shader_parameter("sim_time", _sim_time)

	if _plunge_flash > 0.001:
		_plunge_flash = maxf(0.0, _plunge_flash - dt * 2.8)
		_surface.set_shader_parameter("plunge_flash", _plunge_flash)

	# Smooth proximity glow on the return inlet when diver is swimming nearby.
	var want_pulse := 0.0
	if water._immersed and is_instance_valid(water._diver):
		var d := (to_local(water._diver.global_position) - Current.INLET).slide(Vector3.UP).length()
		want_pulse = clampf(1.0 - (d - Current.RADIUS * 0.6) / 1.1, 0.0, 1.0)
	if absf(_inlet_pulse - want_pulse) > 0.001:
		_inlet_pulse = lerpf(_inlet_pulse, want_pulse, 1.0 - exp(-9.0 * dt))
		_surface.set_shader_parameter("inlet_pulse", _inlet_pulse)

	if _inlet_spring != null:
		_inlet_spring.step(_inlet_ring, dt)
	if _pad_spring != null:
		_pad_spring.step(_landing_pad, dt)

	if _busy != water.current._full:
		_busy = water.current._full
		_set_mat_color(_trim, Color("cd6b43") if _busy else Finish.focus, 0.79)
		_surface.set_shader_parameter("blocked", _busy)
	if _wake_age < 1.5:
		_wake_age += dt
		_surface.set_shader_parameter("wave_age", _wake_age)
	if _time > 1.6:
		return
	_time += dt
	_surface.set_shader_parameter("age", _time)
	_foam.albedo_color.a = 0.85 * (1.0 - smoothstep(0.36, 0.86, _time))
	_column.visible = _is_jet and _time < 0.56
	if _column.visible:
		var h := maxf(0.02, 3.5 * (1.0 - exp(-_time * 16.0)) * (1.0 - smoothstep(0.12, 0.56, _time)))
		_column.scale.y = h
		_column.position = _center + Vector3.UP * h * 0.5
	if is_instance_valid(_crown):
		_crown.visible = _time < 0.34 and _strength > 0.2
		if _crown.visible:
			var u := clampf(_time / 0.34, 0.0, 1.0)
			var rad_scale := lerpf(0.65, 2.25 * _strength, 1.0 - pow(1.0 - u, 2.0))
			var y_scale := maxf(0.1, sin(u * PI) * 1.45 * _strength)
			_crown.position = _center + Vector3.UP * (0.04 + sin(u * PI) * 0.22 * _strength)
			_crown.scale = Vector3(rad_scale, y_scale, rad_scale)
			_crown_mat.albedo_color.a = 0.72 * (1.0 - u)
	for i in _spray.size():
		var drop := _spray[i]
		var out := Vector3.FORWARD.rotated(Vector3.UP, i * 2.4)
		var age := maxf(0.0, _time - (i % 5) * 0.013)
		var v := out * (0.9 + 0.26 * (i % 6))
		v.y = (6.8 if _is_jet else 2.6) + 0.52 * (i % 7)
		v *= _strength
		drop.position = _center + out * 0.24 + v * age - Vector3.UP * 8.0 * age * age
		drop.visible = drop.position.y > 0.0 and _time < 0.86
		drop.scale.y = 1.0 + absf(v.y - 16.0 * age) * 0.24
