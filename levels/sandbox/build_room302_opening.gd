extends SceneTree
## Builds levels/sandbox/room302_opening.tscn — room 302 for the opening.
## Art-directed Edward Hopper / Blue Prince / European gouache lighting composition:
##   - Calm flat-bristle gouache plaster walls (no wallpaper pattern, no Perlin blotches)
##   - Night: warm amber bedside lamp pool balanced against cool steel-blue window light cast from
##     OUTSIDE the south window across the dark walnut floorboards
##   - Morning: sealed room (no door, no window); key morning light placed DEEP INSIDE the vent duct
##     so the 3D wall opening & louvers naturally cut a crisp diagonal parallelogram of cold daylight
##     across the floorboards, chest, and bed — zero wall hotspot or circular spotlight ring.

const OUT := "res://levels/sandbox/room302_opening.tscn"
const Kit := preload("res://levels/sandbox/ObservationBuildKit.gd")
const Structure := preload("res://world/structure/LevelStructure3D.gd")
const LevelScript := preload("res://levels/sandbox/Room302OpeningLevel.gd")
const Player := preload("res://gameplay/player/ShoulderPlayer3D.gd")
const Director := preload("res://gameplay/observation/ObservationDirector.gd")
const Rug := preload("res://world/hall/props/HallRug3D.gd")
const GOUACHE_SHADER := preload("res://framework/rendering/surfaces/GouacheRoom.gdshader")
const SHAFT_SHADER := preload("res://framework/rendering/surfaces/PainterlyLightShaft.gdshader")
const WALL_TEX_NIGHT := "res://assets/textures/room302_opening/gouache_wall_night.png"
const WALL_TEX_MORNING := "res://assets/textures/room302_opening/gouache_wall_morning.png"

const ROOM := Vector2(4.4, 5.6)
const H := 2.7
const DOOR_X := 0.9
const DOOR_W := 0.9
const DOOR_H := 2.05
const CABINET := Vector3(4.05, 0.0, 1.95)
const LAMP := Vector3(4.05, 0.93, 1.95)
const WINDOW_X := 3.3
const WAKE := Vector3(2.4, 0, 1.7)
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
	we.ambient_light_color = Color("222d3e")
	we.ambient_light_energy = 0.24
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

