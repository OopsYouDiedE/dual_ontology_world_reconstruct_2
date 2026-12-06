# framework/level/streaming/ · 关卡流送（UE5 Level Streaming 对应物）

把一张大关卡拆成若干 **分区（StreamingZone）**，放在同一个世界里**互不相交**，
由 **StreamingWorld** 按玩家位置只开当前区与可见邻区。门、楼梯、栈桥是真实几何，
玩家过门不会被传送；唯一会挪动玩家的是封闭的 **换位舱（StreamingBooth）**，用于非欧空间。

| UE5 概念 | 本目录 | 说明 |
|---|---|---|
| Persistent Level | `StreamingWorld.gd` | 常驻管理器：每物理帧找出脚下分区，开关邻区 |
| Streaming Sublevel / Level Instance | `StreamingZone.gd` | 一个分区：世界变换 + 碰撞/可见/处理开关 |
| Streaming Volume | `StreamingWorld.add_link()` | 开口位置 + 预载 24 m / 卸载 30 m 滞回；长连接件用 `extra_pos` 列出另一端 |
| 非欧折叠 | `StreamingBooth.gd` | 两间完全相同的封闭小间，玩家走过中心时整体平移并旋转 180° |
| 连接件 | `StreamingPassage.gd` | 盒体搭的通道（坡道/台阶）与门框 |
| 空间让位 | `BoxCarver.gd` | 从一个分区里“挖掉”另一个分区占用的体积（轴对齐切片；旋转盒用外接盒；非盒体整件移除） |
| 布局审计 | `StreamingLayoutAudit.gd` | 无需物理帧：两分区碰撞体是否互相穿插（带 OBB 精确判定） |

## 约定

- 依赖只向下：本目录只用 `framework/`，分区内容和布局由关卡注入。
- 连接件所在的 `connectors` 分区常开（`register_zone(zone, true)`），它不参与“脚下分区”判定。
- 换位舱：舱门在本地 +Z，玩家沿 −Z 走入；`T = dst * Rot_y(180°) * src⁻¹`；门在舱内深度 0.9 m 之外关闭；换位冷却 0.8 s。
- 一个新关卡要做的事：生成各分区 → `StreamingZone.place()` → `BoxCarver.carve()` 让位 →
  `StreamingPassage` 搭连接件并 `add_link()` → `StreamingLayoutAudit.audit_world()` 必须为空。
- 参考实现：`levels/opening_15m_citadel_v2/CitadelV2WorldLayout.gd`；设计说明见 `docs/design/level-streaming.md`。

测试：`tests/framework/streaming_test.gd`（单元）、`tests/citadel_v2_connectivity_test.gd`（接入）、
`tools/playtest/citadel_v2_layout/citadel_v2_swap_check.gd`（换位舱步行验证）。
