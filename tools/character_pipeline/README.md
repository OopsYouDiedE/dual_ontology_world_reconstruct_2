# tools/character_pipeline/ · 人物管线

- 放：人物网格检视与离线加工工具：`compare_meshes.py`（GLB 并排比对）、`mpfb_face_fit.py`（MPFB2 脸型拟合）、共享助手 `meshkit.py`。
- 不放：人物资产（`assets/characters/`）。规范见 `docs/production/characters.md`。
- `repair_opening_clothes.py`：给正式侦探与霍铎的指定基础 GLB 做离线衣物贴合。输入原版、输出新的 GLB（建议写到 `.runtime/`）；脚本按内容哈希检查来源，避免把分片区间套到不同拓扑。侦探只改外套下摆蒙皮。霍铎对齐袖口与手臂的权重，并将内衬侧片、袖口下方的遮挡区向内收。外套顶点、骨架、动作、脸部形变与贴图原样保留。需要 NumPy、SciPy。

### Close-up note grips

`bake_note_grips.gd` crops the forearm and fingers from the weighted MPFB wardrobe-base GLB and bakes a thumb-over, fingers-under pose. Run from the project root with Godot .NET:

```powershell
Godot --headless --script tools/character_pipeline/bake_note_grips.gd -- .runtime/mpfb_rig/detective/detective_base_for_clothes.glb res://world/props/desk_kit
```

The production third-person body is simplified at the hands. Use the wardrobe base with per-phalanx weights for this tool; only the two cropped posed meshes are shipped. A local thumb-pad corrective and a 3 mm trim at the paper edge leave clearance for lift and tilt.
