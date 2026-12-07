# world/observation/ · 观测锚定构件

- 放：观测锚定机制的场景节点：`ObservedSector3D`（会在无人锚定时漂移成下一形态的房间片区，形态即子节点）、`SwitchLamp3D`（可开关的灯，强光锚定）、`RelayMirror3D`（被动光学中继，只折一次视线或灯光）、`PinSocket3D`（铜元 / 木楔插槽，接触级钉死）与纯几何判定 `ObservationOptics`；常驻规则 S-02（量子态）的修改器与节点：`QuantumSubject`（挂在片区下的子节点：`ONE_SHOT_LOCK` 一次性锁定 / `CYCLIC_ORDER` 严格循环，确认方式走过 / 仪式，是否写档）、`QuantumAnchor3D`（替玩家“看着”片区或割线：光路 / 镜像视锥 / 快照三种模式）、`QuantumConnectivity`（设计期不困死校验：安全出口、每种形态组合都能走到安全区、坍缩不撕裂连通）。
- 不放：判定循环、闭眼与音效（`gameplay/observation/`）；某个关卡专属的布景（`levels/`）。
- 本目录只做鸭子类型接口 `observation_kind()`，不引用 gameplay。设计见 `docs/design/observation-hold.md`、`docs/design/world-rules-quantum-spin.md` §2。