static func _matte(color: String, roughness := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = roughness
	m.metallic = 0.0
	return m

static func _gouache_wall(tex_path: String, tint_hex: String, shadow_hex: String, room_h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GOUACHE_SHADER
	var tex := load(tex_path) as Texture2D
	if tex != null:
		m.set_shader_parameter("gouache_tex", tex)
		m.set_shader_parameter("use_gouache_tex", true)
	m.set_shader_parameter("base_color", Color(tint_hex))
	m.set_shader_parameter("shadow_tint", Color(shadow_hex))
	m.set_shader_parameter("tex_scale", 0.36)
	m.set_shader_parameter("room_height", room_h)
	m.set_shader_parameter("floor_ao_height", 0.50)
	m.set_shader_parameter("ceiling_ao_height", 0.65)
	m.set_shader_parameter("vertical_ao_strength", 0.24)
	m.set_shader_parameter("is_wood_floor", false)
	m.set_shader_parameter("base_roughness", 0.92)
	return m

static func _gouache_floor(base_hex: String, shadow_hex: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GOUACHE_SHADER
	m.set_shader_parameter("use_gouache_tex", false)
	m.set_shader_parameter("base_color", Color(base_hex))
	m.set_shader_parameter("shadow_tint", Color(shadow_hex))
	m.set_shader_parameter("vertical_ao_strength", 0.0)
	m.set_shader_parameter("is_wood_floor", true)
	m.set_shader_parameter("plank_width", 0.19)
	m.set_shader_parameter("floor_sheen", 0.26)
	m.set_shader_parameter("base_roughness", 0.58)
	return m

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
	float r = length(d);
	float a = (1.0 - smoothstep(0.22, 1.0, r)) * max_alpha;
	ALBEDO = vec3(0.03, 0.04, 0.06);
	ALPHA = a;
}
"""
	mat.shader = sh
	mat.set_shader_parameter("max_alpha", alpha)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.put(g, mi, node_name, Vector3(center_xz.x, 0.005, center_xz.z))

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
		{"hold": 3.9, "glow": 8.0, "energy": 2.25, "range": 7.2, "bulb": 0.04, "color": "ffb35c", "shade": Vector3(0.26, 0.16, 0.26), "shade_y": 0.04, "shade_lit": "f6c77f"})
	kit.mesh_box(lamp, "Base", Vector3(0.14, 0.03, 0.14), Vector3(0, -0.335, 0), _matte("5c4730", 0.72))
	kit.mesh_box(lamp, "Stem", Vector3(0.025, 0.3, 0.025), Vector3(0, -0.18, 0), _matte("7d6640", 0.68))
	kit.mesh_box(g, "Ashtray", Vector3(0.1, 0.018, 0.1), CABINET + Vector3(-0.1, 0.589, -0.16), _matte("464a52", 0.78))
	kit.put(g, Marker3D.new(), "WakeSpot", WAKE, deg_to_rad(20.0))

# ── Night: Edward Hopper chiaroscuro (warm lamp pool + cool blue window cut) ─

func _night(g: Node3D) -> void:
	kit.height = H
	var wall_mat := _gouache_wall(WALL_TEX_NIGHT, "e8edf4", "24334a", H)
	var floor_mat := _gouache_floor("33251d", "1e293b")
	var ceil_mat := _gouache_wall(WALL_TEX_NIGHT, "a6b0be", "1a2434", H)
	var trim_mat := _matte("221a16", 0.82)
	kit.floor_room("room302_night", 0, 0, ROOM.x, ROOM.y, floor_mat, ceil_mat, g)
	kit.wall("N_302", Vector2(0, 0), Vector2(ROOM.x, 0), wall_mat, [[DOOR_X, DOOR_W + 0.1, 0.0, DOOR_H + 0.05]], -1.0, g)
	kit.wall("S_302", Vector2(0, ROOM.y), Vector2(ROOM.x, ROOM.y), wall_mat, [[WINDOW_X, 1.1, 0.9, 2.2]], -1.0, g)
	kit.wall("W_302", Vector2(0, 0), Vector2(0, ROOM.y), wall_mat, [], -1.0, g)
	kit.wall("E_302", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), wall_mat, [], -1.0, g)
	_baseboard_segment(g, "BaseN_R", Vector2(DOOR_X + 0.55, 0), Vector2(ROOM.x, 0), trim_mat)
	_baseboard_segment(g, "BaseE", Vector2(ROOM.x, 0), Vector2(ROOM.x, ROOM.y), trim_mat)
	_baseboard_segment(g, "BaseS", Vector2(ROOM.x, ROOM.y), Vector2(0, ROOM.y), trim_mat)
	_baseboard_segment(g, "BaseW", Vector2(0, ROOM.y), Vector2(0, 0), trim_mat)
	_door(g)
	# Rainy-night south window: exterior streetlight positioned OUTSIDE the window so the
	# window frame naturally casts a crisp cool-blue geometric light patch across the floorboards!
	var sky := StandardMaterial3D.new()
	sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky.albedo_color = Color("1b2b42")
	kit.mesh_box(g, "NightOutside", Vector3(1.6, 1.8, 0.02), Vector3(WINDOW_X, 1.55, ROOM.y + 0.85), sky, false)
	kit.mesh_box(g, "Sash", Vector3(1.1, 0.05, 0.08), Vector3(WINDOW_X, 1.55, ROOM.y), _matte("2a313c", 0.75))
	kit.mesh_box(g, "Sill", Vector3(1.2, 0.04, 0.26), Vector3(WINDOW_X, 0.9, ROOM.y - 0.08), _matte("2a313c", 0.75))
	var street_cut := SpotLight3D.new()
	street_cut.light_color = Color("6b94cc")
	street_cut.light_energy = 5.5
	street_cut.spot_range = 10.5
	street_cut.spot_angle = 44.0
	street_cut.spot_angle_attenuation = 1.8
	street_cut.shadow_enabled = true
	var street_pos := Vector3(WINDOW_X + 0.35, 2.35, ROOM.y + 1.45)
	kit.put(g, street_cut, "StreetGlow", street_pos)
	street_cut.basis = Basis.looking_at(Vector3(1.85, 0.0, 2.85) - street_pos, Vector3.UP)
	kit.furniture(g, "Washstand", "washstand", Vector3(1.4, 0, 5.22), PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	_contact_shadow(g, "WashShadow", Vector3(1.4, 0, 5.22), Vector2(1.05, 0.78), 0.48)
	kit.furniture(g, "Chest", "foot_chest", Vector3(1.95, 0, 3.0), -PI * 0.5)
	_contact_shadow(g, "ChestShadow", Vector3(1.95, 0, 3.0), Vector2(0.85, 1.15), 0.50)
	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(g, rug, "Rug", Vector3(1.6, 0, 3.0))
	# Corridor stub outside door 302.
	var cwall_mat := _gouache_wall(WALL_TEX_NIGHT, "b4becb", "1a2333", H)
	var cfloor_mat := _gouache_floor("241b15", "141c28")
	var cceil_mat := _gouache_wall(WALL_TEX_NIGHT, "8d96a4", "151c29", H)
	kit.floor_room("corridor_night", -1.0, -2.2, 6.0, 0.0, cfloor_mat, cceil_mat, g)
	kit.wall("N_Corridor", Vector2(-1.0, -2.2), Vector2(6.0, -2.2), cwall_mat, [], -1.0, g)
	kit.wall("W_Corridor", Vector2(-1.0, -2.2), Vector2(-1.0, 0), cwall_mat, [], -1.0, g)
	kit.wall("E_Corridor", Vector2(6.0, -2.2), Vector2(6.0, 0), cwall_mat, [], -1.0, g)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("d8a25e")
	bulb.light_energy = 0.72
	bulb.omni_range = 5.0
	bulb.shadow_enabled = false
	kit.put(g, bulb, "CorridorLamp", Vector3(2.0, 2.4, -1.1))
	var path := kit.group("EnterPath", g)
	_pose(path, "Inside", Vector3(DOOR_X + 0.05, 1.6, 0.9), Vector3(3.0, 0.9, 2.8))
	_pose(path, "Bedside", Vector3(2.4, 1.5, 2.2), Vector3(3.6, 0.6, 3.0))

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

# ── Morning: architectural aperture light cut from DEEP INSIDE the vent duct ─

func _morning(g: Node3D) -> void:
	kit.height = MH
	var wall_mat := _gouache_wall(WALL_TEX_MORNING, "e4eaf2", "2d3c52", MH)
	var floor_mat := _gouache_floor("34261e", "202b3c")
	var ceil_mat := _gouache_wall(WALL_TEX_MORNING, "a0adbe", "1f2a3c", MH)
	var trim_mat := _matte("231d19", 0.82)
	var plan := PackedVector2Array(MORNING_PLAN)
	kit.floor_poly("room302_morning", plan, floor_mat, ceil_mat, g)
	var vent_along := VENT.x - plan[0].x
	var openings := {
		0: [[vent_along, VENT_SIZE.x, VENT.y - VENT_SIZE.y / 2, VENT.y + VENT_SIZE.y / 2]],
	}
	var names := ["N", "E", "Step", "Alcove", "S", "W"]
	for i in plan.size():
		kit.wall(names[i] + "_302_Morning", plan[i], plan[(i + 1) % plan.size()], wall_mat, openings.get(i, []), -1.0, g)
		_baseboard_segment(g, "MBase_" + names[i], plan[i], plan[(i + 1) % plan.size()], trim_mat)
	_vent(g)

	# Key morning light placed BEHIND the north wall inside the vent duct so the 3D aperture
	# physically cuts a clean, dramatic diagonal parallelogram of cold daylight onto the floor & bed
	# (ZERO hotspot on the north wall beneath the vent, ZERO circular spotlight ring!).
	var vent_light := SpotLight3D.new()
	vent_light.light_color = Color("dcebfa")
	vent_light.light_energy = 24.0
	vent_light.spot_range = 14.0
	vent_light.spot_angle = 44.0
	vent_light.spot_angle_attenuation = 1.6
	vent_light.spot_attenuation = 1.25
	vent_light.shadow_enabled = true
	var light_pos := Vector3(VENT.x - 0.12, VENT.y + 0.42, VENT.z - 1.45)
	kit.put(g, vent_light, "VentMorningLight", light_pos)
	vent_light.basis = Basis.looking_at(Vector3(VENT.x + 0.72, 0.0, 3.65) - light_pos, Vector3.UP)

	# Soft, wide, low-energy cool-slate room bounce so shadows group cleanly into one quiet value.
	var bounce := OmniLight3D.new()
	bounce.light_color = Color("9ab2cc")
	bounce.light_energy = 0.75
	bounce.omni_range = 10.5
	bounce.omni_attenuation = 1.15
	bounce.shadow_enabled = false
	kit.put(g, bounce, "VentBounce", Vector3(2.35, 1.95, 3.55))

	# Feathered volumetric morning shaft aligned strictly along the aperture light vector.
	var shaft_start := VENT + Vector3(0.0, -0.02, 0.14)
	var shaft_end := Vector3(VENT.x + 0.65, 0.08, 3.35)
	var shaft_vec := shaft_end - shaft_start
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = SHAFT_SHADER
	shaft_mat.set_shader_parameter("beam_color", Color("cfe3f7"))
	shaft_mat.set_shader_parameter("opacity", 0.15)
	shaft_mat.set_shader_parameter("streak_count", 5.0)
	shaft_mat.set_shader_parameter("dust_strength", 0.38)
	var shaft_mid := (shaft_start + shaft_end) * 0.5
	var y_axis := shaft_vec.normalized()
	for idx in 2:
		var shaft := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.05, shaft_vec.length())
		shaft.mesh = quad
		shaft.material_override = shaft_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit.put(g, shaft, "VentLightShaft" if idx == 0 else "VentLightShaftB", shaft_mid)
		var hint := Vector3(1, 0, 0) if idx == 0 else Vector3(0, 0, 1)
		var x_axis := y_axis.cross(hint).normalized()
		var z_axis := x_axis.cross(y_axis).normalized()
		shaft.basis = Basis(x_axis, y_axis, z_axis)

	kit.furniture(g, "Washstand", "washstand", Vector3(5.0, 0, 6.42), PI, {"width": 0.8, "depth": 0.54, "height": 0.84})
	_contact_shadow(g, "MWashShadow", Vector3(5.0, 0, 6.42), Vector2(1.05, 0.78), 0.48)
	kit.furniture(g, "Chest", "foot_chest", Vector3(VENT.x, 0, 1.45))
	_contact_shadow(g, "MChestShadow", Vector3(VENT.x, 0, 1.45), Vector2(1.15, 0.85), 0.54)
	var rug := Rug.new()
	rug.size = Vector2(1.4, 2.0)
	rug.material_key = "runner"
	kit.put(g, rug, "Rug", Vector3(1.4, 0, 4.6), PI * 0.5)
	var lap := kit.group("Lap", g)
	kit.put(lap, Marker3D.new(), "VentWall", Vector3(1.0, 0, 1.7))
	kit.put(lap, Marker3D.new(), "WestWall", Vector3(0.7, 0, 4.2))
	kit.put(lap, Marker3D.new(), "Window", Vector3(M_WINDOW_X, 0, 6.1))
	kit.put(lap, Marker3D.new(), "Alcove", Vector3(5.0, 0, 5.6))
	_pose(g, "WakeLook", Vector3(3.8, 0.95, 2.7), Vector3(DOOR_X, 1.1, 1.0))
	var cam := Camera3D.new()
	cam.fov = 58.0
	kit.put(g, cam, "VentCam", Vector3(2.1, 1.55, 3.1))
	cam.basis = Basis.looking_at(VENT - cam.position, Vector3.UP)
	_pose(g, "VentInside", Vector3(VENT.x, VENT.y, VENT.z - 0.4), Vector3(VENT.x, VENT.y, -2.0))
	kit.height = H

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

func _cameras(room: Node3D) -> void:
	var enter := Camera3D.new()
	enter.fov = 62.0
	var from := Vector3(DOOR_X, 1.6, -1.6)
	kit.put(room, enter, "EnterCam", from)
	enter.basis = Basis.looking_at(Vector3(DOOR_X, 1.3, 2.0) - from, Vector3.UP)
	var sleep := Camera3D.new()
	sleep.fov = 60.0
	kit.put(room, sleep, "SleepCam", Vector3(3.85, 0.82, 2.75))
	sleep.basis = Basis.looking_at(LAMP + Vector3(0, -0.02, 0) - sleep.position, Vector3.UP)
	sleep.rotate_object_local(Vector3.FORWARD, deg_to_rad(-14.0))
