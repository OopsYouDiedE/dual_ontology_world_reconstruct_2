extends Resource

## 步行速度。
@export_range(0.4, 4.0, 0.05, "suffix:m/s") var walk_speed := 1.85
## 冲刺速度。
@export_range(1.0, 8.0, 0.05, "suffix:m/s") var sprint_speed := 3.4
## 加速到最高速度的时间。
@export_range(0.04, 0.45, 0.005, "suffix:s") var acceleration_time := 0.12
## 从最高速度刹停的时间。
@export_range(0.04, 0.45, 0.005, "suffix:s") var braking_time := 0.105
## 反向加速倍率。
@export_range(0.5, 2.5, 0.05) var reverse_gain := 1.45
## 空中控制比例。
@export_range(0.0, 1.0, 0.01) var air_control := 0.2
## 蹲行速度倍率。
@export_range(0.2, 1.0, 0.01) var crouch_multiplier := 0.62
## 身体转向速度。
@export_range(90, 900, 10, "suffix:°/s") var turn_rate := 480.0

@export_group("台阶与地面")
## 最大上阶高度（默认 0.38）。
@export_range(0.01, 0.6, 0.01, "suffix:m") var stair_max_height := 0.38
## 最小踏面深度（默认 0.08）。
@export_range(0.01, 0.5, 0.01, "suffix:m") var stair_min_depth := 0.08
## 最大下阶吸附距离（默认 0.45）。
@export_range(0.01, 1, 0.01, "suffix:m") var stair_max_snap_down := 0.45
## 下阶吸附速度上限（默认 5.0）。
@export_range(0.1, 12, 0.1, "suffix:m/s") var stair_max_snap_speed := 5.0
## 常规贴地距离（默认 0.25）。
@export_range(0, 0.6, 0.01, "suffix:m") var floor_snap_default := 0.25
## 推物接触宽限（默认 0.08）。
@export_range(0, 0.5, 0.01, "suffix:s") var push_grace_time := 0.08
## 起身过渡时间（默认 0.25）。
@export_range(0.01, 1, 0.01, "suffix:s") var stand_in := 0.25

@export_group("跳跃与步态")
## 起跳初速（默认 4.4）。
@export_range(0.1, 12, 0.1, "suffix:m/s") var jump_velocity := 4.4
## 角色重力加速度（默认 16.5）。
@export_range(1, 40, 0.1, "suffix:m/s²") var gravity := 16.5
## 离地后允许起跳时间（默认 0.12）。
@export_range(0, 0.5, 0.01, "suffix:s") var coyote_time := 0.12
## 落地前预输入窗口（默认 0.12）。
@export_range(0.01, 0.5, 0.01, "suffix:s") var jump_buffer_time := 0.12
## 上升阶段重力倍率（默认 1.0）。
@export_range(0.5, 3.0, 0.05) var jump_rise_gravity_mult := 1.0
## 下落阶段重力倍率，增强落地干脆度而不影响起跳高度（默认 1.45）。
@export_range(0.5, 4.0, 0.05) var jump_fall_gravity_mult := 1.45
## 提前松开跳跃键时的上升重力倍率，默认 1.0 保持点按满跳兼容，可按关卡上调实现短跳。
@export_range(0.5, 4.0, 0.05) var jump_low_gravity_mult := 1.0
## 启用独立的慢走和跑步速度（默认 false）。
@export var two_speed_mode := false
## 双速慢走（默认 1.18）。
@export_range(0.2, 4, 0.01, "suffix:m/s") var two_speed_slow_walk := 1.18
## 双速跑步（默认 3.20）。
@export_range(0.2, 8, 0.01, "suffix:m/s") var two_speed_run := 3.20
## 正步速度倍率（默认 0.60）。
@export_range(0.1, 1, 0.01) var formal_multiplier := 0.60
## 双速模式蹲行倍率（默认 0.72）。
@export_range(0.1, 1, 0.01) var slow_crouch_multiplier := 0.72
## 蹲姿过渡时间（默认 0.22）。
@export_range(0.01, 1, 0.01, "suffix:s") var crouch_blend := 0.22
## 台阶视觉偏移回正速率（默认 18.0）。
@export_range(1, 60, 0.5) var stair_decay := 18.0
## 可站立的坡度上限（默认 50.0）。
@export_range(1, 85, 1, "suffix:°") var max_slope := 50.0
## 检视期间动作预输入窗口（默认 0.14）。
@export_range(0, 0.5, 0.01, "suffix:s") var action_buffer := 0.14

