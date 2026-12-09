# 三规则并发高潮试炼关（Pack B）

本目录包含 3 个可在 Godot 编辑器中直接打开与修改的三规则同时生效高潮试炼关（严格遵守单房并发 3 条 `WorldRuleSystem` 规则上限，且经 `ActiveRulesProbe3D` 与 `WorldRuleHost.audit()` 零告警验证）：

| 关卡场景 | 并发三规则 | 核心联动机制 |
|---|---|---|
| `gauntlet_corridor_m01_c02_b01.tscn` | `M-01 × C-02 × B-01` | 希尔伯特紫雾长廊：顺移门牌挤出 1 号密室并补通 C-02 连续墙裙缺口，但推破 B-01 铜天平红线封锁主出口；吉位起手连步扶墙入紫雾取禁区钥匙，退回走廊逆移门牌归位核销 `debt_m01` 解除清算通关。 |
| `gauntlet_observatory_t03_m02_d02.tscn` | `T-03 × M-02 × D-02` | 星象暗房巡检廊：校准黄铜浑天仪（T-03）浮现地下石阶；巡检进程直线逼近时展开折叠屏风（D-02）拐角卡死 10s；趁卡角窗口拍摄母版门并冲入地下室尽头靶墙二次曝光（M-02）造出 15s 门洞脱身通关。 |
| `gauntlet_cryo_i02_p07_d04.tscn` | `I-02 × P-07 × D-04` | 电报过冷封锁室：拾取碎铜币在 `-12℃` 过冷室内抛撒诱使计数守护进程（D-04）停摆；退至门外远程投石成核引爆瞬冻（P-07），将守护进程冻成冰雕并在毒池上冻出冰桥；过冰桥到电报台逐音节照抄原始电码（I-02，附总机空点急停测试台）开启水闸主门通关。 |

## 重新生成场景

```bash
export PATH="$HOME/.local/bin:$HOME/.dotnet:$PATH"
godot --headless --path . -s res://levels/sandbox_multi_rules_b/build_gauntlet_corridor_m01_c02_b01.gd
godot --headless --path . -s res://levels/sandbox_multi_rules_b/build_gauntlet_observatory_t03_m02_d02.gd
godot --headless --path . -s res://levels/sandbox_multi_rules_b/build_gauntlet_cryo_i02_p07_d04.gd
```

## 端到端回归测试

```bash
godot --headless --path . -s res://tests/e2e_rules/multi_rule_pack_b_test.gd
```
