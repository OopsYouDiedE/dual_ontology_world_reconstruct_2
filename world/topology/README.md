# world/topology/ · 拓扑与自旋构件

- 放：常驻规则 S-06（绕柱换叶 · 自旋割线）与量子规则连通性要用的场景节点：`BranchCutPlane3D`（柱子到墙的隐形割面，越过即相位 ±1；`modulus` 2 = 720° 回原叶、3 = 1080°、1 = 只计圈数；可设 `home_size` 离区复位）、`FactSwitch3D`（按规则事实表达式切换子形态的开关，`swap_unseen` 只在玩家看不见时换、`latch` 开了就不再关）、`PortalPort3D`（拓扑门：区域图的边、可按事实开合的门、`link` 成对时是接缝——逆箭头穿过即从另一侧顺箭头出来，三个直角闭合环廊）、`PhaseIndicator3D`（相位表：指针 / 灯板 / 三色球 / 灯光染色）。
- 不放：每帧跟随玩家判定越线的规则本身（`gameplay/topology/SpinRule.gd`）；某个关卡的布景（`levels/`）。
- 本目录只引用 framework（`FactExpression`、`RuleGizmo`），不引用 gameplay。设计见 `docs/design/world-rules-quantum-spin.md`。
