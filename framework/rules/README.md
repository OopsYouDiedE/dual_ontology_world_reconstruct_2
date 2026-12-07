# framework/rules/ · 规则引擎与常驻规则宿主

- 放：Typed Rule DSL 词表 `RuleVocabulary.gd`、编译器 `RuleDslCompiler.gd`、AST（`RuleAstRule.gd`、`RuleAstPredicate.gd`）、裁决 `RuleAstEngine.gd`、环境事实 `EnvFacts.gd`。
- 放：常驻世界规则的宿主层——`WorldRuleSystem.gd`（规则系统基类：`RULE_ID / TAGS`、`step / facts / capture / restore / save_state / audit`）、`WorldRuleHost.gd`（关卡基类自动装上的宿主：按语义标签唤醒已注册的规则，没有标签节点的规则保持休眠；片区或事实开关暂存在树外的形态也会被扫描；共享事实表、存档、挂起、F2 绘制）、`FactExpression.gd`（事实表达式求值与未知事实检查）、`ActiveRulesProbe3D.gd`（房间“生效规则”角标节点，超过上限即警告）、`RuleGizmo.gd`（规则绘制：编辑器常显，游戏里 F2 才显示）。
- 注册：`project.godot` 的 `academy/world_rules/systems` 列出规则脚本（目前 `gameplay/observation/QuantumRule.gd`、`gameplay/topology/SpinRule.gd`）；本目录不引用 world / gameplay / levels。
- 不放：规则文本（`gameplay/rulebook/`）；具体规则系统与场景节点（`gameplay/`、`world/`）。
- 测试：`tests/framework/rule_ast_test.gd`、`tests/framework/world_rule_host_test.gd`。设计见 `docs/design/world-rules-quantum-spin.md`。
