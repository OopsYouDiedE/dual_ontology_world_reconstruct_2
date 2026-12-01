# gameplay/crew/ · 出征队伍

- 放：`ExpeditionCrew.gd`（出征中队员的自主行动，与营地需求模拟分开）、`StagedTeammate3D.gd`（受学院规则约束、按 `rulebook/` 行动的队友）。
- 不放：队友交互 UI（统一走 `framework/interaction/TeammateInteractable`）。
