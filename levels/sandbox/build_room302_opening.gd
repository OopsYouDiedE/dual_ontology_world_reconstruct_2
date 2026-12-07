extends SceneTree
## Builds levels/sandbox/room302_opening.tscn — room 302 for the opening (story:
## Room302OpeningLevel.gd; the lobby and the blizzard are the flat film, Room302OpeningFilm.gd).
##   Godot --headless --path . -s levels/sandbox/build_room302_opening.gd
##
## Visual pipeline:
##   - GouacheRoom.gdshader: 2D-style brush-modulated light cutting, directional gouache pigment
##     clouding, vertical floor/ceiling AO grounding, hue-shifted cool shadows, and painterly walnut
##     floorboards with grazing sheen streaks (compatible with both Forward+ and OpenGL3).
##   - PainterlyLightShaft.gdshader: soft feathered louvered morning beam + drifting dust motes.
##   - Minimalist dark baseboards & soft radial furniture contact-shadow mats for solid grounding.

const OUT := "res://levels/sandbox/room302_opening.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/Room302OpeningLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Director := preload("res://gameplay/observation/ObservationDirector.gd")
const Rug := preload("res://world/hall/props/HallRug3D.gd")
const GOUACHE_SHADER := preload("res://framework/rendering/surfaces/GouacheRoom.gdshader")
const SHAFT_SHADER := preload("res://framework/rendering/surfaces/PainterlyLightShaft.gdshader")

const ROOM := Vector2(4.4, 5.6)
const H := 2.7
const DOOR_X := 0.9
const DOOR_W := 0.9
const DOOR_H := 2.05
const CABINET := Vector3(4.05, 0.0, 1.95)
const LAMP := Vector3(4.05, 0.93, 1.95)
const WINDOW_X := 3.3
const WAKE := Vector3(2.4, 0, 1.7)
## Morning: plan polygon, height, the vent (centre, size) and legacy lap marker X.
const MORNING_PLAN := [Vector2(-0.6, 1.0), Vector2(4.4, 1.0), Vector2(4.4, 4.4), Vector2(5.6, 4.4), Vector2(5.6, 6.8), Vector2(0.8, 6.8)]
const MH := 3.4
const VENT := Vector3(1.2, 2.41, 1.0)
const VENT_SIZE := Vector2(0.62, 0.42)
const M_WINDOW_X := 3.0

var scene: Node3D
var kit: Kit

func _initialize() -> void:
	build()
	if scene != null:
		scene.free()
	quit()

func build() -> void:
	scene = Structure.new()
	scene.name = "Room302Opening"
	scene.template_id = "room302_opening"
	scene.room_label = "Room 302"
	scene.lot_size = 30
	kit = Kit.new(scene, H)
	kit.put(scene, LevelScript.new(), "Level")
	var env := WorldEnvironment.new()
	var we := Environment.new()
	we.background_mode = Environment.BG_COLOR
	we.background_color = Color("070a10")
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.ambient_light_color = Color("18202e")
	we.ambient_light_energy = 0.16
	we.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = we
	kit.put(scene.get_node("Level"), env, "WorldEnvironment")
	var room := kit.group("Room302")
	_shared(kit.group("Shared", room))
	_night(kit.group("Night", room))
	_morning(kit.group("Morning", room))
	_cameras(room)
	kit.put(scene, Director.new(), "ObservationDirector")
	var p_node := Player.new()
	p_node.hero_id = "detective_opening"
	kit.put(scene, p_node, "Player", WAKE, deg_to_rad(20.0))
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err != OK:
		push_error("pack failed: %s" % error_string(err))
		return
	err = ResourceSaver.save(packed, OUT)
	print("saved %s (%d nodes): %s" % [OUT, scene.find_children("*", "", true, false).size(), error_string(err)])

