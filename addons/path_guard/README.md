<!-- path-guard: ignore-file (examples below are illustrations, not live references) -->
# path_guard：Godot 4.8 路径迁移

- 日常移动或改名优先用 [Godot FileSystem 面板](https://docs.godotengine.org/en/4.8/tutorials/scripting/filesystem.html)，包括 `res://` 根目录下的文件。先保存编辑内容，保持插件启用。引擎处理原生依赖后，插件等扫描和导入结束，再补改残留路径和提取贴图。有文件改写或贴图移动时才追加扫描。
- 批量迁移、互换、需要预览或保留提取贴图导入设置时，关闭编辑器，用下面的 `move.gd`。两种入口选一个，完成后运行断链检查并检查 Git 差异。
- 保持 `uid://` 引用不变。只指定资源本体，工具会带上 `.uid` 和 `.import`。无头预检拒绝分离或错配的伴随文件和目标位置残留的元数据，遇到冲突先核对资源归属。

[4.8 更新记录](https://github.com/godotengine/godot/blob/4.8-stable/CHANGELOG.md)包含根目录移动修复（#121795）和扫描期间的 UID 缓存查询改进（#123024）。脚本字符串、JSON、Python、文档和动态目录前缀仍需单独检查。

| 文件 | 职责 |
|---|---|
| `PathRewriter.gd` | 核心：扫描引用（`scan_refs`）、按移动映射计算改写（`plan`，可预览也可 `apply`）、检查断链（`check`） |
| `MovePlanner.gd` | 展开移动清单（目录内容、`.uid/.import`、glb 提取物），检查目标冲突，分析前缀常量与 `__file__` 风险，执行 `git mv` |
| `plugin.gd` / `plugin.cfg` | 编辑器端：FileSystem 面板 `files_moved` / `folder_moved` 之后补改引用、带走遗留的提取贴图，然后 `scan()` |
| `move.gd` | 无头移动入口 |
| `check.gd` | 无头检查入口（审计 / pre-commit） |
| `known_missing.txt` | 已知的历史断链目标（迁移前就存在的）；`check.gd` 只报告、不判失败 |

## 无头移动

```powershell
$G = ".runtime/godot/4.8/Godot_v4.8-stable_mono_win64_console.exe"
# 先预览：列出移动清单、每一行改写和风险警告，不改任何东西
& $G --headless --path . --script res://addons/path_guard/move.gd -- lib/ui/Lang.gd lib/i18n/ --preview
# 执行（git mv 保留历史，结束后自动跑 --import 刷新 UID 与类缓存）
& $G --headless --path . --script res://addons/path_guard/move.gd -- lib/ui/Lang.gd lib/i18n/
# 多对映射：成对给出，或用 JSON
& $G --headless --path . --script res://addons/path_guard/move.gd -- --map .runtime/moves.json
```

- 目标以 `/` 结尾或是已存在的目录时，表示“移入该目录”；否则就是完整的新路径（可以改名）。
- `moves.json` 可写成 `{"old": "new"}`、`[{"from": "old", "to": "new"}]` 或 `[["old", "new"]]`。同一批里的链式移动、互换都能处理。
- 选项：`--preview`、`--strict`（有警告就拒绝执行）、`--no-git`、`--no-import`、`--quiet`（不打印逐行 diff）、`--root <dir>`。
- 执行顺序：计划 + 冲突检查 → 移动前检查 → `git mv`（未跟踪文件直接 rename）→ 写入改写 → 删除已空的旧目录 → 移动后检查（出现新的断链就退出 1）→ `godot --headless --import`。
- 退出码：0 成功；1 移动后出现新断链；2 参数错误或冲突（什么都没改）；3 `--strict` 下有警告；4 移动或写入失败；5 导入进程失败或报告错误（文件已移动，请检查日志）。

## 检查

```powershell
& $G --headless --path . --script res://addons/path_guard/check.gd            # 0 = 无断链
& $G --headless --path . --script res://addons/path_guard/check.gd -- --no-known   # 连历史断链一起报
& $G --headless --path . --script res://addons/path_guard/check.gd -- --write-known  # 重新生成 known_missing.txt
```

逐条输出 `file:line: missing <kind> reference '<原文>' -> <解析后的路径>`。

## 识别并改写的引用

| 引用形式 | 例子 | 改写方式 |
|---|---|---|
| `res://` 字面量（代码、场景 ext_resource、`.import` 的 source_file、`project.godot` 的 autoload / main_scene / 插件、JSON、Python、文档反引号） | `preload("res://lib/ui/Lang.gd")`、`"*res://svc/Bridge.gd"` | 换成新路径 |
| 不带 `res://` 的根相对路径（文档、注释、Python 字符串、HTML `<code>`） | `` `shell/Main.tscn` ``、`python scripts/probe.py` | 换成新路径 |
| 文件相对路径：Markdown / HTML 链接、相对 preload / load / extends / `#include` | `[Run](../../shell/Main.tscn)`、`preload("Chart.gd")` | 按引用文件与目标的新位置重新计算 `../` |
| 被移动文件自己的相对链接 | 移走的 `.md` 里的 `../../shell/Main.tscn` | 按新位置重算（哪怕目标本来就不存在） |
| 拼接用的目录前缀 | `const ASSETS := "res://props/orrery/meshes/"` | 整目录移动时改写；只移走其中部分文件时给出警告 |
| 由代码补扩展名的路径主干 | `('look', 'tests/x/hall_test')` | 跟随同名文件 |
| `$ROOT/…`、`{ROOT}/…`、绝对路径里从顶层目录开始的部分 | `f"$ROOT/tools/x.py"` | 只改后缀部分 |
| Python 仓库根推算 | `Path(__file__).resolve().parents[1]` | 目录深度变化时修正 N；不再指向祖先目录时给出警告 |
| 伴随文件 | `X.gd.uid`、`X.png.import` | 跟随本体移动 |
| glb / gltf 提取物 | `seat.glb` → `seat_dungeon_texture.png` (+ `.import`) | 一起移动，导入设置不变；模型改名时同步改名 |

匹配带路径边界：`Spring.gd` 不会命中 `Spring.gdshader`，`props/orrery` 不会命中 `props/orrery_glass`。

不扫描：`.git/ .godot/ .runtime/ .claude/ artifacts/ node_modules/ __pycache__/ bin/ obj/` 及二进制文件。含 `path-guard: ignore` 的行、含 `path-guard: ignore-file` 的文件不改也不查。

## 已知限制

- 运行时拼出来的路径只能靠前缀常量和主干来识别：`"res://" + dir + "/" + name` 这类完全动态的路径无法改写；前缀被拆开时只能报警。
- 正文里不带目录的裸文件名（例如 `probe.py`）不改，因为无法判断它指的是哪个文件；链接和 preload 里的裸文件名照常改写。
- 路径中不能含空格或非 ASCII 字符（与中文正文相连的路径会在中文处截断）。
- Windows 文件系统不区分大小写，`check.gd` 发现不了只有大小写不对的引用。
- Python 只修正 `parents[N]`；`Path(__file__).parent` 同级导入、`os.path.dirname(__file__)` 只给警告。
- 编辑器插件依赖 Godot 先完成移动；如果编辑器在 0.25 秒批处理窗口内已经重新导入并提取出新贴图，旧贴图会留在原处（无头 `move.gd` 没有这个问题）。
