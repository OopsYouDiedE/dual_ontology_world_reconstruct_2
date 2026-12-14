# 报刊选文自动排版

在仓库根目录执行以下命令。生成器只用 Python 标准库。

```powershell
python -X utf8 tools/press/typeset.py
python -X utf8 tests/repo/press_typeset_test.py
```

打开本地 `artifacts/press/index.html`，输入刊名、日期、档号或主标题，选择期次。适宽用于看构图，原大用于校字。浏览器打印沿用刊物纸张尺寸。单期试排可用 `python -X utf8 tools/press/typeset.py --issue NP-20@1922-04-19 --out artifacts/proof-one`。每次运行会重写指定目录的索引和入选期次 JSON。字体依赖见[字库说明](../../docs/newspaper/fonts/README.md)，复制校样时保持相对路径。

- [总表](../../docs/newspaper/代表期/逐期总表.csv)决定选稿、日期和原面次。仅处理新拟和校样两类，存本和剧情摘题沿用旧入口。正文从二级标题读到编选分隔线。三级标题开分题，管线表格保持横排。
- [版式参数](../../docs/newspaper/代表期/版式参数.json)决定纸宽、栏数上限、方向、字号、间距和线宽。网页按原面次合排选文，短稿减栏、裁去下方空白。没有补造缺失的文章、广告、插图或墨损。浏览器打印超长稿可能续纸。
- 游戏阅读稿每个分题另起阅读页，按建议字数优先在段落、句读处分割。整表及无合适断点的长句允许超限滚动。完整保留正文优先于建议页数。
- 在本地项目中全量生成后，已有阅读器实例可调用 `reader.open_issue_by_id("NP-20@1922-04-19")`。用 `godot --headless --path . -s res://tests/framework/press_selection_test.gd` 校验。生成物位于忽略目录，不自动打包、加入关卡或按日解锁。
