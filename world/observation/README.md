# world/observation/ · 观测锚定构件

- 放：观测锚定机制的场景节点：`ObservedSector3D`（会在无人锚定时漂移成下一形态的房间片区，形态即子节点）、`SwitchLamp3D`（可开关的灯，强光锚定）、`RelayMirror3D`（被动光学中继，只折一次视线或灯光）、`PinSocket3D`（铜元 / 木楔插槽，接触级钉死）与纯几何判定 `ObservationOptics`。
- 不放：判定循环、闭眼与音效（`gameplay/observation/`）；某个关卡专属的布景（`levels/`）。
- 本目录只做鸭子类型接口 `observation_kind()`，不引用 gameplay。
