# Godot 报刊阅览

在仓库根目录运行 `python -X utf8 tools/press/typeset.py`，然后用 Godot 打开[报刊阅览场景](../../levels/sandbox/test_print_inspection/test_print_inspection.tscn)，按 F6。

- 下拉框选择 39 刊图版或 1912 年宪章。空格切换缩放，R 切换底稿。
- 点「按期阅读」，按刊名、日期、档号或主标题筛选，双击或按回车阅读，Esc 返回图版。目录含 6 期内置稿和 761 期生成稿。
- [逐期总表](../../docs/newspaper/代表期/逐期总表.csv)中的新拟、校样稿按[版式参数](../../docs/newspaper/代表期/版式参数.json)分页。修改源稿后重新生成。单期更新可加 `--issue NP-20@1922-04-19`，变更索引字段需全量生成。

生成物在本机 `artifacts/press/`，不自动打包。旧 HTML 只作来源存档。验证命令如下。

```powershell
python -X utf8 tests/repo/press_typeset_test.py
godot --headless --path . -s res://tests/framework/press_selection_test.gd -- --no-mouse-capture
godot --headless --path . res://levels/sandbox/test_print_inspection/test_print_inspection.tscn -- --verify-proofs --no-mouse-capture
```
