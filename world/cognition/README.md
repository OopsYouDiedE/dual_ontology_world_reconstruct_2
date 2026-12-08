# world/cognition/ · 不可靠媒介与认知污染构件（I-03）

- 放：常驻规则 I-03（L5 · 信息认知 · 旧图折痕铅笔批注与蜡筒倒转）的场景修饰器节点，均为 `@tool` 且支持 `RuleGizmo` 与 `rule_warnings()`：
  - `AnnotatedMapBoard3D`：3D 挂图/桌案旧图，印刷墨线指示误导路线，靠近透光检视（`inspect_map:<id>`）后显现物理折痕与铅笔真批注，写入 `map_truth_revealed_<id>`。
  - `WaxCylinderPlayer3D`：3D 实体留声机与蜡筒，支持 1–3 遍递进真线索与第 4+ 遍唱针刻穿污染（`wax_polluted_<id>`），并内置湿绒布净化唱针（`clean_wax:<id>`）防软锁。
  - `MisleadingSign3D`：`fact_reader` 路标/铭牌节点，污染表达式为真且玩家背对（`swap_unseen`）时静默翻转文字与箭头指向假路，净化后复原。
- 不放：维护重播计数与污染等级的规则系统本身（`gameplay/cognition/UnreliableMediaRule.gd`）；关卡具体布景（`levels/`）。
- 本目录只引用 `framework/` 与 `world/`，不引用 `gameplay/`。
