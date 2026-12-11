extends SceneTree
## Generates reusable Godot 4.8 VisualShaderGroup (.tres) subgraphs for The Sleeping Academy:
##   1. SoftToonLightGroup.tres  (Light shader subgraph: 3-band cel ramp + attenuation)
##   2. HallInkEdgeGroup.tres    (Fragment subgraph: Fresnel ink contour & shadow-tint blend)
##   3. TarCycleTintGroup.tres   (Fragment subgraph: Global TarCycle height/time tinting)
##   4. AcademyCelDemo.tres      (Demo VisualShader instancing all 3 VisualShaderNodeGroup nodes)
##
## Run headless:
##   Godot_v4.8-stable_mono_win64_console.exe --headless --path . -s res://tools/rendering/build_visual_shader_groups.gd

const OUT_DIR := "res://framework/rendering/visual_shader_groups"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	_write_group_tres(
		OUT_DIR + "/SoftToonLightGroup.tres",
		"SoftToonLight",
		[
			["normal", 4],
			["light_dir", 4],
			["light_color", 4],
			["attenuation", 0],
			["albedo", 4],
			["shadow_tint", 4],
			["band_threshold", 0],
			["band_softness", 0],
			["shadow_floor", 0],
		],
		[
			["diffuse_out", 4],
			["lit_factor", 0],
		],
		Vector2(560, 340),
		"""float ndl = clamp(dot(normalize(normal), normalize(light_dir)), 0.0, 1.0);
float raw = ndl * attenuation;
float soft = max(band_softness, 0.005);
float mid_band = smoothstep(band_threshold * 0.45 - soft, band_threshold * 0.45 + soft, raw);
float lit_band = smoothstep(band_threshold - soft, band_threshold + soft, raw);
lit_factor = mix(shadow_floor, 1.0, clamp(mid_band * 0.45 + lit_band * 0.55, 0.0, 1.0));
vec3 shaded = mix(albedo * shadow_tint, albedo, lit_factor);
diffuse_out = shaded * light_color * (0.35 + 0.65 * lit_factor);"""
	)

	_write_group_tres(
		OUT_DIR + "/HallInkEdgeGroup.tres",
		"HallInkEdge",
		[
			["base_albedo", 4],
			["normal", 4],
			["view_dir", 4],
			["ink_color", 4],
			["rim_power", 0],
			["ink_strength", 0],
		],
		[
			["albedo_out", 4],
			["edge_mask", 0],
		],
		Vector2(540, 260),
		"""float fresnel = pow(1.0 - clamp(dot(normalize(normal), normalize(view_dir)), 0.0, 1.0), max(rim_power, 0.5));
edge_mask = smoothstep(0.52, 0.78, fresnel) * clamp(ink_strength, 0.0, 1.0);
albedo_out = mix(base_albedo, ink_color, edge_mask);"""
	)

	_write_group_tres(
		OUT_DIR + "/TarCycleTintGroup.tres",
		"TarCycleTint",
		[
			["base_albedo", 4],
			["tar_color", 4],
			["tar_intensity", 0],
			["world_y", 0],
			["tar_height", 0],
		],
		[
			["tinted_albedo", 4],
			["tar_mask", 0],
		],
		Vector2(520, 240),
		"""float h_mask = 1.0 - smoothstep(tar_height - 0.35, tar_height + 0.35, world_y);
tar_mask = clamp(tar_intensity, 0.0, 1.0) * (0.25 + 0.75 * h_mask);
tinted_albedo = mix(base_albedo, base_albedo * tar_color, tar_mask);"""
	)

	var soft_toon: VisualShaderGroup = ResourceLoader.load(OUT_DIR + "/SoftToonLightGroup.tres", "", ResourceLoader.CACHE_MODE_REPLACE)
	var hall_ink: VisualShaderGroup = ResourceLoader.load(OUT_DIR + "/HallInkEdgeGroup.tres", "", ResourceLoader.CACHE_MODE_REPLACE)
	var tar_cycle: VisualShaderGroup = ResourceLoader.load(OUT_DIR + "/TarCycleTintGroup.tres", "", ResourceLoader.CACHE_MODE_REPLACE)

	var demo := _build_demo_shader(soft_toon, hall_ink, tar_cycle)
	var err := ResourceSaver.save(demo, OUT_DIR + "/AcademyCelDemo.tres")
	if err != OK:
		push_error("Failed to save AcademyCelDemo.tres: err=%d" % err)
		quit(1)

	var code := demo.get_code()
	var has_soft := code.contains("group_SoftToonLight_")
	var has_ink := code.contains("group_HallInkEdge_")
	var has_tar := code.contains("group_TarCycleTint_")
	print("VISUAL_SHADER_GROUPS_OK: soft=%s ink=%s tar=%s code_len=%d" % [
		str(has_soft), str(has_ink), str(has_tar), code.length()
	])
	quit(0)


