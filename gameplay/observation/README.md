# gameplay/observation/ · 观测锚定玩法

- 放：`ObservationDirector`（每帧判定钉 / 光 / 视线 / 镜像，推进漂移，闭眼动词 B 长按，挂起冻结，局部复位）、`EyelidVeil`（闭眼画面：眼睑、光斑、呼吸）、`ObservationSound`（合成音效：开关、木头受力、落位、门链、落锁、风雪）、`ObservationStateGraph`（离线穷举状态图，证明无吸收死锁）。
- 不放：可放进场景的构件（`world/observation/`）；关卡剧情（`levels/`）。
- 用法：关卡场景里放一个 `ObservationDirector` 节点，`_on_level_ready()` 里 `bind(content, player)`，`_on_level_action()` 先交给 `handle_action()`。设计见 `docs/design/observation-hold.md`。
