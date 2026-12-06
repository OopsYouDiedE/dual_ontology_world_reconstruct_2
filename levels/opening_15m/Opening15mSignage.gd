extends RefCounted
class_name Opening15mSignage
## High-readability 3D diegetic 1900 signage, wayfinding plaques, rule notice boards,
## and the Metropolitan Transit Station Exit arch for the 15-minute opening level.
##
## Designed so BOTH human players and the 3-raycast AI (Layer 2 vision markers) can
## immediately read where to go next and which 1900 World-OS rules apply.

const FurnitureCatalog := preload("res://world/furniture/AcademyFurnitureCatalog.gd")

const CREAM_TEXT := Color("f6ecd4")
const DARK_INK := Color("1d1712")
const LAMP_WARM := Color("ffd08a")
const EXIT_GOLD := Color("ffc857")


## Builds a framed dark-walnut & antique-brass wayfinding plaque with double-sided
## high-readability Label3D text, a warm downward brass lamp glow, and a Layer-2
## StaticBody3D vision marker for the 3-ray AI.
static func build_wayfinding_sign(
	parent: Node3D,
	id: String,
	pos: Vector3,
	yaw: float,
	label_text: String,
	target_room: String,
	hint_dir: Vector3
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "WayfindingSign_" + id
	body.collision_layer = 2
	body.collision_mask = 0
	body.position = pos
	body.rotation.y = yaw
	body.set_meta("vision_id", id)
	body.set_meta("vision_tag", "wayfinding_sign")
	body.set_meta("vision_target", target_room)
	body.set_meta("vision_dir", hint_dir)
	body.set_meta("vision_state", "active")

	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")

	var plaque_w := clampf(1.35 + float(label_text.length()) * 0.055, 1.85, 3.8)
	var plaque_h := 0.58
	var plaque_d := 0.08
	var rail := 0.045

	# Layer-2 raycast volume slightly padded for reliable 3-ray detection
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(plaque_w + 0.16, plaque_h + 0.16, 0.34)
	cs.shape = sh
	body.add_child(cs)

	# Dark-walnut backboard plaque
	_add_box(body, "PlaqueBoard", Vector3.ZERO, Vector3(plaque_w, plaque_h, plaque_d), mat_walnut)

	# Antique-brass outer frame rails
	var frame_d := plaque_d + 0.025
	_add_box(body, "FrameTop", Vector3(0.0, plaque_h * 0.5 + rail * 0.5, 0.0), Vector3(plaque_w + rail * 2.0, rail, frame_d), mat_brass)
	_add_box(body, "FrameBottom", Vector3(0.0, -plaque_h * 0.5 - rail * 0.5, 0.0), Vector3(plaque_w + rail * 2.0, rail, frame_d), mat_brass)
	_add_box(body, "FrameLeft", Vector3(-plaque_w * 0.5 - rail * 0.5, 0.0, 0.0), Vector3(rail, plaque_h, frame_d), mat_brass)
	_add_box(body, "FrameRight", Vector3(plaque_w * 0.5 + rail * 0.5, 0.0, 0.0), Vector3(rail, plaque_h, frame_d), mat_brass)

	# Wrought-iron top mounting hangers
	var hanger_x := plaque_w * 0.34
	_add_box(body, "HangerLeft", Vector3(-hanger_x, plaque_h * 0.5 + 0.14, 0.0), Vector3(0.04, 0.22, 0.04), mat_iron)
	_add_box(body, "HangerRight", Vector3(hanger_x, plaque_h * 0.5 + 0.14, 0.0), Vector3(0.04, 0.22, 0.04), mat_iron)

	# Double-sided crisp Label3D text (front +Z and back -Z so readable from both sides)
	var wrap_px := (plaque_w - 0.22) / 0.008
	_add_sign_label(body, "LabelFront", label_text, Vector3(0.0, 0.0, plaque_d * 0.5 + 0.008), 0.0, wrap_px)
	_add_sign_label(body, "LabelBack", label_text, Vector3(0.0, 0.0, -plaque_d * 0.5 - 0.008), PI, wrap_px)

	# Subtle warm downward brass picture-lamp hood and glow
	var lamp_y := plaque_h * 0.5 + 0.12
	var lamp_w := minf(plaque_w * 0.42, 0.95)
	_add_box(body, "LampHood", Vector3(0.0, lamp_y, 0.0), Vector3(lamp_w, 0.055, 0.22), mat_brass)
	_add_box(body, "LampDiffuser", Vector3(0.0, lamp_y - 0.03, 0.0), Vector3(lamp_w - 0.08, 0.02, 0.14), _emissive_glass(Color("ffe4b0"), Color("ffbf69"), 1.35))

	var lamp_light := OmniLight3D.new()
	lamp_light.name = "BrassLampGlow"
	lamp_light.position = Vector3(0.0, lamp_y - 0.08, 0.0)
	lamp_light.light_color = LAMP_WARM
	lamp_light.light_energy = 0.55
	lamp_light.omni_range = 2.5
	lamp_light.omni_attenuation = 1.6
	lamp_light.shadow_enabled = false
	body.add_child(lamp_light)

	parent.add_child(body)
	return body


## Builds a framed 3D wall notice board / rule plaque (e.g., 302 Door-back Official Notice,
## 304 Charred Page, C-03 Literal Brass Sign, I-05 Antimeme Chalkboard) with a 3D walnut &
## brass frame, context-matched paper/brass/chalkboard backing, and readable Label3D text.
static func build_rule_plaque(
	parent: Node3D,
	id: String,
	pos: Vector3,
	yaw: float,
	title: String,
	subtitle: String,
	accent_color: Color
) -> Node3D:
	var root := Node3D.new()
	root.name = "RulePlaque_" + id
	root.position = pos
	root.rotation.y = yaw

	var mat_walnut := FurnitureCatalog.material("walnut_varnish")
	var mat_brass := FurnitureCatalog.material("brass_antique")

	var board_w := 1.48
	var board_h := 1.04
	var board_d := 0.055
	var frame_t := 0.06
	var frame_d := 0.09

	var key := (id + " " + title).to_lower()
	var is_chalk := ("chalk" in key) or ("antimeme" in key) or ("i05" in key) or ("i-05" in key)
	var is_brass := ("brass" in key) or ("c03" in key) or ("c-03" in key) or ("marble" in key) or ("literal" in key)
	var is_charred := ("charred" in key) or ("304" in key)

	var surface_mat: StandardMaterial3D
	var is_dark_surface := false
	if is_chalk:
		surface_mat = FurnitureCatalog.material("slate_honed")
		is_dark_surface = true
	elif is_brass:
		surface_mat = mat_brass
		is_dark_surface = false
	elif is_charred:
		surface_mat = FurnitureCatalog.material("linen_cream").duplicate() as StandardMaterial3D
		surface_mat.albedo_color = Color("b6a184")
		is_dark_surface = false
	else:
		surface_mat = FurnitureCatalog.material("linen_cream")
		is_dark_surface = false

	# Wooden backing + paper/chalkboard/brass display surface
	_add_box(root, "Backing", Vector3(0.0, 0.0, -0.015), Vector3(board_w, board_h, board_d), mat_walnut)
	_add_box(root, "Surface", Vector3(0.0, 0.0, board_d * 0.5 - 0.008), Vector3(board_w - 0.06, board_h - 0.06, 0.018), surface_mat)

	# 3D molded dark-walnut frame around the notice board
	_add_box(root, "FrameTop", Vector3(0.0, board_h * 0.5 + frame_t * 0.5, 0.0), Vector3(board_w + frame_t * 2.0, frame_t, frame_d), mat_walnut)
	_add_box(root, "FrameBottom", Vector3(0.0, -board_h * 0.5 - frame_t * 0.5, 0.0), Vector3(board_w + frame_t * 2.0, frame_t, frame_d), mat_walnut)
	_add_box(root, "FrameLeft", Vector3(-board_w * 0.5 - frame_t * 0.5, 0.0, 0.0), Vector3(frame_t, board_h, frame_d), mat_walnut)
	_add_box(root, "FrameRight", Vector3(board_w * 0.5 + frame_t * 0.5, 0.0, 0.0), Vector3(frame_t, board_h, frame_d), mat_walnut)

	# Brass corner brackets
	var cx := board_w * 0.5 + frame_t * 0.45
	var cy := board_h * 0.5 + frame_t * 0.45
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			_add_box(root, "Corner_%d_%d" % [int(sx), int(sy)], Vector3(cx * sx, cy * sy, 0.008), Vector3(0.09, 0.09, frame_d + 0.01), mat_brass)

	# Accent header trim strip
	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = accent_color
	accent_mat.roughness = 0.45
	accent_mat.metallic = 0.25
	accent_mat.emission_enabled = true
	accent_mat.emission = accent_color
	accent_mat.emission_energy_multiplier = 0.28
	_add_box(root, "AccentHeaderBar", Vector3(0.0, board_h * 0.5 - 0.055, board_d * 0.5 + 0.006), Vector3(board_w - 0.10, 0.032, 0.014), accent_mat)

	# Thin horizontal divider between title and body text
	_add_box(root, "TitleDivider", Vector3(0.0, 0.16, board_d * 0.5 + 0.004), Vector3(board_w - 0.18, 0.014, 0.01), mat_brass)

	# Readable title & subtitle Label3D
	var text_z := board_d * 0.5 + 0.016
	var title_lbl := Label3D.new()
	title_lbl.name = "TitleLabel"
	title_lbl.text = title
	title_lbl.position = Vector3(0.0, 0.30, text_z)
	title_lbl.font_size = 26
	title_lbl.pixel_size = 0.0068
	title_lbl.modulate = accent_color.lightened(0.35) if is_dark_surface else accent_color.darkened(0.35)
	title_lbl.outline_modulate = Color.BLACK if is_dark_surface else Color("f6ecd4")
	title_lbl.outline_size = 6
	title_lbl.shaded = false
	title_lbl.double_sided = false
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.width = (board_w - 0.18) / 0.0068
	root.add_child(title_lbl)

	var body_lbl := Label3D.new()
	body_lbl.name = "SubtitleLabel"
	body_lbl.text = subtitle
	body_lbl.position = Vector3(0.0, -0.14, text_z)
	body_lbl.font_size = 20
	body_lbl.pixel_size = 0.0060
	body_lbl.modulate = CREAM_TEXT if is_dark_surface else DARK_INK
	body_lbl.outline_modulate = Color.BLACK if is_dark_surface else Color("f0e5ce")
	body_lbl.outline_size = 5
	body_lbl.shaded = false
	body_lbl.double_sided = false
	body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_lbl.width = (board_w - 0.20) / 0.0060
	root.add_child(body_lbl)

	# Layer-2 vision marker so the 3-ray AI can also detect the plaque
	var vm := StaticBody3D.new()
	vm.name = "VM_" + id
	vm.collision_layer = 2
	vm.collision_mask = 0
	vm.set_meta("vision_id", id)
	vm.set_meta("vision_tag", "rule_plaque")
	vm.set_meta("vision_state", "active")
	var vcs := CollisionShape3D.new()
	var vsh := BoxShape3D.new()
	vsh.size = Vector3(board_w + 0.12, board_h + 0.12, 0.28)
	vcs.shape = vsh
	vm.add_child(vcs)
	root.add_child(vm)

	# Soft sconce illumination for dim corridors
	var glow := OmniLight3D.new()
	glow.name = "PlaqueLight"
	glow.position = Vector3(0.0, board_h * 0.5 + 0.10, 0.24)
	glow.light_color = LAMP_WARM
	glow.light_energy = 0.38
	glow.omni_range = 2.0
	glow.omni_attenuation = 1.7
	glow.shadow_enabled = false
	root.add_child(glow)

	parent.add_child(root)
	return root


## Builds a grand brass-and-iron Metropolitan Transit Station Exit arch with a glowing
## warm golden exit transom and warm golden OmniLight3D beacon.
static func build_exit_portal_arch(parent: Node3D, pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "ExitPortalArch"
	root.position = pos

	var mat_brass := FurnitureCatalog.material("brass_antique")
	var mat_iron := FurnitureCatalog.material("iron_wrought")
	var mat_slate := FurnitureCatalog.material("slate_honed")
	var mat_gold_glass := _emissive_glass(Color("fff2cc"), EXIT_GOLD, 1.75)

	var span_half := 2.65
	var pillar_h := 3.75

	# Brass threshold strip on the platform floor
	_add_box(root, "ExitBrassThreshold", Vector3(0.0, 0.02, 0.0), Vector3(span_half * 2.0 + 0.5, 0.04, 0.48), mat_brass)

	# Left & Right grand wrought-iron + antique-brass columns
	for side_name in ["Left", "Right"]:
		var sx := -1.0 if side_name == "Left" else 1.0
		var px := span_half * sx
		# Honed slate plinth
		_add_box(root, "Plinth" + side_name, Vector3(px, 0.22, 0.0), Vector3(0.68, 0.44, 0.68), mat_slate)
		# Main wrought-iron column shaft
		_add_box(root, "Column" + side_name, Vector3(px, 0.44 + (pillar_h - 0.74) * 0.5, 0.0), Vector3(0.42, pillar_h - 0.74, 0.42), mat_iron)
		# Brass vertical fluting trim & collars
		_add_box(root, "BrassCollarLow" + side_name, Vector3(px, 0.52, 0.0), Vector3(0.52, 0.12, 0.52), mat_brass)
		_add_box(root, "BrassCollarMid" + side_name, Vector3(px, 2.05, 0.0), Vector3(0.48, 0.10, 0.48), mat_brass)
		_add_box(root, "BrassCapital" + side_name, Vector3(px, pillar_h - 0.18, 0.0), Vector3(0.62, 0.24, 0.62), mat_brass)
		_add_box(root, "BrassTrimFront" + side_name, Vector3(px, 2.0, 0.22), Vector3(0.10, pillar_h - 0.9, 0.04), mat_brass)
		_add_box(root, "BrassTrimBack" + side_name, Vector3(px, 2.0, -0.22), Vector3(0.10, pillar_h - 0.9, 0.04), mat_brass)
		# Warm golden globe lantern atop each capital
		_add_box(root, "LanternCap" + side_name, Vector3(px, pillar_h + 0.24, 0.0), Vector3(0.32, 0.07, 0.32), mat_brass)
		_add_box(root, "LanternGlobe" + side_name, Vector3(px, pillar_h + 0.08, 0.0), Vector3(0.24, 0.26, 0.24), mat_gold_glass)

	# Grand overhead iron lintel & decorative transom cornice
	var total_w := span_half * 2.0 + 0.9
	_add_box(root, "LowerLintelIron", Vector3(0.0, 3.06, 0.0), Vector3(total_w, 0.16, 0.44), mat_iron)
	_add_box(root, "LowerLintelBrass", Vector3(0.0, 3.16, 0.0), Vector3(total_w + 0.1, 0.06, 0.48), mat_brass)
	_add_box(root, "UpperCorniceIron", Vector3(0.0, 3.92, 0.0), Vector3(total_w + 0.24, 0.18, 0.52), mat_iron)
	_add_box(root, "UpperCorniceBrass", Vector3(0.0, 4.04, 0.0), Vector3(total_w + 0.36, 0.08, 0.58), mat_brass)
	_add_box(root, "CrownCrest", Vector3(0.0, 4.24, 0.0), Vector3(1.4, 0.32, 0.22), mat_brass)

	# Glowing warm golden exit transom panel
	var transom_w := span_half * 2.0 - 0.48
	var transom_h := 0.64
	var transom_y := 3.52
	_add_box(root, "TransomGlowBox", Vector3(0.0, transom_y, 0.0), Vector3(transom_w, transom_h, 0.22), mat_gold_glass)
	_add_box(root, "TransomFrameTop", Vector3(0.0, transom_y + transom_h * 0.5 + 0.025, 0.0), Vector3(transom_w + 0.12, 0.05, 0.28), mat_brass)
	_add_box(root, "TransomFrameBot", Vector3(0.0, transom_y - transom_h * 0.5 - 0.025, 0.0), Vector3(transom_w + 0.12, 0.05, 0.28), mat_brass)

	# Decorative iron mullions flanking the glowing transom
	for mx in [-span_half + 0.34, span_half - 0.34]:
		_add_box(root, "TransomMullion_%d" % int(signf(mx)), Vector3(mx, transom_y, 0.0), Vector3(0.08, transom_h + 0.12, 0.30), mat_iron)

	# Double-sided exit transom Label3D
	var exit_text := "大都会站台出口 · METROPOLITAN PLATFORM EXIT"
	for face_idx in range(2):
		var lbl := Label3D.new()
		lbl.name = "ExitTransomLabel_%d" % face_idx
		lbl.text = exit_text
		lbl.position = Vector3(0.0, transom_y, 0.125 if face_idx == 0 else -0.125)
		lbl.rotation.y = 0.0 if face_idx == 0 else PI
		lbl.font_size = 28
		lbl.pixel_size = 0.008
		lbl.modulate = Color("fff9e6")
		lbl.outline_modulate = Color("2b1906")
		lbl.outline_size = 10
		lbl.shaded = false
		lbl.double_sided = true
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		root.add_child(lbl)

	# Warm golden beacon OmniLight3D so the player immediately sees the exit goal
	var beacon := OmniLight3D.new()
	beacon.name = "ExitGoldenBeacon"
	beacon.position = Vector3(0.0, 3.15, 0.0)
	beacon.light_color = EXIT_GOLD
	beacon.light_energy = 2.6
	beacon.omni_range = 14.0
	beacon.omni_attenuation = 1.2
	beacon.shadow_enabled = false
	root.add_child(beacon)

	# Layer-2 vision marker for the 3-ray AI
	var vm := StaticBody3D.new()
	vm.name = "VM_exit_portal_arch"
	vm.collision_layer = 2
	vm.collision_mask = 0
	vm.position = Vector3(0.0, 2.6, 0.0)
	vm.set_meta("vision_id", "exit_portal_arch")
	vm.set_meta("vision_tag", "exit_portal")
	vm.set_meta("vision_target", "platform_exit")
	vm.set_meta("vision_state", "active")
	var vcs := CollisionShape3D.new()
	var vsh := BoxShape3D.new()
	vsh.size = Vector3(total_w, 2.2, 0.9)
	vcs.shape = vsh
	vm.add_child(vcs)
	root.add_child(vm)

	parent.add_child(root)
	return root


static func _add_box(parent: Node3D, n: String, center: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.position = center
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _add_sign_label(parent: Node3D, n: String, txt: String, pos: Vector3, yaw: float, wrap_px: float) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = n
	lbl.text = txt
	lbl.position = pos
	lbl.rotation.y = yaw
	lbl.modulate = CREAM_TEXT
	lbl.outline_modulate = Color.BLACK
	lbl.outline_size = 8
	lbl.font_size = 26
	lbl.pixel_size = 0.008
	lbl.double_sided = true
	lbl.shaded = false
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.width = wrap_px
	parent.add_child(lbl)
	return lbl


static func _emissive_glass(albedo: Color, emission_col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.25
	m.metallic = 0.05
	m.emission_enabled = true
	m.emission = emission_col
	m.emission_energy_multiplier = energy
	return m
