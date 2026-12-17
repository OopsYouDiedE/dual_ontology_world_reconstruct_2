# framework/inventory/ · 空间网格与槽位背包系统

- 放：数据与容器核心 `InventoryItemData.gd`（物品尺寸、握持/挂带元数据、防嵌套规则）、`InventoryContainer.gd`（64 位掩码 O(1) 碰撞、MaxRects + 有界 DFS 零失败自动整理、Pin/Lock 保护）、`SlotInventory.gd`（右手主用、左手辅助，Tab 切换腰挂，Shift+Tab 交换双手、1×2 口袋、3 格挂带与 `1/2/3` 快拔）、`WorldContainer.gd`（箱子/抽屉世界容器与渐进搜索）、`InventoryPersistence.gd`（带版本号与 SHA-256 校验的持久化）。
- 放：极简无字图标 HUD 与 3D 挂点——`InventoryHud.gd`（双模 HUD 协调）、`InventoryRadialHud.gd`（左下角半透明径向快捷环）、`InventoryGridView.gd`（单 Control 自绘 2D 网格）、`InventorySlotView.gd`（固定槽位自绘）、`InventoryGlyphDrawer.gd`（程序化矢量剪影图标）、`StrapEquipmentRig.gd`（基于 `BoneAttachment3D` 的双手与挂带 3D 挂点）。
- 不放：具体关卡道具摆放、剧情触发逻辑或直接引用 `gameplay/` / `levels/`。
- 验证：`tests/framework/test_inventory_system.gd`、`tools/capture/capture_inventory_showcase.gd`。
