# gameplay/ · 玩法系统

- 放：跨房间生效的肉鸽玩法运行时，按系统分目录：`player/ crossing/ camp/ crew/ room_view/ rulebook/ screenplay/ observation/`（观测锚定：判定、闭眼、音效、状态图；常驻规则 S-02 量子态 `QuantumRule`）、`topology/`（常驻规则 S-06 绕柱换叶 `SpinRule`）。常驻规则由 `framework/rules/WorldRuleHost.gd` 按标签唤醒，注册在 `project.godot` 的 `academy/world_rules/systems`。
- 不放：只属于某个关卡的机关（`levels/`）、可复用的场景构件（`world/`）、通用管线（`framework/`）。
- 入口：`crossing/FirstWatch.gd`（夜巡总控）；台词只写在 `screenplay/AcademyStoryScript.gd`，规则只写在 `rulebook/AcademyRuleBook.gd`。
- 分层：可引用 framework / world / levels，不得引用 app（`FirstWatch.gd` → `app/HouseMap.cs` 为登记例外）。
