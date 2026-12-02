@tool
class_name DeskLantern3D
extends DeskProp3D
## Hand kerosene lantern at true scale (≈ 0.31 m to the top of the bail): brushed-brass foot and
## oil font, warm blown-glass chimney in four guard wires, cap, bail ring. The one dynamic-shadow
## point light of the room is its flame (docs §3.2): 2400 K #FFAE52, 1.65, range 4.2 m, breathing
## 0.8 Hz + 2.3 Hz within ±7 %. Pale (rule 04): 8800 K #BFE5FF, 1.05, nearly still (0.15 Hz).
## The flame is drawn 1.6× life size so its colour and lean read at shoulder distance.

signal lit_changed(lit: bool)

const FLAME_Y := 0.118
const HEIGHT := 0.312
const WARM := Color("ffae52")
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
	return Vector3(0.11, HEIGHT, 0.11)

func _build() -> void:
	var brass := toon("brass_brushed")
	part(cyl(0.050, 0.055, 0.022), brass, Vector3(0, 0.011, 0))
	part(cyl(0.046, 0.050, 0.044), brass, Vector3(0, 0.044, 0))
	part(cyl(0.012, 0.016, 0.014), brass, Vector3(0, 0.073, 0))          # burner
	part(cyl(0.040, 0.040, 0.006), brass, Vector3(0, 0.083, 0))          # gallery
	_glass = Mats.chimney_glass()
	var chimney := part(cyl(0.034, 0.038, 0.132, 40), _glass, Vector3(0, 0.152, 0), Vector3.ZERO, null, false)
	chimney.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var iron := toon("iron")
	for i in 4:
		var ang := TAU * (float(i) + 0.5) / 4.0
		part(cyl(0.0022, 0.0022, 0.136, 6), iron, Vector3(cos(ang) * 0.043, 0.152, sin(ang) * 0.043))
	part(cyl(0.020, 0.044, 0.030), brass, Vector3(0, 0.233, 0))          # cap
	part(cyl(0.010, 0.012, 0.016, 12), brass, Vector3(0, 0.256, 0))     # vent
	part(torus(0.044, 0.049, 32, 8), iron, Vector3(0, 0.264, 0), Vector3(90, 0, 0))   # bail
	part(torus(0.006, 0.0085, 16, 6), brass, Vector3(0, 0.306, 0), Vector3(90, 0, 0)) # ring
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
	light.omni_range = 4.2
	light.omni_attenuation = 1.35
	light.shadow_enabled = true
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.6
	# A bare flame 0.4 m above varnished walnut must not burn a white spot into it.
	light.light_specular = 0.3
	light.shadow_blur = 0.65
	light.light_bake_mode = Light3D.BAKE_DYNAMIC
	light.light_size = 0.02
	# The flame sits inside the lamp: its own foot, cap and wires would throw a black disc on the
	# desk and bars over the walls. The body casts no shadow; the room around it does.
	_no_shadows(self)
	_refresh()

static func _no_shadows(n: Node) -> void:
	for c in n.get_children(true):
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_no_shadows(c)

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
