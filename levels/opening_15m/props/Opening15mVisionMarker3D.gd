@tool
class_name Opening15mVisionMarker3D
extends StaticBody3D
## A visible, authored object that the playtest pilot's rays can also read. The object's real
## meshes are ordinary children; this node adds a Layer-2 probe (no collision with the player)
## carrying `vision_id / vision_tag / vision_room / vision_state` and reacts when the rule
## simulation changes the state: `On_<state>[|<state>]` children show only in those states,
## `tint_colors` recolour an emissive mesh, `light_colors` recolour a light, and
## `state_rotation` tilts a child (e.g. a knocked candlestick).

signal state_changed(state: String)

@export var vision_id := ""
@export var vision_tag := ""
@export var vision_room := ""
@export var vision_state := "":
	set(v):
		vision_state = v
		if is_inside_tree():
			_apply_state()
@export var probe_size := Vector3.ONE
## Mesh whose emission/albedo follows the state (path relative to this node).
@export var tint_target: NodePath
@export var tint_colors: Dictionary = {}
@export var light_target: NodePath
@export var light_colors: Dictionary = {}
@export var rotation_target: NodePath
@export var state_rotation: Dictionary = {}

var _tint_material: StandardMaterial3D

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	if not Engine.is_editor_hint() and get_node_or_null("Probe") == null:
		var cs := CollisionShape3D.new()
		cs.name = "Probe"
		var shape := BoxShape3D.new()
		shape.size = probe_size
		cs.shape = shape
		add_child(cs)
	_sync_meta()
	_apply_state()

func _sync_meta() -> void:
	set_meta("vision_id", vision_id)
	set_meta("vision_tag", vision_tag)
	set_meta("vision_room", vision_room)
	set_meta("vision_state", vision_state)

## Called by the rule simulation; also refreshes the metadata the pilot's rays read.
func set_vision_state(state: String) -> void:
	if state == vision_state:
		return
	vision_state = state
	set_meta("vision_state", state)
	state_changed.emit(state)

func _apply_state() -> void:
	set_meta("vision_state", vision_state)
	for child in get_children():
		if child.name.begins_with("On_") and child is Node3D:
			(child as Node3D).visible = vision_state in String(child.name).substr(3).split("|")
	if tint_colors.has(vision_state):
		var mi := get_node_or_null(tint_target) as MeshInstance3D
		if mi != null:
			if _tint_material == null:
				var src := mi.material_override as StandardMaterial3D
				_tint_material = (src.duplicate() as StandardMaterial3D) if src != null else StandardMaterial3D.new()
				_tint_material.emission_enabled = true
				mi.material_override = _tint_material
			var c: Color = tint_colors[vision_state]
			_tint_material.albedo_color = c
			_tint_material.emission = c
			_tint_material.emission_energy_multiplier = 1.6
	if light_colors.has(vision_state):
		var lt := get_node_or_null(light_target) as Light3D
		if lt != null:
			lt.light_color = light_colors[vision_state]
	if state_rotation.has(vision_state):
		var rt := get_node_or_null(rotation_target) as Node3D
		if rt != null:
			rt.rotation_degrees = state_rotation[vision_state]
