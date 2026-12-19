@tool
extends Resource
## Project art direction. Keep one authored .tres, duplicate only mutable scene state.
@export_group("Daylight")
@export var daylight: Environment
@export var sun := Color("ffe0b6")
@export var fill := Color("bbd4f1")
@export var shade := Color("20374e")
@export var street_ink := Color("302219")
@export var lamplight := Color("ffda93")
@export var plaster := Color("e5d8bf")
@export var stone := Color("bfb5a5")
@export var tile := Color("537d76")
@export var cinnabar := Color("b34c37")
@export var indigo := Color("324a62")
@export var signboard := Color("282525")
@export var ivory := Color("fff0cf")
@export_range(0.0, 1.0) var ink_opacity := 0.58
@export_range(0.5, 2.5) var ink_width := 0.92
@export_range(0.0, 1.0) var shadow_ink_opacity := 0.13
@export_group("Darkroom")
@export var night_sky := Color("11192a")
@export var night_fill := Color("6b8fc7")
@export var night_fog := Color("213657")
@export_group("Type")
@export var shop: FontFile
@export var sign_face: FontFile
@export var notice: FontFile
@export var roman: FontFile
@export var interface_face: Font

@export_group("Body")
@export var porcelain := Color("e4dfd4")
@export var timber := Color("9a7958")
@export var frame := Color("614c3e")
@export var board := Color("c2a886")
@export var hide_color := Color("744b37")
@export var cord := Color("b7a589")
@export_group("Hardware")
@export var iron := Color("41464a")
@export var steel := Color("686d70")
@export var rubber := Color("282b2e")
@export var brass := Color("c5a260")
@export var antique := Color("896b42")
@export_group("Feedback")
@export var focus := Color("e9bc68")
@export var valid := Color("83b9a2")
@export var blocked := Color("d77b68")
@export_range(0.0, 1.0, 0.01) var brass_roughness := 0.31
@export_range(0.0, 1.0, 0.01) var wood_roughness := 0.68

func ink_settings() -> Dictionary:
	return {
		"lit_ink_color": street_ink, "lit_ink_opacity": ink_opacity,
		"dark_edge_color": shade.lightened(0.21), "crease_weight": 0.34, "dark_edge_opacity": shadow_ink_opacity,
		"edge_radius": ink_width, "fade_start": 26.0, "fade_end": 50.0,
	}

## The street kit retains its modelled joinery and uses this project's paints.
## Values are [base colour, metal, emissive].
func architecture(key: String) -> Array:
	match key:
		"BrassAged": return [brass, true, false]
		"BrassDark": return [antique, true, false]
		"CastIron", "KawaraTile": return [iron, true, false]
		"AshlarGranite_Dark", "MossyGranite": return [stone.darkened(0.34), false, false]
		"AshlarGranite_Light", "WhiteGranite", "GaugeFace": return [stone, false, false]
		"PlasterShikkui", "NorenCrest", "SignboardPlaque": return [plaster, false, false]
		"WarmWood", "AgedBamboo": return [timber, false, false]
		"RedBrick_Tatsuno", "ValveRed": return [cinnabar, false, false]
		"IndigoNoren", "WindowGlass": return [indigo, false, false]
		"DarkTimber", "SignboardInk": return [frame.darkened(0.27), false, false]
		"VerdigrisCopper": return [tile, true, false]
		"VerdigrisTrim": return [tile.lightened(0.13), true, false]
		"GasLampGlow", "ShojiWarm": return [lamplight, false, true]
		"LanternPaper": return [cinnabar.lightened(0.18), false, true]
		_: return []

func surface_color(role: String) -> Color:
	match role:
		"floor": return stone
		"wall": return plaster
		"ceiling": return porcelain
		"door": return timber
		"interactable": return board
		"character": return porcelain
		"character_joint": return iron
		_: return Color("c9bdac")

func covers(face: Font, copy: String) -> bool:
	if face == null:
		return false
	for i in copy.length():
		var code := copy.unicode_at(i)
		if code > 32 and not face.has_char(code):
			return false
	return true

## Test the whole inscription before shaping. Never mix two Chinese faces on one board.
func type_for(copy: String, role: StringName = &"sign") -> Font:
	var face: Font = sign_face
	match role:
		&"shop": face = shop
		&"notice": face = notice
		&"roman": face = roman
		&"ui": return interface_face
	if covers(face, copy):
		return face
	if not covers(sign_face, copy):
		push_warning("No local lettering for part of «%s»" % copy)
	return sign_face

var _weights: Dictionary[Font, FontVariation] = {}

func letter(label: Label3D, copy: String, role: StringName = &"sign") -> void:
	label.set_meta(&"lettering", role)
	var chosen := type_for(copy, role)
	if chosen != null and (chosen == notice or chosen == roman):
		# Thinnest strokes can be subpixel at street viewing distances.
		if not _weights.has(chosen):
			var weight := FontVariation.new()
			weight.base_font = chosen
			weight.variation_embolden = 0.4
			_weights[chosen] = weight
		chosen = _weights[chosen]
	if chosen != null:
		label.font = chosen
	label.text = copy

func finish(color: Color, metal: float, rough: float, highlight := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	if highlight:
		mat.set_meta("focus_trim", true)
	return mat

func hardware() -> StandardMaterial3D:
	return finish(brass, 0.76, brass_roughness, true)

func wood(tone: Color) -> StandardMaterial3D:
	return finish(tone, 0.025, wood_roughness)