func _write_group_tres(
	path: String,
	group_name: String,
	inputs: Array,
	outputs: Array,
	expr_size: Vector2,
	expr_code: String
) -> void:
	var in_ports_str := ""
	var port_decl_lines: Array[String] = []
	var conns: Array[String] = []
	for i in inputs.size():
		var pname: String = inputs[i][0]
		var ptype: int = inputs[i][1]
		port_decl_lines.append("input_port_%d/name = \"%s\"" % [i, pname])
		port_decl_lines.append("input_port_%d/type = %d" % [i, ptype])
		in_ports_str += "%d,%d,%s;" % [i, ptype, pname]
		conns.append("1, %d, 2, %d" % [i, i])

	var out_ports_str := ""
	for i in outputs.size():
		var pname: String = outputs[i][0]
		var ptype: int = outputs[i][1]
		port_decl_lines.append("output_port_%d/name = \"%s\"" % [i, pname])
		port_decl_lines.append("output_port_%d/type = %d" % [i, ptype])
		out_ports_str += "%d,%d,%s;" % [i, ptype, pname]
		conns.append("2, %d, 0, %d" % [i, i])

	var esc_expr := expr_code.replace("\\", "\\\\").replace("\"", "\\\"")
	var content := """[gd_resource type="VisualShaderGroup" format=3]

[sub_resource type="VisualShaderNodeGroupOutput" id="VisualShaderNodeGroupOutput_1"]

[sub_resource type="VisualShaderNodeGroupInput" id="VisualShaderNodeGroupInput_1"]

[sub_resource type="VisualShaderNodeExpression" id="VisualShaderNodeExpression_1"]
size = Vector2(%s, %s)
expression = "%s"

[resource]
resource_name = "%s"
group_name = "%s"
input_port_count = %d
output_port_count = %d
%s
nodes/0/node = SubResource("VisualShaderNodeGroupOutput_1")
nodes/0/position = Vector2(680, 0)
nodes/1/node = SubResource("VisualShaderNodeGroupInput_1")
nodes/1/position = Vector2(-420, 0)
nodes/2/node = SubResource("VisualShaderNodeExpression_1")
nodes/2/position = Vector2(0, 0)
nodes/2/size = Vector2(%s, %s)
nodes/2/input_ports = "%s"
nodes/2/output_ports = "%s"
nodes/2/expression = "%s"
nodes/connections = PackedInt32Array(%s)
""" % [
		str(expr_size.x), str(expr_size.y), esc_expr,
		group_name, group_name,
		inputs.size(), outputs.size(),
		"\n".join(port_decl_lines),
		str(expr_size.x), str(expr_size.y),
		in_ports_str, out_ports_str, esc_expr,
		", ".join(conns),
	]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Cannot open %s for writing" % path)
		quit(1)
	f.store_string(content)
	f.close()


