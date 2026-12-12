@tool
class_name RoomLight3D
extends OmniLight3D
## A room light authored in the structure scene: move it, change range/colour in the Inspector.
## RoomLighting adopts these instead of placing its own lights. `kind` decides what drives it:
##   lamp    indoor lamp, coloured by the room's mood (stage climate)
##   hearth  stove fire, flickers
##   window  exterior aperture, follows the clock (the only light the time of day touches)
##   fill    soft ceiling fill, left as authored


@export_enum("lamp", "hearth", "window", "fill") var kind: String = "lamp":
	set(v):
		kind = v
		_tune()

func _ready() -> void:
	add_to_group(&"room_light")
	_tune()

func _tune() -> void:
	if kind in ["lamp", "hearth", "window"]:
		shadow_enabled = (kind != "fill")
		light_energy = 1.6 if kind == "hearth" else (1.2 if kind == "lamp" else 1.0)
