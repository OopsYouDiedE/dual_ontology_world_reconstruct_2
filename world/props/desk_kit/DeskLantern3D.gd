@tool
class_name DeskLantern3D
extends DeskProp3D
## Cold-blast hurricane lantern (c. 1900) at true scale, 0.32 m to the top of the bail, foot
## Ø 0.15 m: a squat brushed-brass #B88D44 oil font with its wick knob, a bulging blown-glass globe
## in a wire guard (crossing front and rear wires and two cradle arms), the twin side air tubes arcing over
## into the canopy, a domed cap with its own ring, and an independent iron bail.
## The one dynamic-shadow point light of the room is its flame (docs §3.2): 2400 K amber #FFBA66,
## 1.65, range 6.5 m, specular 0.28, bias 0.04 / normal 1.8, breathing 0.8 Hz + 2.3 Hz within
## ±7 %. Pale (rule 04): 8800 K #BFE5FF, 1.05, nearly still (0.15 Hz). The body casts no shadow at
## all (cap, globe, wires, tubes, foot); a soft contact decal seats it on the desk instead.
## The flame is drawn 1.6× life size so its colour and lean read at shoulder distance.

signal lit_changed(lit: bool)

const FLAME_Y := 0.122
const HEIGHT := 0.32
const FOOT_R := 0.075
const WARM := Color("ffba66")
const CARRY_WARM := Color("ff9234")
const CARRY_ENERGY := 3.8
const CARRY_RANGE := 8.5
const PALE := Color("bfe5ff")
const FLAME_SCALE := 1.6

@export var lit := true:
	set(v):
		lit = v
		_refresh()
		lit_changed.emit(v)
@export var pale := false:
	set(v): pale = v; _refresh()
## Lean of the flame in local space (x/z, radians-ish): rule 04's −∇Φ in still air.
@export var lean := Vector2.ZERO:
	set(v): lean = v; _refresh()
@export_range(0.5, 4.0, 0.01) var base_energy := 1.65

var light: OmniLight3D
var _flame: Node3D
var _core: MeshInstance3D
var _outer: MeshInstance3D
var _outer_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _glass: ShaderMaterial
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _t := 0.0

func _init() -> void:
	prop_id = "lantern"
	examine_distance = 0.55

func true_size() -> Vector3:
	return Vector3(0.183, HEIGHT, FOOT_R * 2.0)

