# levels/sandbox_rules/ · Wave 1 规则单机制与联动试验关

- 放：为遵守 `layout.toml` 单目录 25 文件上限，Wave 1 四条新增规则（C-01 / U-02 / T-01 / I-03）的单机制与跨规则联动白盒测试关统一放在本目录（共 25 个文件，满额封顶）：
  - `checkout_rule_testbed.tscn` / `CheckoutRuleTestbedLevel.gd` / `build_checkout_rule_testbed.gd`：C-01（未闭环退房事务软锁）单机制测试关。
  - `synergy_c01_s02_testbed.tscn` / `SynergyC01S02TestbedLevel.gd` / `build_synergy_c01_s02_testbed.gd`：`C-01 × S-02` 失火大堂量子退房联动关。
  - `contamination_rule_testbed.tscn` / `ContaminationRuleTestbedLevel.gd` / `build_contamination_rule_testbed.gd`：U-02（错位即污秽排异律）单机制测试关。
  - `synergy_u02_s06_testbed.tscn` / `SynergyU02S06TestbedLevel.gd` / `build_synergy_u02_s06_testbed.gd`：`U-02 × S-06` 半自旋厅跨叶走私联动关。
  - `pendulum_rule_testbed.tscn` / `PendulumRuleTestbedLevel.gd` / `build_pendulum_rule_testbed.gd`：T-01（12.24 米傅科摆偏心共振与双跳发车窗）单机制测试关。
  - `synergy_t01_s06_testbed.tscn` / `SynergyT01S06TestbedLevel.gd` / `build_synergy_t01_s06_testbed.gd`：`T-01 × S-06` 错位废翼绕柱回程联动关。
  - `media_rule_testbed.tscn` / `MediaRuleTestbedLevel.gd` / `build_media_rule_testbed.gd`：I-03（旧图折痕铅笔批注与蜡筒倒转）单机制测试关。
  - `synergy_i03_s02_testbed.tscn` / `SynergyI03S02TestbedLevel.gd` / `build_synergy_i03_s02_testbed.gd`：`I-03 × S-02` 折痕破幻锚定北门联动关。
- 不放：正式章节关卡（`levels/chapter1/`、`levels/expedition_01/`）。
- 对应自动化测试：`tests/e2e/checkout_rule_testbed_test.gd`、`contamination_rule_testbed_test.gd`、`pendulum_rule_testbed_test.gd`、`media_rule_testbed_test.gd`。