@export_group("姿态与动画")
## 倾斜回正半衰期（默认 0.18）。
@export_range(0.01, 1, 0.01, "suffix:s") var lean_half_life := 0.18
## 前倾角上限（默认 11.0）。
@export_range(0, 40, 0.5, "suffix:°") var max_forward_lean_deg := 11.0
## 后倾角上限（默认 8.0）。
@export_range(0, 40, 0.5, "suffix:°") var max_backward_lean_deg := 8.0
## 侧倾角上限（默认 10.5）。
@export_range(0, 40, 0.5, "suffix:°") var max_bank_roll_deg := 10.5
## 蹲姿髋部下沉（默认 0.24）。
@export_range(0, 0.6, 0.01, "suffix:m") var crouch_hips_drop := 0.24
## 蹲姿脊柱前倾（默认 14.0）。
@export_range(0, 40, 0.5, "suffix:°") var crouch_spine_pitch_deg := 14.0
## 落地弹簧刚度（默认 150.0）。
@export_range(10, 400, 1) var landing_stiffness := 150.0
## 落地弹簧阻尼（默认 18.0）。
@export_range(1, 50, 0.5) var landing_damping := 18.0
## 落地最大下沉（默认 0.14）。
@export_range(0, 0.5, 0.01, "suffix:m") var max_landing_drop := 0.14
## 步行跨步长度（默认 1.62）。
@export_range(0.5, 4, 0.01, "suffix:m") var walk_stride_length := 1.62
## 跑步跨步长度（默认 2.25）。
@export_range(0.5, 5, 0.01, "suffix:m") var run_stride_length := 2.25
## 最短脚步间隔（默认 0.26）。
@export_range(0.05, 1, 0.01, "suffix:s") var min_footstep_interval := 0.26

@export_group("人物碰撞体")
## 站立高度（默认 1.76）。
@export_range(1.5, 2.2, 0.01, "suffix:m") var capsule_height := 1.76
## 身体半径（默认 0.28）。
@export_range(0.15, 0.42, 0.01, "suffix:m") var capsule_radius := 0.28
## 蹲姿高度（默认 1.18）。
@export_range(0.9, 1.45, 0.01, "suffix:m") var crouch_capsule_height := 1.18

@export_group("骑乘与脱离")
## 脱离后跳跃锁定（默认 0.14）。
@export_range(0, 1, 0.01, "suffix:s") var dismount_jump_lock := 0.14
## 重新攀附冷却（默认 0.20）。
@export_range(0, 1, 0.01, "suffix:s") var mount_regrab_cooldown := 0.20
## 脱离载具和投掷的速度上限（默认 24.0）。
@export_range(1, 60, 0.5, "suffix:m/s") var max_prop_launch_speed := 24.0
## 重新上球冷却（默认 0.35）。
@export_range(0, 1, 0.01, "suffix:s") var ride_regrab_cooldown := 0.35
## 脚底离球距离（默认 0.015）。
@export_range(0, 0.2, 0.001, "suffix:m") var ride_foot_clearance := 0.015
## 低速转向响应（默认 10.5）。
@export_range(0.1, 30, 0.1) var ride_steer_rate_low := 10.5
## 高速转向响应（默认 4.0）。
@export_range(0.1, 30, 0.1) var ride_steer_rate_high := 4.0
## 漂移保留比例（默认 0.22）。
@export_range(0, 1, 0.01) var ride_drift_retain := 0.22
## 坡度对滚动的影响（默认 3.2）。
@export_range(0, 15, 0.1) var ride_slope_gravity_feed := 3.2
## 刹车前倾（默认 4.2）。
@export_range(0, 30, 0.1, "suffix:°") var ride_brake_lean_pitch := 4.2
## 平衡弹簧刚度（默认 28.0）。
@export_range(1, 100, 0.5) var ride_balance_stiffness := 28.0
## 平衡阻尼（默认 8.5）。
@export_range(0.5, 50, 0.5) var ride_balance_damping := 8.5
## 骑乘前倾上限（默认 7.5）。
@export_range(0, 35, 0.5, "suffix:°") var ride_lean_max_pitch := 7.5
## 骑乘侧倾上限（默认 9.0）。
@export_range(0, 35, 0.5, "suffix:°") var ride_lean_max_roll := 9.0

@export_group("动作与步态切换")
## 滑铲时长（默认 0.65）。
@export_range(0.1, 2, 0.01, "suffix:s") var slide_duration := 0.65
## 翻滚时长（默认 0.55）。
@export_range(0.1, 2, 0.01, "suffix:s") var roll_duration := 0.55
## 翻越时长（默认 0.62）。
@export_range(0.1, 2, 0.01, "suffix:s") var climb_duration := 0.62
## 上球时长（默认 0.28）。
@export_range(0.05, 2, 0.01, "suffix:s") var mount_duration := 0.28
## 滑铲相对冲刺速度倍率（默认 1.05）。
@export_range(0.1, 3, 0.01) var slide_multiplier := 1.05
## 翻滚相对冲刺速度倍率（默认 0.92）。
@export_range(0.1, 3, 0.01) var roll_multiplier := 0.92
## 行走动画的参考速度（默认 1.05）。
@export_range(0.1, 4, 0.05, "suffix:m/s") var anim_walk_ref := 1.05
## 跑步动画的参考速度，应高于行走参考速度（默认 2.45）。
@export_range(0.2, 8, 0.05, "suffix:m/s") var anim_run_ref := 2.45
## 脱离载具/摆荡/爬梯后的土狼跳宽限时间（默认 0.14）。
@export_range(0.0, 0.35, 0.01, "suffix:s") var dismount_coyote_time := 0.14
## 机关与道具动作预输入窗口（默认 0.14）。
@export_range(0.0, 0.35, 0.01, "suffix:s") var prop_action_buffer_time := 0.14
