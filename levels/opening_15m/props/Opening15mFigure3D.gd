extends Node3D
class_name Opening15mFigure3D
## A standing character on the shared 6.5-head hero pipeline (ProductionCast), idling in place.
## Used for Hale in room 304 and the corner strangers of the waiting concourse.

const Cast := preload("res://gameplay/crossing/ProductionCast.gd")

@export var hero_id := "hale"
@export var clip := &"idle"

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not Cast.attach_hero(self, hero_id):
		push_error("Opening15mFigure3D could not attach hero '%s'" % hero_id)
		return
	var anim := get_meta("animation_player", null) as AnimationPlayer
	if anim != null and anim.has_animation(clip):
		anim.play(clip)
