# tools/audit

白盒关卡（1-1 / 1-2 / 1-3）自动化结构、拓扑与物理防逃课审计脚本集合，产物输出至 `.runtime/level_audit/`。

## 脚本清单

- `physics_probe_agent.gd`（Godot Headless `SceneTree`）：加载 1-1/1-2/1-3 场景，导出各关 ASTG JSON，并对所有受前置条件门控的边执行 3D 物理射线逃课探测（输出 `physics_probe_report.json`）。
- `astg_level_validator.py`：读取 ASTG 图与物理探针报告，执行全状态空间 BFS 软锁检测、关键路径与人类感知指标计算（解谜深度 `D`、回溯距离 `B`、视线遮挡率 `V`、因果距离 `L`、空走比与 480s 时长红线校验）。
- `kinematics_and_stair_audit.gd`（Godot Headless `SceneTree`）：审计玩家运动参数、整体楼梯网格统一性（拦截零散拼装台阶节点）与场景交互点统计。
- `whitebox_score_and_time_audit.py`：汇总 ASTG、物理探针、楼梯审计与 Forward+ 实跑日志，输出白盒综合评分与通关时长校准报告（`whitebox_comprehensive_score.json`）。
