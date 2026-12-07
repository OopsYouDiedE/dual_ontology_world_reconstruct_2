# levels/sandbox/ · 试验关卡

- 放：规则 / 环境试验屋 `rule_env_testbed.tscn`、其关卡类 `RuleEnvTestbedLevel.gd` 与生成脚本 `build_rule_env_testbed.gd`；书桌标定间 `desk_calibration.tscn`、`DeskCalibrationLevel.gd`、`build_desk_calibration.gd`（见 `docs/design/desk-calibration-level.md`）；观测锚定试验屋 `observation_testbed.tscn`（`ObservationTestbedLevel.gd`、`build_observation_testbed.gd`）与 302 开局剧情白模 `room302_opening.tscn`（`Room302OpeningLevel.gd`、开头平面动画 `Room302OpeningFilm.gd`、`build_room302_opening.gd`），两者共用生成工具 `ObservationBuildKit.gd`（见 `docs/design/observation-hold.md`）。
- 不放：正式关卡。测试：`tests/e2e/rule_env_testbed_test.gd`、`desk_calibration_test.gd`、`observation_testbed_test.gd`、`room302_opening_test.gd`，截图：`tools/capture/capture_rule_env_testbed.gd`、`capture_desk_calibration.gd`、`capture_observation_hold.gd`。
