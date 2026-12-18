# 帝都高塔序章：布景与试玩

`PrologueImperialTower.tscn` 是既有布景入口。数字键 1–7 切换检视机位。工程的默认启动场景没有改变。

打开 `ProloguePlayerPreview.tscn` 按 F6，默认操控雀儿。使用 Godot 4.8，从工程根目录分别启动两位角色的独立试玩：

```sh
godot --path . res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn -- --prologue-preview=detective --no-mouse-capture --no-rule-save
godot --path . res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn -- --prologue-preview=quer --no-mouse-capture --no-rule-save
```

试玩使用项目原有控制器、角色骨架和相机。仅隐藏所选角色的布景替身，保留另一位主角。展厅的 F7 换人调试键在这里停用。六处地点信号和记忆褪色区域可验证，但本入口不把到达地点算作完成剧情任务；未接入的任务不会自动标记完成。

塔前广场可左右绕行；最后一个地点信号在朝塔门走的中央入口触发，不代表踏入广场就已到门前。门目前为固定布景，预览止于门外，未连接塔内场景。

自动回归：

```sh
godot --headless --path . -s res://tests/gameplay/prologue_preview_test.gd -- --no-mouse-capture --no-rule-save
```

街边报摊只在隔离试玩预览中接入。报纸与日用品可买可不买；不消费不阻断动线。暂用试玩余额和日用品定价，尚未接入正式剧情与存档。

Godot 4.8 回归：先导入资源，再在可写的隔离工作树运行 `python3 tools/qa/run_prologue_smoke.py . /tmp/prologue-qa-results`（输出目录须不存在）。无头回归不验收美术；看图检查表见 `tools/qa/REVIEW.zh.md`。

全量回归默认包含默认入口和序章布景启动，以及两位角色分别不消费从出生点走到塔门外、另起场景买报并在原背包打开同一期报纸、退出后恢复操作。结果汇总到 `result.json`，原始日志分项保留；该测试不等同正式剧情通关、车辆通行或人工画面验收。

### 云端建筑、美术与路面候选（可选）

默认入口与正式剧情不变。Godot 4.8 导入后，可打开隔离序章场景：

```text
godot --path . res://levels/prologue_imperial_tower/ProloguePlayerPreview.tscn -- --prologue-preview=detective --prologue-cloud-review --no-mouse-capture
```

将 `detective` 改为 `quer` 可测试雀儿。包含去栏杆贴石基的坡巷、阶梯状独立台基、东西立面与拱门、V2 单层错缝车道、大道 V3 和独立招牌。报亭外观和提示框沿用原交易入口；不会改变正式序章目标或塔门通行。

- `tests/gameplay/cloud_prologue_review_test.gd`：检查 6 车道材质、20 个招牌网格不参与碰撞和地面采样；传入 `--prologue-cloud-review` 可走实际启动分支。
- `tools/qa/prologue_acceptance.py`：严格区分试玩和正式序章；运行时指定项目目录和 Godot 二进制。未配置批准的目标表与正式出入口时，不能报告正式通过。
- 候选仍需完整同光照场景、连续实走画面复核；源调研是以香港坡街与同期沿街铺面为参考，不是逐寸复刻。有意不含未定稿的灯位、NPC 外部包、独立衣装分支、未跑通的正式剧情或桌面弹窗修复。
