# gameplay/topology/ · 自旋规则

- 放：常驻规则系统 `SpinRule.gd`（S-06 · 绕柱换叶）：只要场景里有 `branch_cut` 或成对的 `portal_seam` 标签节点就自动醒来，每个物理步跟随玩家身体判定越过割面（相位 ±1、绕数、转向尾迹 `tail_<轴>`）、离区复位、走进接缝时连人带朝向搬到另一侧，并把 `phase_ / winding_ / tail_ / anchored_<轴>`、`spin_tail`、`pillar_orbit_complete` 写进共享事实表。
- 不放：可放进场景的节点（`world/topology/`）；宿主与注册（`framework/rules/WorldRuleHost.gd`，注册表在 `project.godot` 的 `academy/world_rules/systems`）。
- 体检：每条割线都要有一个读它的 `PhaseIndicator3D`（玩家必须看得见换叶）。设计见 `docs/design/world-rules-quantum-spin.md`。
