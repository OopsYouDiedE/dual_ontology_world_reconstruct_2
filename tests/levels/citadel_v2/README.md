# tests/levels/citadel_v2/ · 城堡 V2 实机通关测试

- 放：用真实 `RoguePlayer` 输入驱动整座城堡的通关断言（302 室直奔出口、三区游历、五区全图含换位舱）；硬断言：零瞬移、每帧位移 < 0.35 m、换位舱次数、通关时间上限。
- 不放：评测批量与录像入口（`tools/playtest/citadel_v2_batch.py`、`citadel_v2_run.gd`）。
- 说明：本测试按子进程调用 `tools/playtest/citadel_v2_run.gd`，每个玩家类型一个进程，读取其 `RESULT` 行断言。
