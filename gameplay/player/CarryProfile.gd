extends Resource
## 轻物移动倍率。
@export_range(0.4, 1.0, 0.01) var light_speed := 0.99
## 重物移动倍率。
@export_range(0.3, 1.0, 0.01) var heavy_speed := 0.88
## 达到重物倍率的质量。
@export_range(4.0, 40.0, 0.5, "suffix:kg") var heavy_mass := 18.0
## 蓄满时间，须大于轻投阈值。
@export_range(0.25, 2.0, 0.01, "suffix:s") var full_charge := 0.82
## 搬运时镜头后移。
@export_range(0.0, 0.6, 0.01, "suffix:m") var camera_pullback := 0.19

@export_group("肩扛折叠梯")
## 右肩关节到下侧梯梁的偏移，单位为米。
@export var ladder_shoulder := Vector3(0.075, 0.084, 0.0)
## 扛梯时前端略微抬高。
@export_range(-12, 18, 1, "suffix:°") var ladder_pitch := 5.0

@export_group("拾取与投掷")
## 物品移入手中时间（默认 0.22）。
@export_range(0.01, 1, 0.01, "suffix:s") var hand_over := 0.22
## 手部探墙距离（默认 0.35）。
@export_range(0.01, 1, 0.01, "suffix:m") var hand_probe := 0.35
## 靠墙收手距离（默认 0.18）。
@export_range(0, 0.5, 0.01, "suffix:m") var hand_retract := 0.18
## 双手拾取防误投时间（默认 0.18）。
@export_range(0, 0.6, 0.01, "suffix:s") var two_hand_pickup_grace := 0.18
## 取消投掷后防误转视角时间（默认 0.22）。
@export_range(0, 0.6, 0.01, "suffix:s") var rmb_throw_cancel_grace := 0.22
## 轻投转蓄力的按住时间（默认 0.24）。
@export_range(0.01, 0.6, 0.01, "suffix:s") var throw_quick_threshold := 0.24
## 轻投初速（默认 5.4）。
@export_range(0.1, 20, 0.1, "suffix:m/s") var throw_quick_speed := 5.4
## 蓄力初速下限（默认 6.0）。
@export_range(0.1, 20, 0.1, "suffix:m/s") var throw_min_charge_speed := 6.0
## 满蓄力初速（默认 12.2）。
@export_range(0.1, 40, 0.1, "suffix:m/s") var throw_max_charge_speed := 12.2
## 默认投掷上扬斜率（默认 0.24）。
@export_range(0, 1, 0.01) var throw_up_bias := 0.24
## 出手距离（默认 0.68）。
@export_range(0.1, 1.5, 0.01, "suffix:m") var throw_release_dist := 0.68
## 瞄准时视场角增量（默认 -2.5）。
@export_range(-20, 10, 0.1, "suffix:°") var throw_aim_fov_delta := -2.5
## 查看怀表时长（默认 1.2）。
@export_range(0.1, 5, 0.05, "suffix:s") var watch_duration := 1.2

@export_group("推车")
## 空车直推速度，满载时按负重比例降速。
@export_range(1, 10, 0.1, "suffix:m/s") var cart_push_speed := 6.0
@export_range(0.3, 1, 0.01) var cart_loaded_ratio := 0.82
@export_range(1, 2, 0.01) var cart_sprint_mult := 1.55
## 碰散时向两侧越过低护栏的初速。
@export_range(0, 6, 0.1, "suffix:m/s") var cart_spill_side := 3.2
@export_range(0, 4, 0.1, "suffix:m/s") var cart_spill_lift := 2.2

@export_group("表面堆放")
## 从脚底到可放置箱盖的最大高度。
@export_range(1.1, 2.5, 0.05, "suffix:m") var crate_reach_height := 1.7
## 碰撞法线方向的最低冲击速度。与动量阈值同时满足才散落。
@export_range(0.1, 20, 0.1, "suffix:m/s") var spill_speed := 3.5
## 触发散落的最低冲击动量。
@export_range(1, 500, 1, "suffix:kg·m/s") var spill_momentum := 24.0
