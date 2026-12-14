extends Resource
## 过肩水平偏移。
@export_range(0.1, 0.6, 0.01, "suffix:m") var shoulder := 0.32
## 镜头臂长。
@export_range(0.5, 3.0, 0.05, "suffix:m") var arm := 1.35
## 狭窄处肩偏移。
@export_range(0.0, 0.4, 0.01, "suffix:m") var tight_shoulder := 0.26
## 狭窄处臂长。
@export_range(0.4, 1.5, 0.01, "suffix:m") var tight_arm := 1.05
## 障碍消失后的回弹速率。
@export_range(1.0, 12.0, 0.1) var recovery := 5.5
## 鼠标增益，含检视旋转。
@export_range(0.2, 2.0, 0.05) var mouse_gain := 1.0
## 手柄右摇杆最大转速。
@export_range(45, 260, 5, "suffix:°/s") var stick_speed := 145.0

@export_group("过肩与避障")
## 过肩支点高度（默认 1.54）。
@export_range(0.5, 2.5, 0.01, "suffix:m") var pivot_height := 1.54
## 过肩垂直视场角（默认 66.0）。
@export_range(35, 110, 1, "suffix:°") var ots_fov := 66.0
## 冲刺视场增量（默认 3.5）。
@export_range(0, 20, 0.1, "suffix:°") var sprint_fov_boost := 3.5
## 切入窄道镜头的净空（默认 1.8）。
@export_range(0.5, 4, 0.05, "suffix:m") var tight_clearance := 1.8
## 镜头碰撞探球半径（默认 0.24）。
@export_range(0.05, 0.5, 0.01, "suffix:m") var arm_probe_radius := 0.24
## 避障余量（默认 0.14）。
@export_range(0.01, 0.5, 0.01, "suffix:m") var arm_margin := 0.14
## 最小安全臂长（默认 0.38）。
@export_range(0.1, 0.8, 0.01, "suffix:m") var arm_min_safe := 0.38
## 臂长回弹限速（默认 1.45）。
@export_range(0.1, 8, 0.05, "suffix:m/s") var arm_recover_max_speed := 1.45
## 横向回弹限速（默认 2.4）。
@export_range(0.1, 8, 0.05, "suffix:m/s") var side_recover_speed := 2.4
## 直线回弹限速（默认 1.8）。
@export_range(0.1, 8, 0.05, "suffix:m/s") var direct_recover_speed := 1.8
## 遇障收缩速率（默认 22.0）。
@export_range(1, 60, 0.5) var lambda_in := 22.0
## 人物开始淡出的距离（默认 0.52）。
@export_range(0.1, 1, 0.01, "suffix:m") var dither_start := 0.52
## 人物完全淡出的距离（默认 0.28）。
@export_range(0.01, 1, 0.01, "suffix:m") var dither_end := 0.28
## 人物最低不透明度（默认 0.22）。
@export_range(0, 1, 0.01) var dither_min_alpha := 0.22
## 进入隐藏的距离（默认 0.30）。
@export_range(0.01, 1, 0.01, "suffix:m") var near_hide_enter := 0.30
## 恢复显示的距离，应大于进入距离（默认 0.36）。
@export_range(0.01, 1, 0.01, "suffix:m") var near_hide_exit := 0.36
## 换肩时间（默认 0.25）。
@export_range(0.01, 1, 0.01, "suffix:s") var shoulder_swap_time := 0.25
## 过肩俯仰下限（默认 -65.0）。
@export_range(-89, 0, 1, "suffix:°") var ots_pitch_min := -65.0
## 过肩俯仰上限（默认 55.0）。
@export_range(0, 89, 1, "suffix:°") var ots_pitch_max := 55.0

@export_group("第一人称与检视")
## 眼睛高度（默认 1.62）。
@export_range(0.5, 2.5, 0.01, "suffix:m") var eye_height := 1.62
## 第一人称视场角（默认 68.0）。
@export_range(35, 110, 1, "suffix:°") var fp_fov := 68.0
## 进入桌面时间（默认 0.26）。
@export_range(0.01, 1, 0.01, "suffix:s") var focus_in := 0.26
## 退出桌面时间（默认 0.22）。
@export_range(0.01, 1, 0.01, "suffix:s") var focus_out := 0.22
## 检视切换时间（默认 0.20）。
@export_range(0.01, 1, 0.01, "suffix:s") var examine_blend := 0.20
## 桌面视场角（默认 50.0）。
@export_range(25, 90, 1, "suffix:°") var table_fov := 50.0
## 物品检视视场角（默认 52.0）。
@export_range(25, 90, 1, "suffix:°") var examine_fov := 52.0
## 桌面水平视差范围（默认 26.0）。
@export_range(0, 60, 1, "suffix:°") var parallax_yaw := 26.0
## 桌面垂直视差范围（默认 16.0）。
@export_range(0, 60, 1, "suffix:°") var parallax_pitch := 16.0
## 举灯阅读前移（默认 0.6）。
@export_range(0, 1, 0.01, "suffix:m") var lantern_read_push := 0.6
## 举灯阅读视场角（默认 42.0）。
@export_range(25, 90, 1, "suffix:°") var lantern_read_fov := 42.0

@export_group("视角输入与步态起伏")
## 开启鼠标视角平滑（默认 false）。
@export var use_look_smoothing := false
## 右摇杆死区（默认 0.18）。
@export_range(0, 0.9, 0.01) var stick_deadzone := 0.18
## 静立呼吸振幅（默认 0.004）。
@export_range(0, 0.05, 0.001, "suffix:m") var idle_bob := 0.004
## 步行起伏振幅（默认 0.006）。
@export_range(0, 0.05, 0.001, "suffix:m") var walk_bob := 0.006
## 冲刺起伏振幅（默认 0.011）。
@export_range(0, 0.05, 0.001, "suffix:m") var run_bob := 0.011
## 鼠标每像素旋转弧度，另乘鼠标增益（默认 0.0022）。
@export_range(0.0001, 0.01, 0.0001) var look_sensitivity := 0.0022
## 第一人称俯仰上限（默认 1.48）。
@export_range(0.1, 1.56, 0.01, "suffix:rad") var first_pitch_limit := 1.48
## 窄道自动转向前的鼠标空闲时间（默认 0.8）。
@export_range(0, 5, 0.05, "suffix:s") var auto_turn_delay := 0.8
