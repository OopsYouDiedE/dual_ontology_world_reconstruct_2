@tool
extends RefCounted
## Standard resolution profiles and work-mode presets for Godot 4.7.2 Editor.
## - wide_2k:      2560x1440 @ 100% (effective width >= 2200) -> Dual right columns
## - compact_1080: 1920x1080 @ 100% OR 2560x1440 @ 125% (2048x1152 eff) / 150% (1707x960 eff) -> Single right column

const WIDE_THRESHOLD_LOGICAL_W := 2200.0

const PROFILES := {
	"wide_2k": {
		"label": "2K (2560×1440 100%)",
		"modes": {
			"normal": {
				"label": "常规编辑",
				"left_w": 280.0,
				"right_ratio": 0.34, # ~870px total (inner ~435 tools + outer ~435 Inspector)
				"inspector_w": 435.0,
				"debugger_open": false,
			},
			"prefab": {
				"label": "预制体摆盘",
				"left_w": 240.0,
				"right_ratio": 0.36, # ~920px total (inner ~500 asset grid + puzzle, outer ~420 Inspector)
				"inspector_w": 420.0,
				"debugger_open": false,
			},
			"debug": {
				"label": "调试半屏",
				"left_w": 260.0,
				"right_ratio": 0.50, # 1280px right half-screen
				"debugger_open": true,
			},
			"story": {
				"label": "剧情/关卡检查",
				"left_w": 260.0,
				"right_ratio": 0.34,
				"inspector_w": 420.0,
				"debugger_open": false,
			},
		},
	},
	"compact_1080": {
		"label": "1080p / 2K缩放",
		"modes": {
			"normal": {
				"label": "常规编辑",
				"left_w": 264.0,
				"right_ratio": 0.19, # ~360px single right column
				"debugger_open": false,
			},
			"prefab": {
				"label": "预制体摆盘",
				"left_w": 220.0,
				"right_ratio": 0.22, # ~420px
				"debugger_open": false,
			},
			"debug": {
				"label": "调试半屏",
				"left_w": 0.0,
				"right_ratio": 0.50, # 50% right half-screen
				"debugger_open": true,
			},
			"story": {
				"label": "剧情/关卡检查",
				"left_w": 240.0,
				"right_ratio": 0.19,
				"debugger_open": false,
			},
		},
	},
}


static func detect_profile_key(base_size: Vector2, editor_scale: float) -> String:
	var eff_w := base_size.x / maxf(editor_scale, 0.5)
	return "wide_2k" if eff_w >= WIDE_THRESHOLD_LOGICAL_W else "compact_1080"


static func get_mode_spec(profile_key: String, mode_key: String) -> Dictionary:
	var prof: Dictionary = PROFILES.get(profile_key, PROFILES["compact_1080"])
	var modes: Dictionary = prof.get("modes", {})
	return modes.get(mode_key, modes["normal"])
