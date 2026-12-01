# app/ · 入口装配

- 放：主场景 `Run.tscn`（`project.godot` 的 main_scene）与必须编进主程序集的 C# 桥 `HouseMap.cs`（csproj 只编译 `app/**/*.cs`）。
- 不放：玩法逻辑（`gameplay/`）、关卡内容（`levels/`）、纯 C# 领域逻辑（`core/`）。
- 分层：最上层，可引用 framework / world / gameplay / levels；登记例外见仓库根 `layout.toml`。
