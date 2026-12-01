# tools/repo/ · 仓库维护

- 放：`artifacts.py` / `artifacts_retention.py`（`artifacts/` 产物与保留）、`architecture_audit.gd`（无头架构审计 + `layout.toml` 目录契约）、`hooks/pre-commit` 与安装脚本 `install_hooks.py`。
- 安装 hook（每个克隆一次）：`python tools/repo/install_hooks.py`，即 `git config core.hooksPath tools/repo/hooks`；提交时依次跑 `addons/path_guard/check.gd` 与架构审计，找不到 Godot 时只提示并跳过。
- Godot 路径：环境变量 `GODOT`，否则用 `.runtime/godot/4.7.2/` 下的控制台版。