## Smooth matte material for small props/trim.
static func _matte(color: String, roughness := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = roughness
	m.metallic = 0.0
	return m

## Painterly 2D-light-cutting gouache plaster wall/ceiling material (no wallpaper pattern).
static func _gouache_wall(base_hex: String, light_hex: String, dark_hex: String, shadow_hex: String, room_h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GOUACHE_SHADER
	m.set_shader_parameter("base_color", Color(base_hex))
	m.set_shader_parameter("stroke_light_tint", Color(light_hex))
	m.set_shader_parameter("stroke_dark_tint", Color(dark_hex))
	m.set_shader_parameter("shadow_tint", Color(shadow_hex))
	m.set_shader_parameter("brush_scale", 1.65)
	m.set_shader_parameter("brush_contrast", 0.14)
	m.set_shader_parameter("grain_strength", 0.042)
	m.set_shader_parameter("room_height", room_h)
	m.set_shader_parameter("floor_ao_height", 0.55)
	m.set_shader_parameter("ceiling_ao_height", 0.65)
	m.set_shader_parameter("vertical_ao_strength", 0.30)
	m.set_shader_parameter("light_cut_low", 0.12)
	m.set_shader_parameter("light_cut_high", 0.54)
	m.set_shader_parameter("light_cut_feather", 0.055)
	m.set_shader_parameter("brush_cut_breakup", 0.085)
	m.set_shader_parameter("shadow_floor", 0.16)
	m.set_shader_parameter("is_wood_floor", false)
	m.set_shader_parameter("base_roughness", 0.92)
	return m

## Painterly dark walnut floorboards with plank seams & grazing sheen streaks.
static func _gouache_floor(base_hex: String, light_hex: String, dark_hex: String, shadow_hex: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GOUACHE_SHADER
	m.set_shader_parameter("base_color", Color(base_hex))
	m.set_shader_parameter("stroke_light_tint", Color(light_hex))
	m.set_shader_parameter("stroke_dark_tint", Color(dark_hex))
	m.set_shader_parameter("shadow_tint", Color(shadow_hex))
	m.set_shader_parameter("brush_scale", 3.0)
	m.set_shader_parameter("brush_contrast", 0.20)
	m.set_shader_parameter("grain_strength", 0.05)
	m.set_shader_parameter("vertical_ao_strength", 0.0)
	m.set_shader_parameter("light_cut_low", 0.10)
	m.set_shader_parameter("light_cut_high", 0.50)
	m.set_shader_parameter("light_cut_feather", 0.06)
	m.set_shader_parameter("brush_cut_breakup", 0.10)
	m.set_shader_parameter("shadow_floor", 0.15)
	m.set_shader_parameter("is_wood_floor", true)
	m.set_shader_parameter("plank_width", 0.18)
	m.set_shader_parameter("floor_sheen", 0.28)
	m.set_shader_parameter("base_roughness", 0.62)
	return m

## Soft radial contact shadow mat beneath furniture (no collision, grounds props to floorboards).
func _contact_shadow(g: Node3D, node_name: String, center_xz: Vector3, size_xz: Vector2, alpha := 0.52) -> void:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size_xz
	quad.orientation = PlaneMesh.FACE_Y
	mi.mesh = quad
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;
uniform float max_alpha = 0.52;
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float r = length(d * vec2(1.0, 1.0));
	float a = (1.0 - smoothstep(0.25, 1.0, r)) * max_alpha;
	ALBEDO = vec3(0.03, 0.04, 0.06);
	ALPHA = a;
}
"""
	mat.shader = sh
	mat.set_shader_parameter("max_alpha", alpha)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.put(g, mi, node_name, Vector3(center_xz.x, 0.005, center_xz.z))

## Minimalist dark wood baseboard trim along wall segments (grounds wall to floorboards).
func _baseboard_segment(g: Node3D, node_name: String, a: Vector2, b: Vector2, trim_mat: Material) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.08:
		return
	var mid := (a + b) * 0.5
	var inward := Vector2(-d.y, d.x).normalized() * 0.105
	var pos := Vector3(mid.x + inward.x, 0.055, mid.y + inward.y)
	var box := kit.mesh_box(g, node_name, Vector3(length, 0.11, 0.025), pos, trim_mat, false)
	box.rotation.y = -atan2(d.y, d.x)

## A marker whose -Z looks from `from` at `at` (a camera pose to move to).
func _pose(parent: Node, node_name: String, from: Vector3, at: Vector3) -> Node3D:
	var m := kit.put(parent, Marker3D.new(), node_name, from) as Node3D
	m.basis = Basis.looking_at(at - from, Vector3.UP)
	return m

# ── Shared: the bed, the cabinet, the lamp ───────────────────────────────────

func _shared(g: Node3D) -> void:
	kit.furniture(g, "Bed", "bed", Vector3(3.3, 0, 3.0), -PI * 0.5, {"width": 1.15, "length": 2.15, "height": 0.52}, "", Vector2(2.15, 1.15))
	_contact_shadow(g, "BedShadow", Vector3(3.3, 0, 3.0), Vector2(2.45, 1.45), 0.58)
	kit.furniture(g, "BedsideCabinet", "bedside_cabinet", CABINET, -PI * 0.5, {"width": 0.6, "depth": 0.48, "height": 0.58})
	_contact_shadow(g, "CabinetShadow", CABINET, Vector2(0.76, 0.84), 0.52)
	var lamp: Node3D = kit.switch_lamp(g, "bedside_lamp", LAMP, ["床头灯", "Bedside lamp"],
		{"hold": 3.9, "glow": 8.0, "energy": 2.35, "range": 6.8, "bulb": 0.04, "color": "ffb663", "shade": Vector3(0.26, 0.16, 0.26), "shade_y": 0.04, "shade_lit": "f5c67e"})
	kit.mesh_box(lamp, "Base", Vector3(0.14, 0.03, 0.14), Vector3(0, -0.335, 0), _matte("5c4730", 0.72))
	kit.mesh_box(lamp, "Stem", Vector3(0.025, 0.3, 0.025), Vector3(0, -0.18, 0), _matte("7d6640", 0.68))
	kit.mesh_box(g, "Ashtray", Vector3(0.1, 0.018, 0.1), CABINET + Vector3(-0.1, 0.589, -0.16), _matte("464a52", 0.78))
	kit.put(g, Marker3D.new(), "WakeSpot", WAKE, deg_to_rad(20.0))

# ── Night: the room as he found it ───────────────────────────────────────────

func _night(g: Node3D) -> void:
	kit.height = H
	var wall_mat := _gouache_wall("444e5c", "525d6d", "363f4c", "243044", H)
	var floor_mat := _gouache_floor("34261e", "423127", "261b15", "202838")
	var ceil_mat := _gouache_wall("323945", "3c4452", "252b36", "121722", H)
	var trim_mat := _matte("1f1916", 0.80)
	kit.floor_room("room302_night", 0, 0, ROOM.x, ROOM.y, floor_mat, ceil_mat, g)
	kit.wall("N_302", Vector2(0, 0), Vector2(ROOM.x, 0), wall_mat, [[DOOR_X, DOOR_W + 0.1, 0.0, DOOR_H + 0.05]], -1.0, g)
	kit.wall("S_302", Vector2(0, ROOM.y), Vector2(ROOM.x, ROOM.y), wall_mat, [[WINDOW_X, 1.1, 0.9, 2.2]], -1.0, g)
	kit.wall("W_302", Vector2(0, 0), Vector2(0, ROOM.y), wall_mat, [], -1.0, g)
	kit.wall("E_302", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), wall_mat, [], -1.0, g)
	# Minimalist baseboards around room interior (split on north wall for doorway)
	_baseboard_segment(g, "BaseN_R", Vector2(DOOR_X + 0.55, 0), Vector2(ROOM.x, 0), trim_mat)
	_baseboard_segment(g, "BaseE", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), trim_mat)
	_baseboard_segment(g, "BaseS", Vector2(ROOM.x, ROOM.y), Vector2(0, ROOM.y), trim_mat)
	_baseboard_segment(g, "BaseW", Vector2(0, ROOM.y), Vector2(0, 0), trim_mat)
	_door(g)
	# The window: night, cool rainy-street blue glow.
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("182436")
	kit.mesh_box(g, "NightOutside", Vector3(1.6, 1.8, 0.02), Vector3(WINDOW_X, 1.55, ROOM.y + 0.6), sky, false)
	kit.mesh_box(g, "Sash", Vector3(1.1, 0.05, 0.08), Vector3(WINDOW_X, 1.55, ROOM.y), _matte("2c323c", 0.72))
	kit.mesh_box(g, "Sill", Vector3(1.2, 0.04, 0.26), Vector3(WINDOW_X, 0.9, ROOM.y - 0.08), _matte("2c323c", 0.72))
	var glow := OmniLight3D.new()
	glow.light_color = Color("6b8ec2")
	glow.light_energy = 0.55
	glow.omni_range = 6.5
	glow.shadow_enabled = false
	kit.put(g, glow, "StreetGlow", Vector3(WINDOW_X, 1.7, ROOM.y - 0.35))
	kit.furniture(g, "Washstand", "washstand", Vector3(1.4, 0, 5.22), PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	_contact_shadow(g, "WashShadow", Vector3(1.4, 0, 5.22), Vector2(1.05, 0.78), 0.48)
	kit.furniture(g, "Chest", "foot_chest", Vector3(1.95, 0, 3.0), -PI * 0.5)
	_contact_shadow(g, "ChestShadow", Vector3(1.95, 0, 3.0), Vector2(0.85, 1.15), 0.50)
	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(g, rug, "Rug", Vector3(1.6, 0, 3.0))
	# The corridor stub outside the door, where the walk in starts.
	var cwall_mat := _gouache_wall("343d4a", "424c5c", "252c38", "101520", H)
	var cfloor_mat := _gouache_floor("241b15", "30241c", "18120e", "0d111a")
	var cceil_mat := _gouache_wall("282f3a", "323a46", "1d232d", "0e121b", H)
	kit.floor_room("corridor_night", -1.0, -2.2, 6.0, 0.0, cfloor_mat, cceil_mat, g)
	kit.wall("N_Corridor", Vector2(-1.0, -2.2), Vector2(6.0, -2.2), cwall_mat, [], -1.0, g)
	kit.wall("W_Corridor", Vector2(-1.0, -2.2), Vector2(-1.0, 0), cwall_mat, [], -1.0, g)
	kit.wall("E_Corridor", Vector2(6.0, -2.2), Vector2(6.0, 0), cwall_mat, [], -1.0, g)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("d8a25e")
	bulb.light_energy = 0.65
	bulb.omni_range = 4.8
	bulb.shadow_enabled = false
	kit.put(g, bulb, "CorridorLamp", Vector3(2.0, 2.4, -1.1))
	# The walk in: just inside the door, then beside the bed.
	var path := kit.group("EnterPath", g)
	_pose(path, "Inside", Vector3(DOOR_X + 0.05, 1.6, 0.9), Vector3(3.0, 0.9, 2.8))
	_pose(path, "Bedside", Vector3(2.4, 1.5, 2.2), Vector3(3.6, 0.6, 3.0))

## The door of 302: frame, a leaf on its hinge (closed; the story swings it in), the number.
func _door(g: Node3D) -> void:
	var door := kit.put(g, Node3D.new(), "Door", Vector3(DOOR_X, 0, 0)) as Node3D
	var wood := _matte("36312f", 0.78)
	var jamb := _matte("2a2f38", 0.82)
	kit.mesh_box(door, "JambL", Vector3(0.08, DOOR_H, 0.26), Vector3(-DOOR_W / 2 - 0.02, DOOR_H / 2, 0), jamb)
	kit.mesh_box(door, "JambR", Vector3(0.08, DOOR_H, 0.26), Vector3(DOOR_W / 2 + 0.02, DOOR_H / 2, 0), jamb)
	kit.mesh_box(door, "Lintel", Vector3(DOOR_W + 0.12, 0.1, 0.26), Vector3(0, DOOR_H + 0.03, 0), jamb)
	var hinge := kit.put(door, Node3D.new(), "Hinge", Vector3(-DOOR_W / 2 + 0.03, 0, 0.05)) as Node3D
	kit.mesh_box(hinge, "Leaf", Vector3(DOOR_W - 0.06, DOOR_H - 0.04, 0.045), Vector3(DOOR_W / 2 - 0.03, DOOR_H / 2, 0), wood)
	kit.mesh_box(hinge, "Knob", Vector3(0.05, 0.05, 0.14), Vector3(DOOR_W - 0.14, DOOR_H * 0.47, 0), _matte("a88952", 0.55))
	var plate := Label3D.new()
	plate.text = "302"
	plate.font_size = 48
	plate.pixel_size = 0.002
	plate.modulate = Color("d2b174")
	kit.put(hinge, plate, "Plate", Vector3(DOOR_W / 2 - 0.03, 1.62, -0.03), PI)

# ── Morning: another shape, no door, no window, only the high vent ───────────

func _morning(g: Node3D) -> void:
	kit.height = MH
	var wall_mat := _gouache_wall("586474", "657284", "4a5565", "2c3a50", MH)
	var floor_mat := _gouache_floor("34261e", "443328", "261b15", "222c3e")
	var ceil_mat := _gouache_wall("363f4c", "424c5c", "272e3a", "151c28", MH)
	var trim_mat := _matte("221c18", 0.80)
	var plan := PackedVector2Array(MORNING_PLAN)
	kit.floor_poly("room302_morning", plan, floor_mat, ceil_mat, g)
	var vent_along := VENT.x - plan[0].x
	# Sealed room: no door and no south window; the only wall opening is the high north vent.
	var openings := {
		0: [[vent_along, VENT_SIZE.x, VENT.y - VENT_SIZE.y / 2, VENT.y + VENT_SIZE.y / 2]],
	}
	var names := ["N", "E", "Step", "Alcove", "S", "W"]
	for i in plan.size():
		kit.wall(names[i] + "_302_Morning", plan[i], plan[(i + 1) % plan.size()], wall_mat, openings.get(i, []), -1.0, g)
		_baseboard_segment(g, "MBase_" + names[i], plan[i], plan[(i + 1) % plan.size()], trim_mat)
	_vent(g)
	# Sole natural light source: soft wide morning beam pouring diagonally from the high vent.
	var vent_light := SpotLight3D.new()
	vent_light.light_color = Color("d6e6f8")
	vent_light.light_energy = 7.8
	vent_light.spot_range = 11.5
	vent_light.spot_angle = 48.0
	vent_light.spot_angle_attenuation = 2.6
	vent_light.spot_attenuation = 1.65
	vent_light.shadow_enabled = true
	var light_pos := VENT + Vector3(0.0, -0.02, 0.16)
	kit.put(g, vent_light, "VentMorningLight", light_pos)
	vent_light.basis = Basis.looking_at(Vector3(VENT.x + 0.45, 0.0, 3.05) - light_pos, Vector3.UP)
	var bounce := OmniLight3D.new()
	bounce.light_color = Color("b4c8df")
	bounce.light_energy = 1.05
	bounce.omni_range = 9.0
	bounce.shadow_enabled = false
	kit.put(g, bounce, "VentBounce", Vector3(VENT.x + 0.25, 1.85, 2.45))

	# Feathered 2D-style volumetric morning light shaft (crossed quads, zero hard edges).
	var shaft_start := VENT + Vector3(0.0, -0.02, 0.14)
	var shaft_end := Vector3(VENT.x + 0.45, 0.08, 2.85)
	var shaft_vec := shaft_end - shaft_start
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = SHAFT_SHADER
	shaft_mat.set_shader_parameter("beam_color", Color("c8dff5"))
	shaft_mat.set_shader_parameter("opacity", 0.17)
	shaft_mat.set_shader_parameter("streak_count", 5.0)
	shaft_mat.set_shader_parameter("dust_strength", 0.42)
	var shaft_mid := (shaft_start + shaft_end) * 0.5
	var y_axis := shaft_vec.normalized()
	for idx in 2:
		var shaft := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.15, shaft_vec.length())
		shaft.mesh = quad
		shaft.material_override = shaft_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit.put(g, shaft, "VentLightShaft" if idx == 0 else "VentLightShaftB", shaft_mid)
		var hint := Vector3(1, 0, 0) if idx == 0 else Vector3(0, 0, 1)
		var x_axis := y_axis.cross(hint).normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		shaft.basis = Basis(x_axis, y_axis, z_axis)

	# Moved too: the washstand into the alcove, the chest under the vent.
	kit.furniture(g, "Washstand", "washstand", Vector3(5.0, 0, 6.42), PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	_contact_shadow(g, "MWashShadow", Vector3(5.0, 0, 6.42), Vector2(1.05, 0.78), 0.48)
	kit.furniture(g, "Chest", "foot_chest", Vector3(VENT.x, 0, 1.45))
	_contact_shadow(g, "MChestShadow", Vector3(VENT.x, 0, 1.45), Vector2(1.15, 0.85), 0.54)
	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(g, rug, "Rug", Vector3(1.4, 0, 4.6), PI * 0.5)
	# Round the room: keep the four lap marker names intact for test compatibility.
	var lap := kit.group("Lap", g)
	kit.put(lap, Marker3D.new(), "VentWall", Vector3(1.0, 0, 1.7))
	kit.put(lap, Marker3D.new(), "WestWall", Vector3(0.7, 0, 4.2))
	kit.put(lap, Marker3D.new(), "Window", Vector3(M_WINDOW_X, 0, 6.1))
	kit.put(lap, Marker3D.new(), "Alcove", Vector3(5.0, 0, 5.6))
	# Eyes open on the bed, looking across to where the door was.
	_pose(g, "WakeLook", Vector3(3.8, 0.95, 2.7), Vector3(DOOR_X, 1.1, 1.0))
	var cam := Camera3D.new()
	cam.fov = 58.0
	kit.put(g, cam, "VentCam", Vector3(2.1, 1.55, 3.1))
	cam.basis = Basis.looking_at(VENT - cam.position, Vector3.UP)
	_pose(g, "VentInside", Vector3(VENT.x, VENT.y, VENT.z - 0.4), Vector3(VENT.x, VENT.y, -2.0))
	kit.height = H

## The vent: a grille in the north wall under the ceiling, the duct running north behind it into morning light.
func _vent(g: Node3D) -> void:
	var vent := kit.put(g, Node3D.new(), "Vent", VENT) as Node3D
	var tin: Material = _matte("5c636e", 0.72)
	var dark: Material = _matte("2a303a", 0.9)
	var w := VENT_SIZE.x
	var h := VENT_SIZE.y
	kit.mesh_box(vent, "FrameTop", Vector3(w + 0.1, 0.05, 0.03), Vector3(0, h / 2 + 0.02, 0.11), tin)
	kit.mesh_box(vent, "FrameBottom", Vector3(w + 0.1, 0.05, 0.03), Vector3(0, -h / 2 - 0.02, 0.11), tin)
	kit.mesh_box(vent, "FrameL", Vector3(0.05, h + 0.1, 0.03), Vector3(-w / 2 - 0.02, 0, 0.11), tin)
	kit.mesh_box(vent, "FrameR", Vector3(0.05, h + 0.1, 0.03), Vector3(w / 2 + 0.02, 0, 0.11), tin)
	for i in 5:
		var slat := kit.mesh_box(vent, "Slat%d" % i, Vector3(w, 0.012, 0.05), Vector3(0, -h / 2 + 0.06 + i * 0.075, 0.1), tin, false)
		slat.rotation.x = deg_to_rad(-35.0)
	# The duct: 2 m north, opening into cool white morning daylight at the far end.
	var length := 2.0
	kit.mesh_box(vent, "DuctTop", Vector3(w + 0.04, 0.02, length), Vector3(0, h / 2 + 0.01, -length / 2), dark)
	kit.mesh_box(vent, "DuctBottom", Vector3(w + 0.04, 0.02, length), Vector3(0, -h / 2 - 0.01, -length / 2), dark)
	kit.mesh_box(vent, "DuctL", Vector3(0.02, h, length), Vector3(-w / 2 - 0.01, 0, -length / 2), dark)
	kit.mesh_box(vent, "DuctR", Vector3(0.02, h, length), Vector3(w / 2 + 0.01, 0, -length / 2), dark)
	var morning_sky := StandardMaterial3D.new()
	morning_sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	morning_sky.albedo_color = Color("d8eafc")
	kit.mesh_box(vent, "DuctEnd", Vector3(w, h, 0.02), Vector3(0, 0, -length), morning_sky, false)
	kit.interactable(vent, "vent", "通风口", "Vent", "爬上去看看", "Climb up and look", "climb_vent",
		Vector3(0, 0, 0.2), "Interactable", Vector3(2.4, 3.2, 4.5), "vent_noticed")

# ── cameras ──────────────────────────────────────────────────────────────────

func _cameras(room: Node3D) -> void:
	# The walk in starts in the corridor, facing the door.
	var enter := Camera3D.new()
	enter.fov = 62.0
	var from := Vector3(DOOR_X, 1.6, -1.6)
	kit.put(room, enter, "EnterCam", from)
	enter.basis = Basis.looking_at(Vector3(DOOR_X, 1.3, 2.0) - from, Vector3.UP)
	# Lying on the bed, head on the pillow, the lamp a hand's reach away.
	var sleep := Camera3D.new()
	sleep.fov = 60.0
	kit.put(room, sleep, "SleepCam", Vector3(3.85, 0.82, 2.75))
	sleep.basis = Basis.looking_at(LAMP + Vector3(0, -0.02, 0) - sleep.position, Vector3.UP)
	sleep.rotate_object_local(Vector3.FORWARD, deg_to_rad(-14.0))
