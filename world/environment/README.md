# world/environment/ · 环境场源

- 放：写进场景的环境场源节点（基类 `EnvFieldPiece3D.gd`）：气候 `EnvClimate3D`、地潮 `EnvFloorTide3D`、渗漏 `EnvLeakSource3D`、环廊 `EnvLoopCorridor3D`、度量畸变 `EnvMetricZone3D`、看守者 `CustodianPresence3D` 等。
- 不放：环境场的计算系统（`framework/environment/`）、读数器械（`world/instruments/`）。测试：`tests/world/env_field_test.gd`。
