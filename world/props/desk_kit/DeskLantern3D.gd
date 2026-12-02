@tool
class_name DeskLantern3D
extends DeskProp3D
## Hand kerosene lantern at true scale (0.32 m to the top of the bail, foot Ø 0.15 m): brushed
## brass #B88D44 foot and oil font, warm blown-glass chimney in four guard wires, cap, bail ring.
## The one dynamic-shadow point light of the room is its flame (docs §3.2): 2400 K amber #FFBA66,
## 1.65, range 6.5 m, specular 0.28, bias 0.04 / normal 1.8, breathing 0.8 Hz + 2.3 Hz within
## ±7 %. Pale (rule 04): 8800 K #BFE5FF, 1.05, nearly still (0.15 Hz). The body casts no shadow at
## all (cap, chimney, wires, foot); a soft contact decal seats it on the desk instead.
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
	part(cyl(0.068, FOOT_R, 0.020, 40), brass, Vector3(0, 0.010, 0))      # foot Ø 150 mm
	part(cyl(0.058, 0.066, 0.046, 40), brass, Vector3(0, 0.043, 0))       # oil font
	part(cyl(0.014, 0.019, 0.016), brass, Vector3(0, 0.074, 0))           # burner
	part(cyl(0.050, 0.050, 0.006, 40), brass, Vector3(0, 0.085, 0))       # gallery
	_glass = Mats.chimney_glass()
	part(cyl(0.040, 0.045, 0.136, 40), _glass, Vector3(0, 0.156, 0), Vector3.ZERO, null, false)
	var iron := toon("iron")
	for i in 4:
		var ang := TAU * (float(i) + 0.5) / 4.0
		part(cyl(0.0024, 0.0024, 0.140, 6), iron, Vector3(cos(ang) * 0.052, 0.156, sin(ang) * 0.052))
	part(cyl(0.024, 0.054, 0.032), brass, Vector3(0, 0.240, 0))           # cap
	part(cyl(0.012, 0.014, 0.018, 12), brass, Vector3(0, 0.265, 0))       # vent
	part(torus(0.054, 0.059, 32, 8), iron, Vector3(0, 0.268, 0), Vector3(90, 0, 0))   # bail
	part(torus(0.0065, 0.009, 16, 6), brass, Vector3(0, 0.311, 0), Vector3(90, 0, 0)) # ring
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
