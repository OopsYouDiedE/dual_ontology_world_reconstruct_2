# levels/whitebox/ · 正式白模关卡

- 放：按编号组织的可玩正式白模关卡（主场景统一命名为 `<编号>.tscn`，脚本均 `extends AcademyLevelBase`）：
  - `1-1/` · **卧房与悬空廊**：主场景 `1-1.tscn`，关卡类 `WakeLightAnchorTestbedLevel.gd`，生成器 `build_wake_light_anchor_testbed.gd`，配套 `WakeJuiceAudioController.gd`、`WakeNarratorController.gd`、`builders/`（`AbyssVistaBuilder.gd`、`BedroomPropsBuilder.gd`、`BedroomVentBuilder.gd`、`CorridorQuantumBuilder.gd`）与 `audio/`（25 条自适应环境/音效 + `vo/` 旁白）。包含入睡醒来光锚揭示、通风管逃逸、背封与三拍反相悬空蓝绿杂物廊。
  - `1-2/` · **中心测绘厅**：主场景 `1-2.tscn`，关卡类 `RoomPuzzleHubLevel.gd`，生成器 `build_room_puzzle_hub_testbed.gd`。9×9 中心枢纽多联骨牌拼房白模，基于 `RogueRoomGenerator` 与 `ProceduralRoomBuilder3D` 构建 6 类复合房间，在中心测绘厅内切入拼盘移动模式以防软锁。
  - `1-3/` · **断电配给室**：主场景 `1-3.tscn`，关卡类 `CommissaryBlackoutLevel.gd`，生成器 `build_commissary_blackout_testbed.gd`。四区断电配给室与庇护所闭锁白模，验证暗区曝光可读性、开阔开关台与搜刮撤离动线。
- 不放：单机制验证沙盒（`levels/sandbox/`）、多关卡共用结构件（`levels/_shared/`）、自动化测试（`tests/`）。
- 验证：`tests/wake_light_anchor_v2_test.gd`、`tests/room_puzzle_rogue_v2_test.gd`、`tests/architecture/validate_level_pipeline.gd`、`tools/playtest/record_level1_playthrough.gd`。
