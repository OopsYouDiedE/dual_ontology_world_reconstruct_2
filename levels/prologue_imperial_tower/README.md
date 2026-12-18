# 帝都高塔序章：布景与试玩

`PrologueImperialTower.tscn` 是既有布景入口。数字键 1–7 切换检视机位。工程的默认启动场景没有改变。

使用 Godot 4.8，从工程根目录分别启动两位角色的独立试玩：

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
