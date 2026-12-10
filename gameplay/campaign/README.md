# gameplay/campaign/ · 战役流程与关卡衔接

- 放：白模战役连贯流程与跨关继承工具 `WhiteboxCampaignFlow.gd`（`1-1` -> `1-2` -> `1-3` 关卡链、黑油时间单调推进、背包物品与进度持久化衔接、无头模式安全切关）。
- 不放：单关具体谜题与房间脚本（放 `levels/whitebox/`）、背包底层容器实现（放 `framework/inventory/`）、黑油物理循环规则本体（放 `gameplay/tar_cycle/`）。
