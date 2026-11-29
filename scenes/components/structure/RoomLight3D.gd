@tool
class_name RoomLight3D
extends OmniLight3D
## A room light authored in the structure scene: move it, change range/colour in the Inspector.
## RoomLighting adopts these instead of placing its own lights. `kind` decides what drives it:
##   lamp    indoor lamp, coloured by the room's mood (stage climate)
##   hearth  stove fire, flickers
##   window  exterior aperture, follows the clock (the only light the time of day touches)
##   fill    soft ceiling fill, left as authored

const RenderProfile := preload("res://scenes/components/rendering/AcademyRenderProfile.gd")

@export_enum("lamp", "hearth", "window", "fill") var kind: String = "lamp":
	set(v):
		kind = v
		_tune()

func _ready() -> void:
	add_to_group(&"room_light")
	_tune()

func _tune() -> void:
	if kind in ["lamp", "hearth", "window"]:
		RenderProfile.tune_omni_light(self, kind)
