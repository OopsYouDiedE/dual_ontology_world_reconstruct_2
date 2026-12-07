# gameplay/rulebook/ · 规则书

- 放：`AcademyRuleBook.gd`：1900 阈限世界规则体系（`docs/design/1900-rule-horror-design-bible.md`）的 Typed Rule DSL 全集（34 条纯非怪物核心规则 + 4 条原生故障进程 = 38 条），以及开局双面冲突《夜间住客须知》和第一章 9 条初期核心规则索引，由 `framework/rules/` 编译与裁决。
- 落地档位：第一档 21 条解谜骨架先落地（`ROLLOUT_TIER1`，P-03 只做“等体积补位”后半）；其余 17 条放第二档暂缓（`ROLLOUT_TIER2`，仍编译、可查询，只是不排进关卡）。用 `rollout_tier(id)` / `by_rollout(tier)` 查询。
- 不放：规则引擎本身（`framework/rules/`）。测试：`tests/framework/rule_ast_test.gd`。
