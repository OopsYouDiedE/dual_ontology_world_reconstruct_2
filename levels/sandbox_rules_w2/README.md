# levels/sandbox_rules_w2/ · Wave 2 规则单机制与联动试验关

- 放：为遵守 `layout.toml` 单目录 25 文件上限，Wave 2 四条新增规则（B-01 / P-03 / S-05 / S-07）的单机制与跨规则联动白盒测试关统一放在本目录（共 25 个文件，满额封顶）：
  - `balance_rule_testbed.tscn` / `BalanceRuleTestbedLevel.gd` / `build_balance_rule_testbed.gd`：B-01（因果平衡天平与傲慢清算）单机制测试关。
  - `synergy_b01_c01_testbed.tscn` / `SynergyB01C01TestbedLevel.gd` / `build_synergy_b01_c01_testbed.gd`：`B-01 × C-01` 翻窗逃单触发天平清算联动关。
  - `volume_rule_testbed.tscn` / `VolumeRuleTestbedLevel.gd` / `build_volume_rule_testbed.gd`：P-03（异常区取物等体积补位）单机制测试关。
  - `synergy_p03_s02_testbed.tscn` / `SynergyP03S02TestbedLevel.gd` / `build_synergy_p03_s02_testbed.gd`：`P-03 × S-02` 量子补位地球仪锚定联动关。
  - `transit_rule_testbed.tscn` / `TransitRuleTestbedLevel.gd` / `build_transit_rule_testbed.gd`：S-05（旋转门/电梯过渡之地换界）单机制测试关。
  - `synergy_s05_s06_testbed.tscn` / `SynergyS05S06TestbedLevel.gd` / `build_synergy_s05_s06_testbed.gd`：`S-05 × S-06` 绕柱换叶与旋转门夹层联动关。
  - `boundary_rule_testbed.tscn` / `BoundaryRuleTestbedLevel.gd` / `build_boundary_rule_testbed.gd`：S-07（体-边对应死封大厅）单机制测试关。
  - `synergy_s07_s02_testbed.tscn` / `SynergyS07S02TestbedLevel.gd` / `build_synergy_s07_s02_testbed.gd`：`S-07 × S-02` 量子北墙铜闸锚定解封联动关。
- 不放：正式章节关卡（`levels/chapter1/`、`levels/expedition_01/`）。
- 对应自动化测试：`tests/e2e/balance_rule_testbed_test.gd`、`volume_rule_testbed_test.gd`、`transit_rule_testbed_test.gd`、`boundary_rule_testbed_test.gd`。
