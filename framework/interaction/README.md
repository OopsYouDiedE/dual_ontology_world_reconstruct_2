# framework/interaction/

Unified scene interactables (`AcademyInteractable.gd`, `AcademyHotspot.gd`, `AcademyInteractionDirector.gd`, `AcademyInteractionSchema.gd`).

## 表面放置

所有落点使用 [PlacementSurface.gd](PlacementSurface.gd)。每次预览或提交前调用 setup 清空上一次查询。地面提供一个位置，桌面、推车和箱顶提供局部坐标、范围和间距。求解器负责选格、支撑边界、层高、阻挡检查和换格。精细摆放、拖放和快速放置使用同一套检查。

桌面记录每格的顶层物品，车斗记录每列固定的货物。地面箱堆按实际接触的箱底向下探测支撑，同尺寸可叠，小箱可放在大箱上。三者都通过 above 判断下一层，默认最多五层。地面箱盖还需在 GameFeel.carry.crate_reach_height 范围内，落下后保留刚体物理。可承载物品需要平整的顶面，背包数据使用 supports_stack 和以米计的 prop_height。取货从顶层开始。散落时先解除登记，再交给物理系统。

[SurfaceImpact.gd](SurfaceImpact.gd) 检查碰撞法线方向上的速度损失和冲击动量。两项阈值在 GameFeel.tres 的 carry 资源中。非刚体道具散落时使用临时碰撞体，静止后恢复原节点的拾取交互。
