extends Resource
## 主角和公共界面的默认手感。通过 GameFeel.tres 编辑，重新运行场景生效。
const PlayerFeelProfile := preload("PlayerFeelProfile.gd")
## 移动与跳跃。
@export var movement: PlayerFeelProfile = preload("PlayerFeelProfile.tres")
const CameraFeelProfile := preload("CameraFeelProfile.gd")
## 镜头与视角。
@export var camera: CameraFeelProfile = preload("CameraFeelProfile.tres")
const CarryProfile := preload("CarryProfile.gd")
## 搬运与投掷。
@export var carry: CarryProfile = preload("CarryProfile.tres")
const InteractionProfile := preload("res://framework/interaction/InteractionProfile.gd")
## 交互与拾取。
@export var interaction: InteractionProfile = preload("res://framework/interaction/InteractionProfile.tres")

@export_group("镜头反馈")
## 震动衰减速度（默认 1.6）。
@export_range(0.1, 8, 0.1) var trauma_decay := 1.6
## 震动噪声频率（默认 18.0）。
@export_range(1, 60, 0.5, "suffix:Hz") var noise_frequency := 18.0
## 视场回正时间（默认 0.14）。
@export_range(0.01, 1, 0.01, "suffix:s") var fov_return_smooth_time := 0.14
## 视场冲击半衰期（默认 0.08）。
@export_range(0.01, 1, 0.01, "suffix:s") var fov_target_half_life := 0.08
## 落地镜头回正时间（默认 0.09）。
@export_range(0.01, 1, 0.01, "suffix:s") var landing_smooth_time := 0.09
## 落地镜头下沉半衰期（默认 0.06）。
@export_range(0.01, 1, 0.01, "suffix:s") var landing_target_half_life := 0.06

@export_group("背包反馈")
## 常驻背包轮盘透明度。
@export_range(0, 1, 0.01) var hud_alpha := 0.50
## 背包提示的停留和淡出总时长。
@export_range(0.1, 5, 0.05, "suffix:s") var notice_duration := 1.45

@export_group("鼠标操作")
## 交换放置与投掷键。蓄力中按放置键取消，界面操作和工具按键不变。
@export var swap_throw_buttons := false

var throw_button: MouseButton:
	get:
		return MOUSE_BUTTON_LEFT if swap_throw_buttons else MOUSE_BUTTON_RIGHT
var place_button: MouseButton:
	get:
		return MOUSE_BUTTON_RIGHT if swap_throw_buttons else MOUSE_BUTTON_LEFT
var place_label: String:
	get:
		return "右键" if swap_throw_buttons else "左键"
var throw_label: String:
	get:
		return "左键" if swap_throw_buttons else "右键"

@export_group("移动和交互主键")
## 前进（默认 W）。
@export var key_move_up: Key = KEY_W
## 后退（默认 S）。
@export var key_move_down: Key = KEY_S
## 左移（默认 A）。
@export var key_move_left: Key = KEY_A
## 右移（默认 D）。
@export var key_move_right: Key = KEY_D
## 冲刺（默认 SHIFT）。
@export var key_rogue_sprint: Key = KEY_SHIFT
## 跳跃（默认 SPACE）。
@export var key_jump: Key = KEY_SPACE
## 主交互（默认 E）。
@export var key_interact: Key = KEY_E
## 切换交互界面（默认 V）。
@export var key_toggle_interaction_ui: Key = KEY_V

@export_group("人物操作")
## 正步（默认 ALT）。
@export var key_formal: Key = KEY_ALT
## 切换蹲姿（默认 C）。
@export var key_crouch: Key = KEY_C
## 蹲姿备用键（默认 CTRL）。
@export var key_crouch_alt: Key = KEY_CTRL
## 切换服装（默认 O）。
@export var key_outfit: Key = KEY_O
@export var key_actor: Key = KEY_F7
## 提灯开关（默认 R）。
@export var key_lamp: Key = KEY_R
## 查看怀表（默认 T）。
@export var key_watch: Key = KEY_T
## 压低视线（默认 X）。
@export var key_gaze: Key = KEY_X
## 切换鼠标捕获（默认 F1）。
@export var key_capture: Key = KEY_F1
## 显示详细信息（默认 F3）。
@export var key_details: Key = KEY_F3
## 切换第一与第三人称（默认 F4）。
@export var key_view: Key = KEY_F4
## 骑乘向左旋转（默认 Q）。
@export var key_spin_left: Key = KEY_Q
## 骑乘向右旋转（默认 C）。
@export var key_spin_right: Key = KEY_C

@export_group("背包和放置")
## 开关背包（默认 I）。
@export var key_bag: Key = KEY_I
## 背包备用键（默认 B）。
@export var key_bag_alt: Key = KEY_B
## 固定物品（默认 P）。
@export var key_pin: Key = KEY_P
## 锁定物品（默认 L）。
@export var key_lock: Key = KEY_L
## 切换主手与腰挂（默认 Tab，按住 Shift 交换双手）。
@export var key_swap: Key = KEY_TAB
## 直接取放对应的腰挂工具。
@export var key_belt_1: Key = KEY_1
@export var key_belt_2: Key = KEY_2
@export var key_belt_3: Key = KEY_3
## 收起手中物品（默认 H）。
@export var key_stow: Key = KEY_H
## 放下功能物品、卸下工具、水柱弹射或界面快速放置（默认 Q）。
@export var key_drop: Key = KEY_Q
## 旋转物品或切换桌面、推车的放置格（默认 R）。
@export var key_rotate: Key = KEY_R
## 桌面网格（默认 G）。
@export var key_grid: Key = KEY_G
## 快速放置修饰键（默认 SHIFT）。
@export var key_quick: Key = KEY_SHIFT

## 仅替换项目中第一枚物理键，保留方向键、手柄和自定义的附加绑定。
func apply_primary_keys() -> void:
	_set_primary(&"move_up", key_move_up)
	_set_primary(&"move_down", key_move_down)
	_set_primary(&"move_left", key_move_left)
	_set_primary(&"move_right", key_move_right)
	_set_primary(&"rogue_sprint", key_rogue_sprint)
	_set_primary(&"jump", key_jump)
	_set_primary(&"interact", key_interact)
	_set_primary(&"toggle_interaction_ui", key_toggle_interaction_ui)

func _set_primary(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action) or key == KEY_NONE:
		return
	var events := InputMap.action_get_events(action)
	for event in events:
		if event is InputEventKey and event.physical_keycode != KEY_NONE:
			if event.physical_keycode == key:
				return
			var replacement := event.duplicate() as InputEventKey
			replacement.physical_keycode = key
			events[events.find(event)] = replacement
			InputMap.action_erase_events(action)
			for binding in events:
				InputMap.action_add_event(action, binding)
			return
