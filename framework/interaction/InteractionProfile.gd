extends Resource
## 进入焦点的半角。
@export_range(10, 50, 1, "suffix:°") var aim_half_angle := 25.0
## 保留焦点的额外角度。
@export_range(0, 16, 1, "suffix:°") var retain_extra := 7.0
## 离开瞄准锥后的保留时间。
@export_range(0.0, 0.4, 0.01, "suffix:s") var release_time := 0.15
## 同一目标重复操作冷却。
@export_range(0.0, 0.6, 0.01, "suffix:s") var cooldown := 0.22
## 切换目标后的防误触时间。
@export_range(0.0, 0.4, 0.01, "suffix:s") var settle_time := 0.13

@export_group("交互距离与取舍")
## 显示潜在目标距离（默认 9.5）。
@export_range(0.1, 30, 0.05, "suffix:m") var dist_potential := 9.5
## 可激活距离（默认 4.6）。
@export_range(0.1, 20, 0.05, "suffix:m") var dist_activatable := 4.6
## 可选中距离（默认 2.85）。
@export_range(0.1, 15, 0.05, "suffix:m") var dist_selected := 2.85
## 目标最大高差（默认 2.35）。
@export_range(0.1, 10, 0.05, "suffix:m") var max_vertical_delta := 2.35
## 队友最大高差（默认 5.0）。
@export_range(0.1, 20, 0.05, "suffix:m") var teammate_max_vertical_delta := 5.0
## 强制目标最大高差（默认 12.0）。
@export_range(0.1, 30, 0.05, "suffix:m") var force_max_vertical_delta := 12.0
## 保持当前焦点的评分加成（默认 6.0）。
@export_range(0, 30, 0.1) var focus_sticky_bonus := 6.0

@export_group("界面反馈")
## 聚焦提示时长（默认 0.12）。
@export_range(0.01, 1, 0.01, "suffix:s") var focus_pulse_s := 0.12
## 操作确认时长（默认 0.16）。
@export_range(0.01, 1, 0.01, "suffix:s") var confirm_pulse_s := 0.16
## 操作受阻时长（默认 0.14）。
@export_range(0.01, 1, 0.01, "suffix:s") var blocked_pulse_s := 0.14
