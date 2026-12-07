# world/ · 可复用场景构件

- 放：可放进任意场景的节点类型：`structure/`（结构件与触发动作）`environment/`（环境场源）`instruments/`（读环境场的器械）`actors/`（AI 路线）`hall/`（大厅构件）`props/`（有自己模型的器物）`furniture/`（统一家具库）`building/`（ArchBuilder 配方、目录与展厅）`observation/`（观测锚定：可漂移片区、可开关灯、镜子中继、铜元/木楔插槽；量子规则修改器 `QuantumSubject` 与锚点 `QuantumAnchor3D`）`topology/`（自旋割面、事实开关、拓扑门与接缝、相位表）。
- 不放：依赖某个关卡或玩法状态的代码；`world/` 只可引用 framework 与 assets（登记例外见 `layout.toml`）。
- 家具一律经 `furniture/AcademyFurnitureCatalog.gd` 加载。
