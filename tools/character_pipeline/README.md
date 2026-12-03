# tools/character_pipeline/ · 人物管线

- 放：人物网格检视与离线加工工具：`compare_meshes.py`（GLB 并排比对）、`mpfb_face_fit.py`（MPFB2 脸型拟合）、共享助手 `meshkit.py`。
- 不放：人物资产（`assets/characters/`）。规范见 `docs/production/characters.md`。
- `repair_opening_clothes.py`：按基线 GLB 的哈希选择四位主角的局部贴合配方。侦探和霍铎收内层侧片，雀儿收袖口内层及上段长袜，卢西安收腰带侧片并重新分配下摆腿部权重。流程不放大外套，不改脸部、骨架、动作或贴图。用 `python tools/character_pipeline/repair_opening_clothes.py ORIGINAL.glb OUTPUT.glb` 从修改前的版本重建（输出放 `.runtime/`）。统一贴合依赖 NumPy；复现更早的霍铎袖口修复还需 SciPy。

### Close-up note grips

`bake_note_grips.gd` crops the forearm and fingers from the weighted MPFB wardrobe-base GLB and bakes a thumb-over, fingers-under pose. Run from the project root with Godot .NET:

```powershell
Godot --headless --script tools/character_pipeline/bake_note_grips.gd -- .runtime/mpfb_rig/detective/detective_base_for_clothes.glb res://world/props/desk_kit
```

The production third-person body is simplified at the hands. Use the wardrobe base with per-phalanx weights for this tool; only the two cropped posed meshes are shipped. A local thumb-pad corrective and a 3 mm trim at the paper edge leave clearance for lift and tilt.
