# 交互物体独立回归测试（Headless SceneTree）

本目录存放 6 个交互物体的独立 `SceneTree` 自动化单元测试脚本（已从 `interactables/*/` 迁出，以符合 `interactables/AGENTS.md`「可玩 `test_<名>.tscn` 留在物体目录、独立自动化脚本另存」规范）。

## 脚本清单

| 脚本 | 对应物体 |
| --- | --- |
| `test_pulley_basket.gd` | `interactables/mechanisms/pulley_basket/PulleyBasket.gd` |
| `test_folding_ladder.gd` | `interactables/props/folding_ladder/FoldingLadder.gd` |
| `test_handcart.gd` | `interactables/props/handcart/Handcart.gd` |
| `test_rolling_barrel.gd` | `interactables/props/rolling_barrel/RollingBarrel.gd` |
| `test_swing.gd` | `interactables/props/swing/Swing.gd` |

## 运行方式

在仓库根目录执行（Godot 4.8 .NET 环境需先导出 `DOTNET_ROOT`）：

```sh
export DOTNET_ROOT="$HOME/.dotnet"
export PATH="$DOTNET_ROOT:$PATH"
GODOT="/home/spark/godot_48/Godot_v4.8-stable_mono_linux_x86_64/Godot_v4.8-stable_mono_linux.x86_64"

# 运行单个测试脚本
"$GODOT" --headless --path . -s res://tests/interactables/test_swing.gd

# 批量运行全部 6 个交互物体单元测试
for t in tests/interactables/test_*.gd; do
  "$GODOT" --headless --path . -s "res://$t" || exit 1
done
```

## 交互物体库级回归

```sh
"$GODOT" --headless --path . --fixed-fps 60 -s res://tests/gameplay/interactable_library_test.gd -- --no-rule-save
"$GODOT" --headless --path . --fixed-fps 60 -s res://tests/gameplay/traversal_props_test.gd -- --no-rule-save
```
