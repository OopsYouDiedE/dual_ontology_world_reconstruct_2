# levels/sandbox/ · 试验关卡

- 放：单机制与常驻规则专项试验关卡（每关独立子目录）及共用拼装工具 `ObservationBuildKit.gd`：
  - `test_observation/`：观测锚定试验屋 `test_observation.tscn`（`ObservationTestbedLevel.gd`、`build_observation_testbed.gd`），隔离验证台灯、工作灯、镜面折射、硬币与木楔的观测固定机制（见 `docs/design/observation-hold.md`）。
  - `test_quantum_rule/`：S-02 量子态常驻规则试验屋 `test_quantum_rule.tscn`（`QuantumRuleTestbedLevel.gd`、`build_quantum_rule_testbed.gd`），验证一次性锁定、循环态与三类锚点由 `quantum` 标签自动唤醒（见 `docs/design/world-rules-quantum-spin.md`）。
  - `test_spin_rule/`：S-06 绕柱换叶常驻规则试验屋 `test_spin_rule.tscn`（`SpinRuleTestbedLevel.gd`、`build_spin_rule_testbed.gd`），验证 ½ 旋、⅓ 旋、双柱绕行与角亏接缝由 `branch_cut` / `portal_seam` 标签自动唤醒（见 `docs/design/world-rules-quantum-spin.md`）。
  - `test_controller_showcase/`：角色控制与 IK 展示厅 `test_controller_showcase.tscn`（`ControllerShowcaseTestbedLevel.gd`、`build_controller_showcase_testbed.gd`），用于检视移动、足部 IK 与交互构件。
  - `test_global_tar_cycle/`：黑焦油循环六大地形专项测试关 `TestGlobalTarCycleLevel.gd`，涵盖中央不动点庇护所（`TarExclusionVolume`）及长廊熄灯、斜坡三档高台、下沉坑、门框镂空栈道、挑空叠楼与非欧框。
- 不放：正式白模关卡（已归入 `levels/whitebox/1-1`、`1-2`、`1-3`）。
- 测试与截图：`tests/e2e/observation_testbed_test.gd`、`quantum_rule_testbed_test.gd`、`spin_rule_testbed_test.gd`；`tools/capture/capture_observation_hold.gd`、`capture_world_rules.gd`、`capture_tar_cycle_testbed.gd`。
