class_name TarCycleConfig
extends Resource

## 全局 20 分钟循环 + 末段 5 分钟黑焦油上涨配置（纯白模默认通用）

@export_group("Cycle Timing")
@export var total_cycle_sec: float = 1200.0        ## 总循环时长：20 分钟
@export var endgame_window_sec: float = 300.0      ## 变化仅发生在最后 5 分钟 (15:00 - 20:00)
@export_range(0.0, 1.0) var mode_b_probability: float = 0.30 ## 触发《雨世界》式脚踝死寂变体的概率

@export_group("Endgame Phase Ratios (Last 5 Min)")
@export var seep_start_ratio: float = 0.0          ## 15:00 (0%) 电力正常，墙根/地缝开始无声渗黑
@export var flicker_start_ratio: float = 0.40      ## 17:00 (40%) 电力不稳，顶灯与电器开始闪烁
@export var retreat_start_ratio: float = 0.60      ## 18:00 (60%) 灯光从远端向庇护所依次熄灭退缩
@export var ankle_reach_ratio: float = 0.70        ## 18:30 (70%) 涨至脚踝 (0.20m)
@export var mode_b_droplet_ratio: float = 0.8667   ## 19:20 (86.7%) 停滞末 10 秒：粗大黑焦油滴打破死寂
@export var mode_b_surge_ratio: float = 0.90       ## 19:30 (90%) 最后 30 秒泄洪式暴涨

@export_group("Tar Heights (Meters)")
@export var ankle_height_m: float = 0.20
@export var submerge_height_m: float = 2.15
@export var max_move_drag_multiplier: float = 0.45

enum TarMode {
	MODE_A_CONTINUOUS = 0, ## 常规：过脚踝后持续指数加速淹没 (18:30 -> 20:00)
	MODE_B_FALSE_CALM = 1, ## 变体：脚踝停滞 60s (18:30 -> 19:30) + 30s 骤淹 (19:30 -> 20:00)
}

func get_endgame_progress(elapsed_sec: float) -> float:
	var endgame_start := total_cycle_sec - endgame_window_sec
	if elapsed_sec <= endgame_start:
		return 0.0
	return clampf((elapsed_sec - endgame_start) / endgame_window_sec, 0.0, 1.0)

func evaluate_tar_height(p: float, mode: TarMode) -> float:
	if p <= 0.0:
		return -0.08
	if p < retreat_start_ratio:
		var t := p / retreat_start_ratio
		return lerpf(-0.08, 0.03, t * t)
	if p < ankle_reach_ratio:
		var t := (p - retreat_start_ratio) / (ankle_reach_ratio - retreat_start_ratio)
		return lerpf(0.03, ankle_height_m, smoothstep(0.0, 1.0, t))

	if mode == TarMode.MODE_A_CONTINUOUS:
		var t := (p - ankle_reach_ratio) / (1.0 - ankle_reach_ratio)
		return lerpf(ankle_height_m, submerge_height_m, pow(t, 2.2))
	else:
		if p < mode_b_surge_ratio:
			return ankle_height_m
		var t := (p - mode_b_surge_ratio) / (1.0 - mode_b_surge_ratio)
		return lerpf(ankle_height_m, submerge_height_m, pow(t, 1.85))
