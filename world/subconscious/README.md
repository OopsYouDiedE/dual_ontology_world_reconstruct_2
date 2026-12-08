# world/subconscious/ · 错位排异构件（U-02）

- 放：常驻规则 U-02（Meta-Subconscious · 错位即污秽排异律）的场景修饰器节点，均为 `@tool` 且支持 `RuleGizmo` 与 `rule_warnings()`：
  - `FunctionalZone3D`：功能区语义体积（`entry` / `dining` / `kitchen` / `study` / `bedroom` / `sanctuary`）、禁忌标签列表与 15 秒排异宽限窗。
  - `TaggedProp3D`：带语义标签与功能属性（如 `cut_seal`）的可搬运/可包裹跨界旧物。
  - `ContainmentWrap3D`：油布或封闭皮包，拾取后支持一键包裹/拆开手持跨界旧物以隔绝排异。
  - `RejectionIndicator3D`：`fact_reader` 节点，读取 `zone_grace_<zone>` 与 `zone_tainted_<zone>`，驱动进度灯、警报灯与环境灯光泛绿。
- 不放：每帧判定错位与倒计时的规则系统本身（`gameplay/subconscious/ContaminationRule.gd`）；关卡具体布景（`levels/`）。
- 本目录只引用 `framework/` 与 `world/`，不引用 `gameplay/`。
