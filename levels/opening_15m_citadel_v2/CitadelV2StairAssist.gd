extends Node
class_name CitadelV2StairAssist
## Step-up assist for the Citadel V2 interiors. The shared RoguePlayer only snaps 0.25 m to
## the floor, but the interior stairs are stacks of solid ~0.2 m risers (no hidden ramp like the
## exterior flights), so a walking player stops dead at every tread. This node (child of the
## player, so it runs right after the player's move_and_slide) lifts the body over a riser of
## up to MAX_STEP when the walk direction is blocked by one.

const MAX_STEP := 0.34
const PROBE := 0.14

var player: CharacterBody3D

func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not player.is_on_floor():
		return
	var axes := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if axes == Vector2.ZERO:
		return
	var yaw: float = player.get("_yaw")
	var dir := Vector3(axes.x, 0.0, axes.y).rotated(Vector3.UP, yaw).normalized()
	var gt := player.global_transform
	if not player.test_move(gt, dir * PROBE):
		return  # not blocked: nothing to climb
	var up := Vector3.UP * MAX_STEP
	if player.test_move(gt, up):
		return  # no headroom to step
	var raised := gt.translated(up)
	if player.test_move(raised, dir * PROBE):
		return  # obstruction is taller than a step: a real wall
	var over := raised.translated(dir * PROBE)
	var res := KinematicCollision3D.new()
	if not player.test_move(over, Vector3.DOWN * (MAX_STEP + 0.06), res):
		return  # nothing to land on
	if res.get_normal().y < 0.7:
		return
	var land := over.origin + res.get_travel()
	if land.y - gt.origin.y < 0.02:
		return
	player.global_position = land
	player.velocity.y = 0.0