func _build() -> void:
	var brass := toon("brass_brushed")
	var trim := toon("brass_polished")
	# Reserve the brightest gold for narrow rolled edges; keep the tank and pipes readable next to their flame.
	brass.set_shader_parameter("roughness", 0.46)
	brass.set_shader_parameter("fresnel_strength", 0.21)
	trim.set_shader_parameter("specular", 0.44)
	trim.set_shader_parameter("fresnel_strength", 0.26)
	var iron := toon("iron")
	# Beaded foot, rolled tank shoulder, burner and offset threaded filler cap.
	part(lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.066, 0), Vector2(0.073, 0.003),
		Vector2(0.075, 0.007), Vector2(0.074, 0.012), Vector2(0.072, 0.014), Vector2(0.074, 0.017),
		Vector2(0.073, 0.021), Vector2(0.0715, 0.023), Vector2(0.0715, 0.043),
		Vector2(0.067, 0.047), Vector2(0.040, 0.058), Vector2(0.03, 0.058), Vector2(0, 0.058)]), 56), brass)
	part(torus(0.0710, 0.0743, 48, 8), toon("brass_polished"), Vector3(0, 0.013, 0))
	part(cyl(0.029, 0.031, 0.013, 32), iron, Vector3(0, 0.064, 0))
	part(torus(0.036, 0.042, 40, 8), iron, Vector3(0, 0.071, 0))
	var fuel := Vector3(-0.027, 0.048, 0.050)
	var cap_axis := Vector3(-0.16, 1, 0.45).normalized()
	var cap_basis := Basis(Quaternion(Vector3.UP, cap_axis))
	var filler_neck := part(cyl(0.008, 0.010, 0.012, 20), brass, fuel)
	filler_neck.basis = cap_basis
	var filler_cap := part(cyl(0.012, 0.0115, 0.0065, 32), trim, fuel + cap_axis * 0.008)
	filler_cap.basis = cap_basis
	var filler_rim := part(torus(0.0094, 0.0117, 32, 6), brass, fuel + cap_axis * 0.011)
	filler_rim.basis = cap_basis
	# Wick wheel with scalloped rim and a central axle.
	var axle := Vector3(0.046, 0.064, 0)
	part(cyl(0.0035, 0.0035, 0.016, 10), brass, Vector3(0.036, axle.y, 0), Vector3(0, 0, 90))
	part(cyl(0.0102, 0.0102, 0.005, 24), brass, axle, Vector3(0, 0, 90))
	var ribs: Array[Transform3D] = []
	for i in 16:
		var spin := Basis(Vector3.RIGHT, TAU * i / 16.0)
		ribs.append(Transform3D(spin, axle + spin.y * 0.0101))
	part(copies(box(Vector3(0.0045, 0.00155, 0.0016)), ribs), brass)
	part(cyl(0.0044, 0.0044, 0.0018, 16), iron, axle + Vector3.RIGHT * 0.003, Vector3(0, 0, 90))
	# Globe: blown glass, bulging to Ø 116 mm.
	_glass = Mats.chimney_glass()
	var globe := PackedVector2Array([Vector2(0.032, 0.072), Vector2(0.045, 0.086), Vector2(0.055, 0.108), Vector2(0.058, 0.134),
		Vector2(0.053, 0.163), Vector2(0.04, 0.188), Vector2(0.029, 0.2)])
	part(lathe(globe, 40), _glass, Vector3.ZERO, Vector3.ZERO, null, false)
	# Each face of the globe carries an X. Its feet turn into the burner rim;
	# separate cradle wires carry the weight back into the cold-air tubes.
	for face in [-1.0, 1.0]:
		for sign_x in [-1.0, 1.0]:
			var wire := PackedVector3Array()
			for k in 17:
				var t := float(k) / 16.0
				var y := lerpf(0.077, 0.175, t)
				var r := _globe_r(globe, y) + 0.0037
				var theta: float = lerpf(0.50, -1.12, t) * sign_x
				wire.append(Vector3(sin(theta) * r, y, face * cos(theta) * r))
			part(tube(wire, 0.00165, 8), iron)
	for side in [-1.0, 1.0]:
		var cradle := Curve3D.new()
		cradle.bake_interval = 0.003
		cradle.add_point(Vector3(side * 0.027, 0.078, 0.027), Vector3.ZERO, Vector3(side * 0.011, -0.004, 0))
		cradle.add_point(Vector3(side * 0.057, 0.078, 0.022), Vector3(side * -0.011, -0.015, 0), Vector3(side * 0.01, 0.015, 0))
		cradle.add_point(Vector3(side * 0.079, 0.089, 0.007), Vector3(side * -0.009, 0.006, 0))
		part(tube(cradle.get_baked_points(), 0.0019, 8), iron)
	# Stepped chimney and a true slotted crown, backed by a dark flue.
	part(lathe(PackedVector2Array([Vector2(0, 0.19), Vector2(0.034, 0.19), Vector2(0.034, 0.195),
		Vector2(0.026, 0.2), Vector2(0.0255, 0.208), Vector2(0.041, 0.209), Vector2(0.042, 0.212),
		Vector2(0.038, 0.215), Vector2(0.036, 0.221), Vector2(0.0355, 0.243),
		Vector2(0.026, 0.246), Vector2(0, 0.246)]), 48), brass)
	part(torus(0.038, 0.042, 48, 8), trim, Vector3(0, 0.212, 0))
	part(cyl(0.0205, 0.022, 0.014, 28), iron, Vector3(0, 0.250, 0))
	var louvers: Array[Transform3D] = []
	for i in 8:
		var spin := Basis(Vector3.UP, TAU * i / 8.0 + PI / 8.0)
		louvers.append(Transform3D(spin, Vector3(0, 0.251, 0) + spin.x * 0.026))
	part(copies(box(Vector3(0.004, 0.012, 0.0065)), louvers), brass)
	part(torus(0.023, 0.029, 44, 8), brass, Vector3(0, 0.245, 0))
	part(lathe(PackedVector2Array([Vector2(0, 0.256), Vector2(0.037, 0.256), Vector2(0.039, 0.258),
		Vector2(0.038, 0.261), Vector2(0.031, 0.265), Vector2(0.017, 0.269), Vector2(0, 0.270)]), 48), brass)
	# Swept brass cold-air pipes. Their solder seams and bail eyelets read as separate pieces.
	for side in [-1.0, 1.0]:
		var run := Curve3D.new()
		run.bake_interval = 0.004
		run.add_point(Vector3(side * 0.057, 0.045, 0), Vector3.ZERO, Vector3(side * 0.020, 0.007, 0))
		run.add_point(Vector3(side * 0.084, 0.077, 0), Vector3(0, -0.018, 0), Vector3(-side * 0.001, 0.052, 0))
		run.add_point(Vector3(side * 0.075, 0.211, 0), Vector3(side * 0.004, -0.044, 0), Vector3(-side * 0.004, 0.021, 0))
		run.add_point(Vector3(side * 0.034, 0.233, 0), Vector3(side * 0.019, 0.0, 0))
		part(tube(run.get_baked_points(), 0.0074, 16), brass)
		var intake := part(cyl(0.009, 0.010, 0.005, 24), trim, Vector3(side * 0.038, 0.233, 0), Vector3(0, 0, 90))
		intake.name = "ChimneyIntake"
		part(torus(0.003, 0.0054, 24, 7), trim, Vector3(side * 0.080, 0.214, 0), Vector3(90, 0, 0))
	# The fixed ring sits on the lid. The separate hinged bail retains the .318 m carry anchor.
	part(cyl(0.0045, 0.006, 0.006, 18), brass, Vector3(0, 0.271, 0))
	part(torus(0.0111, 0.01355, 32, 8), iron, Vector3(0, 0.286, 0), Vector3(90, 0, 0))
	var bail := PackedVector3Array()
	for k in 33:
		var th := PI * float(k) / 32.0
		bail.append(Vector3(cos(th) * 0.080, 0.214 + sin(th) * 0.104, 0))
	var handle := part(tube(bail, 0.0022, 9), iron)
	handle.name = "CarryBail"
	# Flame: outer teardrop + hot core; stylised 1.6× so colour/lean read from the shoulder cam.
	_flame = gen(Node3D.new()) as Node3D
	_flame.position = Vector3(0, FLAME_Y - 0.03, 0)
	_outer_mat = Mats.flame(Color("ff7a18"), 1.65)
	_core_mat = Mats.flame(Color("ffe29a"), 2.5)
	var tear := lathe(PackedVector2Array([Vector2(0, -0.50), Vector2(0.33, -0.42),
		Vector2(0.50, -0.24), Vector2(0.45, -0.04), Vector2(0.31, 0.14),
		Vector2(0.16, 0.33), Vector2(0.07, 0.44), Vector2(0, 0.50)]), 20)
	_outer = part(tear, _outer_mat, Vector3(0, 0.03, 0), Vector3.ZERO, _flame, false)
	_outer.scale = Vector3(0.011, 0.028, 0.011) * FLAME_SCALE
	_core = part(tear, _core_mat, Vector3(0, 0.024, 0), Vector3.ZERO, _flame, false)
	_core.scale = Vector3(0.0055, 0.013, 0.0055) * FLAME_SCALE
	# Soft additive amber halo billboard around the flame (0 extra shadow lights).
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.72, 0.30, 0.52), Color(1.0, 0.52, 0.12, 0.14), Color(1.0, 0.40, 0.05, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	gtex.width = 128
	gtex.height = 128
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.albedo_texture = gtex
	_halo_mat.albedo_color = Color(1.0, 0.76, 0.36, 0.64)
	var hquad := QuadMesh.new()
	hquad.size = Vector2(0.13, 0.13)
	_halo = part(hquad, _halo_mat, Vector3(0, 0.032, 0), Vector3.ZERO, _flame, false)
	light = gen(OmniLight3D.new()) as OmniLight3D
	light.name = "FlameLight"
	light.position = Vector3(0, FLAME_Y + 0.01, 0)
	light.omni_range = 6.5
	light.omni_attenuation = 1.35
	light.shadow_enabled = true
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.8
	# A bare flame 0.4 m above the walnut must not burn a white plastic spot into it.
	light.light_specular = 0.28
	# Soft enough that the desk and chair never print stair-stepped shadows on the walls.
	light.shadow_blur = 1.4
	light.light_bake_mode = Light3D.BAKE_DYNAMIC
	light.light_size = 0.02
	# The flame sits inside the lamp: its own foot, cap and wires would throw a black disc on the
	# desk and bars over the walls. The body casts no shadow; the room around it does.
	_no_shadows(self)
	contact_shadow(Vector2(0.21, 0.21), 0.7)
	_refresh()

const SIGNAL_SECONDS := 0.85
var _signal_remaining := 0.0

## One deliberate, warm lantern signal; it leaves the grip and normal flame state intact.
func signal_light() -> void:
	_signal_remaining = SIGNAL_SECONDS if lit and not pale else 0.0

func _process(delta: float) -> void:
	if not is_instance_valid(light) or not lit:
		return
	_t += delta
	# Two slow sines: the flame breathes, never strobes over the paper (≤ ±7 %).
	var breathe: float
	if pale:
		breathe = 0.02 * sin(TAU * 0.15 * _t)
	else:
		breathe = 0.045 * sin(TAU * 0.8 * _t) + 0.025 * sin(TAU * 2.3 * _t + 1.3)
	_signal_remaining = maxf(0.0, _signal_remaining - delta)
	var signal_glow := sin(PI * _signal_remaining / SIGNAL_SECONDS) if not pale else 0.0
	light.light_energy = energy() * (1.0 + breathe + 0.85 * signal_glow)
	_outer.scale.y = 0.030 * FLAME_SCALE * (1.0 + breathe * 1.6)

static func _globe_r(profile: PackedVector2Array, y: float) -> float:
	for i in profile.size() - 1:
		if y <= profile[i + 1].y:
			return lerpf(profile[i].x, profile[i + 1].x, inverse_lerp(profile[i].y, profile[i + 1].y, y))
	return profile[profile.size() - 1].x

func energy() -> float:
	if not lit:
		return 0.0
	if pale:
		return 1.05
	return CARRY_ENERGY if taken else base_energy

func flame_color() -> Color:
	if pale:
		return PALE
	return CARRY_WARM if taken else WARM

func _refresh() -> void:
	if not is_instance_valid(light):
		return
	_flame.visible = lit
	light.visible = lit
	light.light_color = flame_color()
	light.light_energy = energy()
	_outer_mat.albedo_color = Color(0.0, 0.0, 0.0, 0.96)
	_outer_mat.emission = Color("bfe5ff") if pale else Color("ff7a18")
	# Pale: the warm core goes, the flame is cold all through.
	_core.visible = not pale
	_glass.set_shader_parameter("tint", Color("c8e6ff") if pale else Color("ffb85c"))
	_glass.set_shader_parameter("glow_energy", 0.55 if lit else 0.05)
	if is_instance_valid(_halo):
		_halo.visible = lit
		_halo_mat.albedo_color = Color(0.68, 0.86, 1.0, 0.42) if pale else Color(1.0, 0.76, 0.36, 0.64)
	var tilt := clampf(lean.length(), 0.0, 1.0)
	if tilt > 0.01:
		var axis := Vector3(lean.y, 0, -lean.x).normalized()
		_flame.basis = Basis(axis, tilt)
	else:
		_flame.basis = Basis()

func focus_point() -> Vector3:
	return global_transform * Vector3(0, FLAME_Y, 0)

## The lantern goes into the hand (the player re-parents it); it stays visible and lit.
func take() -> void:
	taken = true
	set_contact(false)
	if is_instance_valid(light):
		light.omni_range = CARRY_RANGE
		light.omni_attenuation = 0.85
		_refresh()
