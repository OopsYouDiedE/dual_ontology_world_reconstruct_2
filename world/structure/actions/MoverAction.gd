@tool
class_name MoverAction
extends LevelAction
## Drive a LevelMover3D: open, close, toggle or play its cycle.

enum Command { OPEN, CLOSE, TOGGLE, PLAY }
@export var mover: NodePath
@export var command: Command = Command.TOGGLE
@export var wait := false

func run(trigger: Node, _ctx: Dictionary) -> void:
	var m := resolve(trigger, mover) as LevelMover3D
	if m == null:
		return
	match command:
		Command.OPEN: m.open()
		Command.CLOSE: m.close()
		Command.TOGGLE: m.toggle()
		Command.PLAY: m.play()
	var loops := command == Command.PLAY and m.mode == LevelMover3D.Mode.PING_PONG_LOOP
	if wait and not loops and m.is_inside_tree():
		await m.motion_finished

func describe() -> String:
	return "%s %s" % [["打开", "关闭", "切换", "播放"][command], mover]