func _build_demo_shader(
	soft_toon: VisualShaderGroup,
	hall_ink: VisualShaderGroup,
	tar_cycle: VisualShaderGroup
) -> VisualShader:
	var vs := VisualShader.new()
	vs.set_mode(Shader.MODE_SPATIAL)

	var col_param := VisualShaderNodeColorParameter.new()
	col_param.parameter_name = "albedo_color"
	col_param.default_value_enabled = true
	col_param.default_value = Color(0.84, 0.80, 0.74, 1.0)
	vs.add_node(VisualShader.TYPE_FRAGMENT, col_param, Vector2(-820, -140), 2)

	var ink_param := VisualShaderNodeColorParameter.new()
	ink_param.parameter_name = "ink_color"
	ink_param.default_value_enabled = true
	ink_param.default_value = Color(0.11, 0.10, 0.14, 1.0)
	vs.add_node(VisualShader.TYPE_FRAGMENT, ink_param, Vector2(-820, 80), 3)

	var frag_n := VisualShaderNodeInput.new()
	frag_n.input_name = "normal"
	vs.add_node(VisualShader.TYPE_FRAGMENT, frag_n, Vector2(-820, 260), 4)

	var frag_v := VisualShaderNodeInput.new()
	frag_v.input_name = "view"
	vs.add_node(VisualShader.TYPE_FRAGMENT, frag_v, Vector2(-820, 340), 5)

	var ink_group := VisualShaderNodeGroup.new()
	ink_group.group = hall_ink
	ink_group.set_input_port_default_value(4, 3.2)
	ink_group.set_input_port_default_value(5, 0.55)
	vs.add_node(VisualShader.TYPE_FRAGMENT, ink_group, Vector2(-380, -40), 6)

	var tar_col_param := VisualShaderNodeColorParameter.new()
	tar_col_param.parameter_name = "tar_color"
	tar_col_param.default_value_enabled = true
	tar_col_param.default_value = Color(0.16, 0.14, 0.18, 1.0)
	vs.add_node(VisualShader.TYPE_FRAGMENT, tar_col_param, Vector2(-380, 240), 7)

	var tar_int_param := VisualShaderNodeFloatParameter.new()
	tar_int_param.parameter_name = "tar_intensity"
	tar_int_param.hint = VisualShaderNodeFloatParameter.HINT_RANGE
	tar_int_param.min = 0.0
	tar_int_param.max = 1.0
	tar_int_param.default_value_enabled = true
	tar_int_param.default_value = 0.0
	vs.add_node(VisualShader.TYPE_FRAGMENT, tar_int_param, Vector2(-380, 420), 8)

	var tar_group := VisualShaderNodeGroup.new()
	tar_group.group = tar_cycle
	tar_group.set_input_port_default_value(3, 0.5)
	tar_group.set_input_port_default_value(4, 1.2)
	vs.add_node(VisualShader.TYPE_FRAGMENT, tar_group, Vector2(20, 40), 9)

	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 2, 0, 6, 0)
	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 4, 0, 6, 1)
	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 5, 0, 6, 2)
	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 3, 0, 6, 3)

	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 6, 0, 9, 0)
	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 7, 0, 9, 1)
	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 8, 0, 9, 2)
	vs.connect_nodes(VisualShader.TYPE_FRAGMENT, 9, 0, 0, 0)

	var l_n := VisualShaderNodeInput.new()
	l_n.input_name = "normal"
	vs.add_node(VisualShader.TYPE_LIGHT, l_n, Vector2(-620, -180), 2)

	var l_l := VisualShaderNodeInput.new()
	l_l.input_name = "light"
	vs.add_node(VisualShader.TYPE_LIGHT, l_l, Vector2(-620, -100), 3)

	var l_c := VisualShaderNodeInput.new()
	l_c.input_name = "light_color"
	vs.add_node(VisualShader.TYPE_LIGHT, l_c, Vector2(-620, -20), 4)

	var l_a := VisualShaderNodeInput.new()
	l_a.input_name = "attenuation"
	vs.add_node(VisualShader.TYPE_LIGHT, l_a, Vector2(-620, 60), 5)

	var l_alb := VisualShaderNodeInput.new()
	l_alb.input_name = "albedo"
	vs.add_node(VisualShader.TYPE_LIGHT, l_alb, Vector2(-620, 140), 6)

	var shadow_param := VisualShaderNodeColorParameter.new()
	shadow_param.parameter_name = "shadow_tint"
	shadow_param.default_value_enabled = true
	shadow_param.default_value = Color(0.55, 0.56, 0.68, 1.0)
	vs.add_node(VisualShader.TYPE_LIGHT, shadow_param, Vector2(-620, 240), 7)

	var toon_group := VisualShaderNodeGroup.new()
	toon_group.group = soft_toon
	toon_group.set_input_port_default_value(6, 0.42)
	toon_group.set_input_port_default_value(7, 0.08)
	toon_group.set_input_port_default_value(8, 0.24)
	vs.add_node(VisualShader.TYPE_LIGHT, toon_group, Vector2(-180, -40), 8)

	vs.connect_nodes(VisualShader.TYPE_LIGHT, 2, 0, 8, 0)
	vs.connect_nodes(VisualShader.TYPE_LIGHT, 3, 0, 8, 1)
	vs.connect_nodes(VisualShader.TYPE_LIGHT, 4, 0, 8, 2)
	vs.connect_nodes(VisualShader.TYPE_LIGHT, 5, 0, 8, 3)
	vs.connect_nodes(VisualShader.TYPE_LIGHT, 6, 0, 8, 4)
	vs.connect_nodes(VisualShader.TYPE_LIGHT, 7, 0, 8, 5)
	vs.connect_nodes(VisualShader.TYPE_LIGHT, 8, 0, 0, 0)

	return vs
