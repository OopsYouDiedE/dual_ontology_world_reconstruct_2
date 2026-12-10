# gameplay/tar_cycle/ · 全局黑焦油循环规则

- 放：全局默认覆盖的「20 分钟循环 + 末段 5 分钟熄灯与黑焦油上涨」常驻规则运行时——`GlobalTarCycleRule.gd`（继承 `WorldRuleSystem`，支持 `WorldRuleHost` 按标签唤醒或直接挂载运行）、`TarCycleConfig.gd`（循环时长与焦油上涨曲线 `Resource` 配置）、`TarExclusionVolume.gd`（自动加入 `tar_exclusion` 组的庇护所/不动点黑焦油硬截断豁免体积）、`SilverHalideReflection3D.gd`（超时或死亡后原地固化的银盐倒影与遗落道具标识）。
- 放：`shaders/`（`tar_liquid_plane.gdshader`、`whitebox_tar_surface.gdshader`、`silver_halide_reflection.gdshader`）。
- 不放：具体关卡场景与白模地形（放 `levels/sandbox/test_global_tar_cycle/` 或 `levels/whitebox/`）。
- 验证：`levels/sandbox/test_global_tar_cycle/TestGlobalTarCycleLevel.gd`、`tools/capture/capture_tar_cycle_testbed.gd`。
