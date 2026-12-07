# gameplay/observation/ · 观测锚定玩法

- 放：`ObservationDirector`（每帧判定钉 / 光 / 视线 / 镜像，推进漂移，闭眼动词 B 长按，挂起冻结，局部复位）、`EyelidVeil`（闭眼画面：眼睑、光斑、呼吸）、`ObservationSound`（合成音效：开关、木头受力、落位、门链、落锁、风雪）、`ObservationStateGraph`（离线穷举状态图，证明无吸收死锁）、`QuantumRule`（常驻规则 S-02：场景里有 `quantum` / `quantum_anchor` 标签节点就自动醒来；没有预置导演时自己建一个并逐帧驱动，按 `QuantumSubject` 执行一次性锁定与严格循环，处理锚点，写一次性坍缩存档，发布 `variant_ / collapsed_ / anchored_<id>` 事实，体检调用 `QuantumConnectivity`）。
- 不放：可放进场景的构件（`world/observation/`）；关卡剧情（`levels/`）。
- 用法：继承 `AcademyLevelBase` 的关卡什么都不用写——S-02 醒来后接管场景里的 `ObservationDirector`（没有就自建），交互先经规则处理；需要剧情钩子时在 `_on_world_rules_attached()` 里取 `world_rules.system("S-02").director`。不经关卡基类的旧用法仍可：放一个 `ObservationDirector` 节点，`bind(content, player)`，`_on_level_action()` 先交给 `handle_action()`。设计见 `docs/design/observation-hold.md`、`docs/design/world-rules-quantum-spin.md`。
