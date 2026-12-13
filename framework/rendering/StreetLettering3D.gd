@tool
extends Label3D
## Editable 3D lettering for a shopfront, office, notice, or imported instrument.
## Set inscription, not individual glyph meshes. A change selects one face for all lines.
const STYLE := preload("res://framework/rendering/WhiteboxStyle.tres")
@export_enum("shop", "sign", "notice", "roman", "ui") var role: String = "sign":
	set(value):
		role = value
		_typeset()
@export_multiline var inscription: String:
	set(value):
		inscription = value
		_typeset()

func _ready() -> void:
	_typeset()

func _typeset() -> void:
	STYLE.letter(self, inscription, StringName(role))
	outline_size = 0
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	double_sided = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
