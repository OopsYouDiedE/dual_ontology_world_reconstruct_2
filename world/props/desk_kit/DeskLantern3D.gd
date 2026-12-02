@tool
class_name DeskLantern3D
extends DeskProp3D
## Cold-blast hurricane lantern (c. 1900) at true scale, 0.32 m to the top of the bail ring, foot
## Ø 0.15 m: a squat brushed-brass #B88D44 oil font with its wick knob, a bulging blown-glass globe
## in a wire guard (four meridians and two crossing wires), the twin side air tubes arcing over
## into the canopy, a domed cap and the iron bail with its ring.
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
@export_range(0.5, 3.0, 0.01) var base_energy := 1.65

var light: OmniLight3D
var _flame: Node3D
var _core: MeshInstance3D
var _outer: MeshInstance3D
var _outer_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _glass: StandardMaterial3D
var _t := 0.0

func _init() -> void:
	prop_id = "lantern"
	examine_distance = 0.55

func true_size() -> Vector3:
	return Vector3(FOOT_R * 2.0, HEIGHT, FOOT_R * 2.0)

func _build() -> void:
	var brass := toon("brass_brushed")
	var iron := toon("iron")
	# Font: squat, wide-shouldered oil tank on the Ø 150 mm foot.
	part(lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.066, 0), Vector2(0.074, 0.006), Vector2(0.075, 0.018),
		Vector2(0.071, 0.033), Vector2(0.059, 0.046), Vector2(0.041, 0.054), Vector2(0.03, 0.058), Vector2(0, 0.058)]), 40), brass)
	part(cyl(0.029, 0.031, 0.013, 28), brass, Vector3(0, 0.064, 0))                          # burner collar
	part(torus(0.036, 0.042, 32, 6), brass, Vector3(0, 0.071, 0))                             # globe gallery
	# Wick-raiser knob on the burner's side.
	part(cyl(0.0035, 0.0035, 0.016, 10), brass, Vector3(0.036, 0.064, 0), Vector3(0, 0, 90))
	part(cyl(0.011, 0.011, 0.005, 16), brass, Vector3(0.046, 0.064, 0), Vector3(0, 0, 90))
	# Globe: blown glass, bulging to Ø 116 mm.
	_glass = Mats.chimney_glass()
	var globe := PackedVector2Array([Vector2(0.032, 0.072), Vector2(0.045, 0.086), Vector2(0.055, 0.108), Vector2(0.058, 0.134),
		Vector2(0.053, 0.163), Vector2(0.04, 0.188), Vector2(0.029, 0.2)])
	part(lathe(globe, 40), _glass, Vector3.ZERO, Vector3.ZERO, null, false)
	# Wire guard: four meridians 6 mm off the glass, two wires crossing round it in an X.
	for i in 4:
		var ang := TAU * (float(i) + 0.5) / 4.0
		var pts := PackedVector3Array()
		for g in globe:
			pts.append(Vector3(cos(ang) * (g.x + 0.006), g.y, sin(ang) * (g.x + 0.006)))
		part(tube(pts, 0.0016, 6), iron, Vector3.ZERO, Vector3.ZERO)
	for dir in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for k in 17:
			var t := float(k) / 16.0
			var y := lerpf(0.09, 0.185, t)
			var r := _globe_r(globe, y) + 0.0065
			var ang: float = 0.6 + dir * PI * 0.9 * t
			pts.append(Vector3(cos(ang) * r, y, sin(ang) * r))
		part(tube(pts, 0.0015, 6), iron, Vector3.ZERO, Vector3.ZERO)
	# Canopy and domed cap with its vent.
	part(lathe(PackedVector2Array([Vector2(0, 0.198), Vector2(0.034, 0.198), Vector2(0.046, 0.206), Vector2(0.05, 0.216),
		Vector2(0.043, 0.231), Vector2(0.03, 0.242), Vector2(0.02, 0.25), Vector2(0, 0.252)]), 32), brass)
	part(cyl(0.011, 0.014, 0.014, 14), brass, Vector3(0, 0.259, 0))
	# Twin side air tubes: up from the font's shoulder, arcing over into the canopy (cold blast).
	for side in [-1.0, 1.0]:
		var pts := PackedVector3Array()
		for q in [Vector2(0.067, 0.036), Vector2(0.07, 0.08), Vector2(0.071, 0.16), Vector2(0.07, 0.2),
				Vector2(0.065, 0.222), Vector2(0.054, 0.238), Vector2(0.04, 0.246)]:
			pts.append(Vector3(side * q.x, q.y, 0))
		part(tube(pts, 0.0058, 10), brass, Vector3.ZERO, Vector3.ZERO)
	# Iron bail over the top, pivoting on the air tubes, and its carrying ring.
	var bail := PackedVector3Array()
	for k in 25:
		var th := PI * float(k) / 24.0
		bail.append(Vector3(cos(th) * 0.077, 0.2 + sin(th) * 0.111, 0))
	part(tube(bail, 0.0021, 6), iron, Vector3.ZERO, Vector3.ZERO)
	part(torus(0.0065, 0.009, 16, 6), brass, Vector3(0, 0.311, 0), Vector3(90, 0, 0))
	# Flame: outer teardrop + hot core; stylised 1.6× so colour/lean read from the shoulder cam.
	_flame = gen(Node3D.new()) as Node3D
	_flame.position = Vector3(0, FLAME_Y - 0.03, 0)
	_outer_mat = Mats.flame(WARM, 3.0)
	_core_mat = Mats.flame(Color("fff1c4"), 5.0)
	var tear := SphereMesh.new()
	tear.radius = 0.5
	tear.height = 1.0
	tear.radial_segments = 16
	tear.rings = 8
	_outer = part(tear, _outer_mat, Vector3(0, 0.03, 0), Vector3.ZERO, _flame, false)
	_outer.scale = Vector3(0.011, 0.028, 0.011) * FLAME_SCALE
	_core = part(tear, _core_mat, Vector3(0, 0.024, 0), Vector3.ZERO, _flame, false)
	_core.scale = Vector3(0.0055, 0.013, 0.0055) * FLAME_SCALE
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
	light.light_energy = energy() * (1.0 + breathe)
	_outer.scale.y = 0.028 * FLAME_SCALE * (1.0 + breathe * 1.6)

static func _globe_r(profile: PackedVector2Array, y: float) -> float:
	for i in profile.size() - 1:
		if y <= profile[i + 1].y:
			return lerpf(profile[i].x, profile[i + 1].x, inverse_lerp(profile[i].y, profile[i + 1].y, y))
	return profile[profile.size() - 1].x

func energy() -> float:
	return (1.05 if pale else base_energy) if lit else 0.0

func flame_color() -> Color:
	return PALE if pale else WARM

func _refresh() -> void:
	if not is_instance_valid(light):
		return
	_flame.visible = lit
	light.visible = lit
	light.light_color = flame_color()
	light.light_energy = energy()
	_outer_mat.albedo_color = flame_color()
	_outer_mat.emission = flame_color()
	# Pale: the warm core goes, the flame is cold all through.
	_core.visible = not pale
	_glass.emission = Color("c8e6ff") if pale else Color("ffb85c")
	_glass.emission_energy_multiplier = (0.35 if lit else 0.04)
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
