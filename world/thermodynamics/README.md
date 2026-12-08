# world/thermodynamics/ · 等体积补位与气蚀空腔构件（P-03）

- 放：常驻规则 P-03（L1 · 物理热力学后半段 · 异常区取物等体积补位）的场景修饰器节点，均为 `@tool` 且支持 `RuleGizmo` 与 `rule_warnings()`：
  - `VolumeSlot3D`：黄铜体积底座槽位，自带 3 枚实体铜刻度柱实时显示 `cur / req` 离散体积（1/2/3 档组合补位），支持 0.8s 先垫后取与 6.0s 气蚀宽限窗、超载红灯但不坍缩。
  - `VolumeProp3D`：可直接拖放到关卡的 1/2/3 档离散体积物体（`small=1 / medium=2 / large=3`），支持一键拾取与放回槽位。
  - `VolumeAnomalyZone3D`：等体积异常区边界，槽位坍缩时驱动区内灯光熄灭/泛红。
- 不放：驱动气蚀宽限窗与子集和体检的规则系统本身（`gameplay/thermodynamics/VolumeConservationRule.gd`）；关卡具体布景（`levels/`）。
- 本目录只引用 `framework/` 与 `world/`，不引用 `gameplay/`。
